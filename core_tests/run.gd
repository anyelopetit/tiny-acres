extends SceneTree
## godot --headless --path . --script core_tests/run.gd
## Una sola parte: añade al final  -- farming   o   -- campaign:11:oeste

const Cat := preload("../core/catalog.gd")
const Map := preload("../core/world_map.gd")
const Game := preload("../core/game.gd")
const Save := preload("../core/save.gd")
const Bot := preload("bot.gd")
const Notice := preload("../notice.gd")
const T0 := 1_800_000_000
const SEEDS := [11, 2026, 98765]
const ROUTES := {
	"oeste": [Vector2i(2, 3), Vector2i(2, 4), Vector2i(1, 3), Vector2i(1, 4)],
	"norte": [Vector2i(3, 2), Vector2i(4, 2), Vector2i(3, 1), Vector2i(4, 1)],
}

var failed := 0
var passed := 0


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FALLA: ", what)


func eq(a: Variant, b: Variant, what: String) -> void:
	check(a == b, "%s: %s, se esperaba %s" % [what, a, b])


func _init() -> void:
	Game.zone = 0
	var wanted := OS.get_cmdline_user_args()
	if wanted.is_empty():
		wanted = ["map", "invest", "tutorial", "market", "farming", "helped", "energy", "atomic", "expansion",
			"house_works", "building", "production", "orders", "saving", "versions", "long_orders", "tasks", "streak", "notices"]
		for map_seed in SEEDS:
			for r in ROUTES:
				wanted.append("campaign:%d:%s" % [map_seed, r])
	for t in wanted:
		print("- ", t)
		var parts := t.split(":")
		if parts.size() == 3:
			test_campaign(int(parts[1]), parts[2])
		else:
			call("test_" + t)
	print("\n%d comprobaciones correctas, %d fallos" % [passed, failed])
	quit(1 if failed else 0)


func fresh(level := 0, extra := {}) -> RefCounted:
	var g = Game.create(7, T0)
	g.s.level = level
	g.s.merge(extra, true)
	g._fill_orders()
	return g


func err(g, op: Dictionary, now := T0) -> String:
	return g.apply(op, now).error


func test_map() -> void:
	var bad := 0
	for i in 1000:
		var m := Map.generate(i)
		var n := {"tree": 0, "rock": 0, "log": 0}
		for c in m:
			if Map.START.has_point(c) and m[c] != "weed":
				n[m[c]] += 1
				if Map.PLOT.has_point(c):
					bad += 1
		if n != {"tree": 12, "rock": 8, "log": 2}:
			bad += 1
		for c in Game._cells(Map.CLEAR):
			if m.has(c):
				bad += 1
		# Toda la zona comprable queda conectada con la salida.
		var walk := Map.flood(Map.EXIT, func(c: Vector2i) -> bool:
			return Map.INNER.has_point(c) and not m.get(c, "") in ["tree", "rock", "log"] \
				and not Map.house_rect(Vector2i(3, 3)).has_point(c))
		if not walk.has(Map.WEST_EXIT) or walk.size() != 48 * 48 - 22 - 9 - 32 * 7:
			bad += 1
	eq(bad, 0, "1.000 semillas válidas")
	eq(Map.generate(42), Map.generate(42), "mismo mapa con la misma semilla")
	check(Map.generate(42) != Map.generate(43), "semillas distintas dan mapas distintos")
	var wrong := 0
	for zoom in [0.75, 1.5, 2.25]:
		for c in [Vector2i(0, 0), Vector2i(31, 33), Vector2i(63, 5), Vector2i(8, 55)]:
			for off in [Vector2(0, 0), Vector2(28, 0), Vector2(-28, 0), Vector2(0, 14), Vector2(0, -14), Vector2(15, 7)]:
				var px: Vector2 = ((Map.to_screen(c) + off) * zoom).round()
				if Map.from_screen(px / zoom) != c:
					wrong += 1
	eq(wrong, 0, "selección precisa a tres escalas")


func test_invest() -> void:
	var t := {"coins": 0, "wood": 0, "stone": 0}
	var all := Cat.HOUSE.duplicate()
	for k in ["coop", "mill", "oven", "stand"]:
		all.append(Cat.BUILDINGS[k])
	all.append_array(Cat.TOOLS.values())
	for c in all:
		for k in t:
			t[k] += c.get(k, 0)
	t.coins += 100 + 200 + 300 + 400 + 3 * Cat.BUILDINGS.fence.coins
	eq(t, {"coins": 7836, "wood": 293, "stone": 184}, "inversión fija del issue #18")


func test_tutorial() -> void:
	# Issue #8, recargando desde disco tras cada orden.
	var save := Save.new("user://t_tutorial.json")
	var b = Bot.new(Game.create(11, T0), T0, [])
	b.on_op = func(g):
		save.write(g.s)
		return Game.from_state(save.read().state)
	for c in Map.SPROUTS:
		b.at("water", c)
	b.wait(60)
	for c in Map.SPROUTS:
		b.at("harvest", c)
	eq(b.g.s.xp, 3, "XP antes de reclamar")
	b.do({"op": "sell", "item": "radish", "count": 3})
	b.finish_level()
	eq([b.g.s.level, b.g.s.xp, b.g.s.coins], [1, 10, 130], "entrada al nivel 1")
	eq(b.g.apply({"op": "claim"}, b.now).error, "not_done", "reclamar dos veces")
	b.on_op = Callable()
	eq(b.rejected, [], "órdenes rechazadas en el nivel 0")
	b = Bot.new(Game.create(11, T0), T0, [])
	b.play_0_to_2()
	eq([b.g.s.level, b.g.s.xp, b.g.s.coins], [2, 35, 200], "entrada al nivel 2")
	eq([b.g.item("wood"), b.g.item("stone")], [8, 6], "madera y piedra tras el tutorial")
	eq(b.rejected, [], "órdenes rechazadas hasta el nivel 2")
	b.house()
	eq([b.g.s.house, b.g.s.coins, b.g.item("stone"), b.g.item("wood")], [1, 120, 2, 0], "C1 tras el tutorial (#9)")


func test_market() -> void:
	var g = fresh(1)
	err(g, {"op": "buy", "kind": "seed", "item": "carrot", "count": 5})
	eq(g.s.coins, 75, "5 zanahorias por 25")
	g.s.items.carrot = 5
	err(g, {"op": "sell", "item": "carrot", "count": 5})
	eq(g.s.coins, 145, "5 cosechas por 70")
	err(g, {"op": "buy", "kind": "material", "item": "stone", "count": 2})
	eq([g.s.coins, g.item("stone"), g.s.xp], [135, 2, 0], "2 piedras por 10, sin XP")
	eq(err(g, {"op": "buy", "kind": "seed", "item": "wheat", "count": 1}), "level", "semilla bloqueada")
	eq(err(g, {"op": "sell", "item": "stone", "count": 1}), "unknown_item", "la piedra no se vende")
	eq(err(g, {"op": "sell", "item": "carrot", "count": -5}), "count", "cantidad negativa")
	eq(err(g, {"op": "buy", "kind": "seed", "item": "carrot", "count": -5}), "count", "compra negativa")
	eq(err(g, {"op": "buy", "kind": "seed", "item": "carrot", "count": 1000}), "no_coins", "sin saldo negativo")
	eq(err(g, {"op": "rescue"}), "not_needed", "rescate innecesario")
	g.s.merge({"coins": 1, "seeds": {}, "items": {}, "plots": {}}, true)
	eq(err(g, {"op": "rescue"}), "", "rescate")
	eq(g.s.seeds, {"radish": 3}, "semillas de rescate")
	check(g.s.plots.size() > 0, "el rescate deja una casilla lista")
	eq(err(g, {"op": "rescue"}), "not_needed", "rescate repetido")


func test_farming() -> void:
	var g = fresh()
	var c := {"x": 30, "y": 33}
	eq(err(g, c.merged({"op": "harvest"})), "not_ripe", "cosechar sin regar")
	eq(err(g, c.merged({"op": "water", "from_x": 30, "from_y": 35})), "too_far", "regar desde lejos")
	eq(g.s.water, 10, "cancelar no gasta agua")
	eq(err(g, c.merged({"op": "water", "from_x": 30, "from_y": 34})), "", "regar desde la casilla vecina")
	eq(err(g, c.merged({"op": "water"})), "not_dry", "un solo riego")
	eq(g.s.water, 9, "gasto de agua")
	eq(err(g, c.merged({"op": "harvest"}), T0 + 59), "not_ripe", "antes de madurar")
	eq(err(g, c.merged({"op": "harvest"}), T0 + 100000), "", "no se marchita")
	eq(err(g, c.merged({"op": "harvest"}), T0 + 100000), "not_ripe", "una sola cosecha")
	eq([g.item("radish"), g.s.xp], [1, 1], "cosecha y XP únicas")
	for x in [29, 30, 31]:
		err(g, {"op": "till", "x": x, "y": 29})
	eq(err(g, {"op": "sow", "x": 29, "y": 29, "crop": "carrot"}), "level", "cultivo bloqueado")
	for x in [29, 30, 31]:
		err(g, {"op": "sow", "x": x, "y": 29, "crop": "radish"})
	err(g, {"op": "sow", "x": 30, "y": 33, "crop": "radish"})
	eq(g.active_crops(), 5, "límite de 5 cultivos en el nivel 0")
	eq(err(g, {"op": "till", "x": 31, "y": 33}), "occupied", "no se cava la salida")
	eq(err(g, {"op": "sow_many", "cells": ["29,29"], "crop": "radish"}), "level", "arrastrar antes del nivel 3")
	g = fresh(3, {"coins": 7, "seeds": {}})
	for x in [29, 30, 31, 32]:
		err(g, {"op": "till", "x": x, "y": 29})
	eq(err(g, {"op": "sow_many", "cells": ["29,29", "30,29", "31,29", "32,29"], "crop": "radish", "buy": true}), "", "siembra por arrastre")
	eq([g.s.coins, g.active_crops()], [1, 6], "el arrastre se detiene con el saldo")


func test_energy() -> void:
	var g = fresh()
	var trees: Array = g._obstacles.keys().filter(func(c): return g.owns(c) and g.obstacle_at(c) == "tree")
	var seen := {}
	for c in trees:
		var cost: int = g.clear_cost(c)
		seen[cost] = true
		eq(cost, Cat.TREES[Map.species(c, g.s.seed)].energy, "energía según el árbol")
		g.s.axe = 2
		eq(g.clear_cost(c), cost - 1, "el hacha II ahorra 1")
		g.s.axe = 1
		g.s.energy = cost - 1
		eq(err(g, {"op": "clear", "x": c.x, "y": c.y}), "no_energy", "sin energía")
		g.s.energy = cost
		eq(err(g, {"op": "clear", "x": c.x, "y": c.y}), "", "talar")
		eq(g.s.energy, 0, "gasta justo lo que cuesta")
	eq(g.item("wood"), 4 * trees.size(), "madera de cada árbol")
	eq(seen.size() > 1, true, "no todos los árboles cuestan lo mismo")
	eq(Cat.TREES.all(func(t): return t.time >= 15 and t.time <= 30 and t.energy > 3), true, "de 15 a 30 segundos y más energía que antes")
	eq(err(g, {"op": "water", "x": 30, "y": 33}), "", "cultivar no gasta energía")
	g.tick(T0 + 540)
	eq(g.s.energy, 3, "9 minutos dan 3 de energía")
	g.tick(T0)
	g.tick(T0 + 540)
	eq(g.s.energy, 3, "atrasar el reloj no duplica")
	g.tick(T0 + 10_000_000)
	eq(g.s.energy, 30, "tope de energía")
	var log_cell: Vector2i = g._obstacles.keys().filter(func(c): return g.owns(c) and g.obstacle_at(c) == "log")[0]
	eq(err(g, {"op": "clear", "x": log_cell.x, "y": log_cell.y}), "tool", "el tronco pide hacha III")


func test_atomic() -> void:
	var g = fresh()
	var op := {"op": "buy", "kind": "seed", "item": "radish", "count": 1, "id": "a1"}
	err(g, op)
	check(g.apply(op, T0).get("repeated", false), "la orden repetida se reconoce")
	eq(g.s.coins, 98, "doble toque cobra una vez")
	var before: String = JSON.stringify(g.s)
	for bad in [{"op": "x"}, {}, {"op": "build", "item": "coop"}, {"op": "sell", "item": "egg", "count": 1}, {"op": "move", "uid": "9"}, {"op": "deliver_order", "index": 5}]:
		check(err(g, bad) != "", "se rechaza %s" % bad)
	eq(JSON.stringify(g.s), before, "un rechazo no cambia nada")


func test_expansion() -> void:
	var g = fresh(3, {"coins": 1000})
	eq(err(g, {"op": "buy_sector", "sx": 2, "sy": 2}), "not_adjacent", "compra en diagonal")
	eq(err(g, {"op": "buy_sector", "sx": 0, "sy": 3}), "not_for_sale", "fuera de la zona")
	eq(err(g, {"op": "buy_sector", "sx": 2, "sy": 3}), "", "compra contigua")
	eq(err(g, {"op": "buy_sector", "sx": 2, "sy": 2}), "", "segunda compra")
	eq(g.s.coins, 700, "100 + 200 monedas")
	var n := {"tree": 0, "rock": 0}
	for c in g._obstacles:
		if Map.sector_of(c) == Vector2i(2, 3) and n.has(g._obstacles[c]):
			n[g._obstacles[c]] += 1
	eq(n, {"tree": 4, "rock": 3}, "obstáculos del sector nuevo")
	eq(g.path(Map.EXIT, Vector2i(16, 24)).is_empty(), false, "se llega al sector nuevo")


func test_house_works() -> void:
	var rich := {"coins": 99999, "items": {"wood": 999, "stone": 999}}
	var g = fresh(2, rich)
	eq(err(g, {"op": "upgrade_house"}), "", "obra C1")
	eq(err(g, {"op": "upgrade_house"}), "builder_busy", "un solo constructor")
	g = Game.from_state(g.s)
	g.tick(T0 + 60)
	eq([g.s.house, g.s.coins], [1, 99919], "C1 termina tras reiniciar, cobro único")
	eq(err(g, {"op": "upgrade_house"}), "level", "C2 pide nivel 4")
	g.s.level = 10
	for y in range(27, 33):
		for x in range(28, 35):
			if g.obstacle_at(Vector2i(x, y)) != "":
				g._remove_obstacle(Vector2i(x, y))
	err(g, {"op": "till", "x": 29, "y": 31})
	err(g, {"op": "sow", "x": 29, "y": 31, "crop": "radish"})
	eq(err(g, {"op": "build", "item": "flowers", "x": 33, "y": 31}), "", "flores junto a la casa")
	eq(err(g, {"op": "upgrade_house"}), "needs_confirm", "avisa de lo que devuelve")
	eq(g.s.house, 1, "sin confirmar no cambia")
	var now := T0 + 60
	for stage in [2, 3, 4, 5]:
		eq(err(g, {"op": "upgrade_house", "confirm": true}, now), "", "obra C%d" % stage)
		now += Cat.HOUSE[stage].time
		g.tick(now)
		eq(g.s.house, stage, "etapa")
		check(g.house_rect().has_point(Map.DOOR) and not g.house_rect().has_point(Map.EXIT), "puerta y salida fijas")
		check(Map.PLOT.encloses(g.house_rect()), "la casa cabe en el solar")
	eq([g.s.seeds.radish, g.s.stored.flowers], [5, 1], "devuelve semilla y adorno")
	eq(err(g, {"op": "upgrade_house"}, now), "claimed", "no hay más etapas")


func test_building() -> void:
	var rich := {"coins": 99999, "items": {"wood": 999, "stone": 999}, "house": 2}
	var g = fresh(4, rich)
	for c in g._owned_cells():
		if g.obstacle_at(c) != "":
			g._remove_obstacle(c)
	eq(err(g, {"op": "build", "item": "coop", "x": 28, "y": 34}), "reserved", "el solar está reservado")
	eq(err(g, {"op": "build", "item": "coop", "x": 22, "y": 24}), "not_owned", "fuera de la propiedad")
	eq(err(g, {"op": "build", "item": "mill", "x": 34, "y": 24}), "level", "molino en el nivel 4")
	eq(err(g, {"op": "build", "item": "coop", "x": 36, "y": 34, "rot": 1}), "", "gallinero girado")
	eq(err(g, {"op": "build", "item": "coop", "x": 24, "y": 24}), "claimed", "un solo gallinero")
	eq(g.batch_state("1"), "building", "en obra")
	eq(err(g, {"op": "start_batch", "uid": "1"}), "busy", "no produce en obra")
	# Cercar la salida de la casa: la última cerca se rechaza.
	var last := ""
	for c in [Vector2i(30, 34), Vector2i(31, 34), Vector2i(32, 34)]:
		last = err(g, {"op": "build", "item": "fence", "x": c.x, "y": c.y})
	g.s.plots.clear()
	eq(err(g, {"op": "build", "item": "fence", "x": 30, "y": 33}), "", "cerca a un lado")
	eq(err(g, {"op": "build", "item": "fence", "x": 32, "y": 33}), "exit_blocked", "salida bloqueada")
	eq(err(g, {"op": "build", "item": "fence", "x": 31, "y": 33}), "exit_blocked", "salida ocupada")
	eq(err(g, {"op": "move", "uid": "2", "x": 25, "y": 25}), "", "mover gratis")
	eq(err(g, {"op": "store", "uid": "2"}), "", "guardar")
	var coins: int = g.s.coins
	eq(err(g, {"op": "build", "item": "fence", "x": 26, "y": 26}), "", "colocar lo guardado")
	eq(g.s.coins, coins, "lo guardado no se cobra")
	eq(err(g, {"op": "store", "uid": "1"}), "not_decor", "un edificio no se guarda")


func test_production() -> void:
	var g = fresh(4, {"items": {"corn": 1}, "placed": {"1": {"kind": "coop", "x": 36, "y": 34, "rot": 0}}})
	eq(err(g, {"op": "start_batch", "uid": "1"}), "", "dar maíz")
	eq(err(g, {"op": "start_batch", "uid": "1"}), "busy", "un lote a la vez")
	eq(err(g, {"op": "collect_batch", "uid": "1"}, T0 + 1799), "not_ready", "antes de 30 min")
	g = Game.from_state(g.s)
	eq(err(g, {"op": "collect_batch", "uid": "1"}, T0 + 1800), "", "recoger tras reabrir")
	eq([g.item("egg"), g.s.xp], [2, 4], "2 huevos y 4 XP")
	eq(err(g, {"op": "collect_batch", "uid": "1"}, T0 + 1800), "not_ready", "recoger una vez")
	eq(err(g, {"op": "start_batch", "uid": "1"}, T0 + 1800), "no_items", "sin maíz queda en pausa")


func test_orders() -> void:
	var g = fresh(2)
	eq(g.s.orders.size(), 3, "tres pedidos")
	eq(Game.order_pay({"radish": 1, "carrot": 1}), 23, "19 × 1,2 = 22,8, arriba")
	eq(Game.order_pay(Cat.SPECIAL), 783, "entrega especial")
	for o in g.s.orders:
		check(o.goods.size() >= 1 and o.goods.size() <= 3, "1 a 3 variedades")
		for i in o.goods:
			check(i in ["radish", "carrot", "wheat"], "solo lo disponible")
	var goods: Dictionary = g.s.orders[0].goods.duplicate()
	g.s.items = goods.duplicate()
	eq(err(g, {"op": "deliver_order", "index": 0, "id": "d"}), "", "entregar")
	err(g, {"op": "deliver_order", "index": 0, "id": "d"})
	eq([g.s.coins, g.s.xp, g.stat("orders"), g.s.items], [100 + Game.order_pay(goods), 10, 1, {}], "pago único")
	eq(err(g, {"op": "swap_order", "index": 1}), "", "cambio gratis")
	eq(err(g, {"op": "swap_order", "index": 1}, T0 + 899), "wait", "espera de 15 min")
	eq(err(g, {"op": "swap_order", "index": 1}, T0 + 900), "", "segundo cambio")
	g = fresh(4, {"xp": 270, "claimed": true, "stats": {"orders": 7}})
	err(g, {"op": "buy", "kind": "seed", "item": "radish", "count": 1})
	eq([g.s.level, g.goal_value("orders_since_5")], [5, 0], "los pedidos anteriores no cuentan")


func test_saving() -> void:
	var save := Save.new("user://t_save.json")
	for p in [save.path, save.backup_path(), save.path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	eq(save.read().status, "none", "sin partida")
	var g = fresh(2)
	eq(save.write(g.s), OK, "guardar")
	eq(save.read().state, g.s, "ida y vuelta exacta")
	err(g, {"op": "buy", "kind": "seed", "item": "radish", "count": 1})
	save.write(g.s)
	_damage(save.path)
	var r := save.read()
	eq([r.status, r.state.coins], ["recovered", 100], "recupera la copia anterior")
	eq(save.write(g.s), OK, "guardar sobre una principal dañada")
	_damage(save.path)
	eq(save.read().status, "recovered", "la copia buena no se pisó")
	_damage(save.backup_path())
	eq(save.read().status, "damaged", "dos copias dañadas se avisan")
	eq(Game.from_state({"version": 99}), null, "versión desconocida")
	eq(save.archive(), OK, "apartar para partida nueva")
	eq(save.read().status, "none", "listo para empezar de nuevo")


## Reglas de pedidos y cultivos cortos desde el nivel 11.
func test_long_orders() -> void:
	var g = fresh(10)
	eq(g.order_xp({"tomato": 40}), 10, "hasta el 10 no cambia")
	g = fresh(11)
	eq([g.order_xp({"radish": 2}), g.order_xp({"tomato": 4, "corn": 4})], [10, 30], "según su valor, 772 / 25")
	g.s.items = {"radish": 99, "carrot": 99, "wheat": 99, "corn": 99, "tomato": 99, "egg": 99, "flour": 99, "bread": 99}
	eq(err(g, {"op": "deliver_order", "index": 0}), "", "entregar")
	eq(err(g, {"op": "deliver_order", "index": 0}), "wait", "el hueco se repone")
	eq(err(g, {"op": "swap_order", "index": 0}), "", "cambiar el que espera")
	eq(err(g, {"op": "deliver_order", "index": 0}, T0 + 1199), "wait", "cambiarlo no salta la espera")
	eq(err(g, {"op": "deliver_order", "index": 0}, T0 + 1200), "", "repuesto a los 20 min")
	for level in [10, 11]:
		g = fresh(level)
		for i in 160:
			g.s.plots["30,33"] = {"crop": "radish", "watered_at": T0 - 60}
			err(g, {"op": "harvest", "x": 30, "y": 33})
		eq([g.s.xp, g.item("radish")], [160 if level == 10 else 150, 160], "XP de cultivos cortos en el nivel %d" % level)
	var xp: int = g.s.xp
	g.s.today.tasks = []
	g.s.plots["30,33"] = {"crop": "radish", "watered_at": T0 - 60}
	err(g, {"op": "harvest", "x": 30, "y": 33}, T0 + 86400)
	eq(g.s.xp, xp + 1, "el límite se renueva cada día")


func test_tasks() -> void:
	eq(err(fresh(2), {"op": "claim_task", "index": 0}), "unknown_item", "desde el nivel 3")
	for level in [3, 5, 10, 15]:
		var g = fresh(level)
		if level == 15:
			g.s.placed = {"1": {"kind": "coop", "x": 1, "y": 1, "rot": 0}, "2": {"kind": "oven", "x": 1, "y": 9, "rot": 0}}
		var bad := 0
		for day in 1000:
			g.tick(T0 + day * 86400)
			var ids: Array = g.s.today.tasks.map(func(t): return t.id)
			if ids.size() != 3:
				bad += 1
			for t in g.s.today.tasks:
				var crop: String = t.id.get_slice("_", 1)
				if ids.count(t.id) != 1 or t.need < 1 or (Cat.CROPS.has(crop) and (Cat.CROPS[crop].level > level or Cat.CROPS[crop].time >= 14400)) \
						or t.id == "made_flour" or (t.id in ["made_egg", "made_bread"] and level != 15):
					bad += 1
		eq(bad, 0, "1.000 días posibles en el nivel %d" % level)
	var g = fresh(10)
	g.tick(T0)
	var before: Dictionary = g.s.duplicate(true)
	eq(Game.from_state(g.s).s.today, before.today, "se guarda con la finca")
	var again = fresh(10)
	again.tick(T0)
	eq(again.s.today, before.today, "reabrir no cambia las tareas")
	eq(err(g, {"op": "claim_task", "index": 0}), "not_done", "sin terminar")
	eq([err(g, {"op": "swap_task", "index": 0, "day": g.s.today.day - 1}), g.s.today.swapped], ["expired", false], "un botón de ayer no gasta el cambio de hoy")
	eq(err(g, {"op": "swap_task", "index": 0, "day": g.s.today.day}), "", "cambiar una")
	check(g.s.today.tasks[0].id != before.today.tasks[0].id, "sale otra distinta")
	eq(err(g, {"op": "swap_task", "index": 1}), "claimed", "un cambio al día")
	for t in g.s.today.tasks:
		g.s.stats[t.id] = g.stat(t.id) + t.need
	eq([err(g, {"op": "claim_task", "index": 0}), err(g, {"op": "claim_task", "index": 0})], ["", "claimed"], "un premio por tarea")
	eq([g.s.xp, g.s.coins], [36, 100 + 225], "4 % de los 900 XP del nivel")
	err(g, {"op": "claim_task", "index": 1})
	err(g, {"op": "claim_task", "index": 2})
	eq([g.s.coins, g.stat("daily")], [100 + 3 * 225 + 450, 3], "cofre por las tres")
	err(g, {"op": "refill"}, T0 - 86400 * 3)
	eq(g.s.today.day, before.today.day, "atrasar el reloj no da tareas nuevas")
	# Terminada y sin recoger al cambiar el día.
	g = fresh(10)
	g.tick(T0)
	g.s.stats[g.s.today.tasks[1].id] = 99
	g.tick(T0 + 86400)
	eq([g.s.xp, g.s.streak.count, g.s.today.tasks.size()], [36, 1, 3], "se cobra sola")
	g.tick(T0 + 86400)
	eq(g.s.xp, 36, "una sola vez")


func test_streak() -> void:
	var play := func(g, day: int) -> void:
		g.tick(T0 + day * 86400)
		var t: Dictionary = g.s.today.tasks[0]
		g.s.stats[t.id] = g.stat(t.id) + t.need
		eq(err(g, {"op": "claim_task", "index": 0}, T0 + day * 86400), "", "tarea del día %d" % day)
	var g = fresh(10)
	for day in 14:
		play.call(g, day)
	eq([g.s.streak.count, g.s.streak.jokers, g.s.streak.chests, g.s.stored], [14, 2, [3, 7, 14], {"flowers": 15, "bench": 1}], "14 días")
	for case in [[1, 2, 15, 1, 1], [2, 2, 15, 0, 2], [3, 2, 14, 0, 2], [10, 2, 14, 0, 2], [1, 0, 14, 0, 0], [10, 0, 14, 0, 0]]:
		var h = Game.from_state(g.s)
		play.call(h, 14)
		h.s.streak.jokers = case[1]
		h.tick(T0 + (15 + case[0]) * 86400)
		eq([h.s.streak.count, h.s.streak.jokers, h.s.today.used], [case[2], case[3], case[4]], "faltar %d días con %d comodines" % [case[0], case[1]])
		var kept = Game.from_state(h.s)
		kept.tick(T0 + (15 + case[0]) * 86400)
		eq(kept.s.streak, h.s.streak, "reabrir no gasta más")
		play.call(h, 15 + case[0])
		eq(h.s.streak.count, case[2] + 1, "se sigue al volver")
	# Viajar: ni días repetidos ni racha perdida.
	Game.zone = 14 * 3600
	g.tick(T0 + 13 * 86400)
	var day: int = g.s.today.day
	Game.zone = -11 * 3600
	g.tick(T0 + 13 * 86400 + 60)
	eq([g.s.today.day, g.s.streak.count], [day, 14], "cambio de zona horaria")
	Game.zone = 0


## Partidas de la versión de 10 niveles: ni se pierden ni repiten premios.
func test_versions() -> void:
	eq([Cat.XP_TO_LEAVE.size(), Cat.CROP_LIMIT.size(), Cat.MISSIONS.size()], [Cat.MAX_LEVEL, Cat.MAX_LEVEL + 1, Cat.MAX_LEVEL + 1], "una fila por nivel")
	for level in [0, 5, 10]:
		for trophy in ([false, true] if level == 10 else [false]):
			var g = fresh(level, {"trophy": trophy, "claimed": trophy, "coins": 4321, "xp": 2000, "stats": {"orders": 40, "made_egg": 9}})
			g.s.items = {"corn": 3, "bread": 2}
			var old: Dictionary = g.s.duplicate(true)
			for k in Game.LATER:
				old.erase(k)
			var opened = Game.from_state(old)
			check(opened != null, "abre una partida anterior de nivel %d" % level)
			var rest: Dictionary = opened.s.duplicate(true)
			for k in Game.LATER:
				rest.erase(k)
			eq(rest, old, "nada cambia al abrir")
			opened.apply({"op": "refill"}, T0)
			eq([opened.s.level, opened.s.version], [level, 1], "sigue sirviendo en la app anterior")
	# Trofeo ya cobrado y XP de sobra: sube con la siguiente acción y no cobra otra vez.
	var g = fresh(10, {"trophy": true, "claimed": true, "xp": 3000, "stats": {"orders": 40, "made_egg": 9, "harvest_corn": 500}})
	g.s.erase("since")
	g = Game.from_state(g.s)
	var r: Dictionary = g.apply({"op": "buy", "kind": "seed", "item": "radish", "count": 1}, T0)
	eq([g.s.level, g.s.version, g.s.claimed, g.s.coins], [11, 2, false, 98], "sube al 11 sin premio repetido")
	check(not r.events.any(func(e): return e.type == "trophy"), "sin segundo trofeo")
	eq(g.mission().goals.map(func(x): return x.have), [0, 0, 0], "la misión empieza de cero")
	g.s.stats.orders += 6
	eq(g.mission().goals[2].have, 6, "cuenta lo hecho en el nivel")
	eq(Game.from_state(g.s).s, g.s, "se recupera en el nivel 11")
	for bad in [{"version": 3}, {"version": 0}, {"version": "1"}, {"level": 99}, {"level": -1}, {"since": []}]:
		eq(Game.from_state(g.s.merged(bad, true)), null, "partida no válida: %s" % bad)
	var broken: Dictionary = g.s.duplicate(true)
	broken.erase("coins")
	eq(Game.from_state(broken), null, "un dato perdido no se inventa")


func test_helped() -> void:
	var g = fresh()
	var c: Vector2i = Map.SPROUTS[0]
	var op := {"op": "helped", "x": c.x, "y": c.y, "at": T0 + 100, "id": "help-1"}
	var water: int = g.s.water
	eq(err(g, op, T0 + 130), "", "riego de un amigo")
	eq([g.s.water, g.stat("water"), g.s.plots[Game.key(c)].watered_at], [water, 0, T0 + 100], "sin gastar agua y desde su hora")
	eq(err(g, op, T0 + 140), "", "aviso repetido")
	eq(err(g, {"op": "helped", "x": c.x, "y": c.y, "at": T0}, T0 + 140), "not_dry", "ya regada")
	c = Map.SPROUTS[1]
	eq(err(g, {"op": "helped", "x": c.x, "y": c.y, "at": T0 + 9999}, T0 + 150), "", "reloj adelantado")
	eq(g.s.plots[Game.key(c)].watered_at, T0 + 150, "nunca en el futuro")


func test_notices() -> void:
	var g = fresh()
	eq(Notice.plan(g.s, T0), [], "sin regar no hay avisos")
	for i in 3:
		g.s.plots[Game.key(Map.SPROUTS[i])].watered_at = T0 + i * 10
	g.s.plots["30,30"] = {"crop": "carrot", "watered_at": T0}
	eq(Notice.plan(g.s, T0), [{"at": T0 + 80, "title": "¡Cosecha lista!", "text": "Ya puedes cosechar 3 rábanos. ¡Tu finca te espera!"},
		{"at": T0 + 300, "title": "¡Cosecha lista!", "text": "Tu zanahoria ya se puede cosechar. ¡Tu finca te espera!"}], "un aviso por cosecha")
	eq(Notice.plan(g.s, T0 + 300), [], "lo maduro no avisa otra vez")
	g.s.energy -= 2
	g.s.energy_at = T0
	var full: Dictionary = Notice.plan(g.s, T0 + 300).back()
	eq([full.at, full.title], [T0 + 2 * Cat.ENERGY_SECONDS, "¡Energía completa!"], "aviso de energía")
	g.tick(full.at - 1)
	eq(g.s.energy < g.energy_max(), true, "un segundo antes aún falta")
	g.tick(full.at)
	eq(g.s.energy, g.energy_max(), "a la hora del aviso está completa")
	eq(Notice.plan(g.s, full.at), [], "con la energía completa no hay aviso")


func _damage(p: String) -> void:
	var text := FileAccess.get_file_as_string(p)
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text.left(text.length() / 2))


# Issue #18: misma semilla, dos fincas distintas, sin compras reales ni amigos.
func test_campaign(map_seed: int, route: String) -> void:
	var save := Save.new("user://t_campaign_%d_%s.json" % [map_seed, route])
	var b = Bot.new(Game.create(map_seed, T0), T0, ROUTES[route])
	b.on_op = func(g):
		if b.actions % 10 != 0:
			return g
		save.write(g.s)
		return Game.from_state(save.read().state)
	b.play_0_to_2()
	b.play_2_to_10()
	eq([b.g.s.level, b.g.s.trophy, b.g.s.house], [10, true, 5], "campaña completa")
	eq(b.rejected, [], "sin órdenes rechazadas")
	var coins: int = b.g.s.coins
	check(b.g.apply({"op": "claim"}, b.now).error == "claimed" and b.g.s.coins == coins, "trofeo único")
	check(b.g.apply({"op": "buy", "kind": "seed", "item": "radish", "count": 1}, b.now).ok, "se sigue jugando")
	b.play_on()
	eq([b.g.s.level, b.g.s.version, b.g.s.claimed], [Cat.MAX_LEVEL, Game.STATE_VERSION, true], "hasta el último nivel")
	eq(b.rejected, [], "sin órdenes rechazadas después del trofeo")
	b.on_op = Callable()
	for l in b.log_lines:
		print("    ", l)
