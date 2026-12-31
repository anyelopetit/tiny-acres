extends RefCounted
## Simulación de una finca, sin nodos ni interfaz (issues #4 a #13).
##
## Uso: var g = Game.create(semilla, ahora); g.apply({"op": "water", "x": 30, "y": 33}, ahora)
## Cada orden se aplica entera o no se aplica. Con "id", repetirla no la ejecuta dos veces.
## `ahora` es la hora UTC en segundos. Si el reloj retrocede, la finca espera; nunca duplica.

const Cat := preload("catalog.gd")
const Map := preload("world_map.gd")

## Una app anterior rechaza una versión que no conoce, en vez de abrirla mal. La finca pasa a la 2
## al entrar en el nivel 11; hasta entonces sirve también en la app de 10 niveles.
const STATE_VERSION := 2
## Campos añadidos después de la primera versión: si faltan, se usa su valor inicial.
const LATER := ["since", "today", "streak"]
const OP_MEMORY := 200

## Diferencia con UTC, en segundos. El día de las tareas cambia a medianoche del teléfono.
static var zone: int = phone_zone()

## Estado completo y guardable: solo diccionarios, listas, textos, enteros y booleanos.
var s := {}

var _obstacles := {}
var _events: Array[Dictionary] = []


static func create(map_seed: int, now: int, player_name := "") -> RefCounted:
	var g = new()
	g._obstacles = Map.generate(map_seed)
	g.s = {
		"version": 1, "map_version": Map.VERSION, "seed": map_seed, "rev": 0,
		"started": now, "time": now, "name": player_name,
		"level": 0, "xp": 0, "claimed": false, "trophy": false,
		"coins": Cat.START_COINS, "energy": Cat.ENERGY_BASE, "energy_at": now, "water": Cat.WATER_MAX,
		"items": {}, "seeds": Cat.START_SEEDS.duplicate(), "axe": 1, "pick": 1,
		"sectors": ["3,3", "4,3", "3,4", "4,4"], "removed": {}, "plots": {},
		"house": 0, "work": {}, "placed": {}, "stored": {}, "next_uid": 1,
		"orders": [], "order_n": 0, "order_swap_at": 0, "orders_at_5": 0,
		"stats": {}, "since": {}, "today": {}, "ops": [],
		"streak": {"count": 0, "last": -1, "jokers": 0, "chests": []},
	}
	for c in Map.SPROUTS:
		g.s.plots[key(c)] = {"crop": "radish", "watered_at": -1}
	return g


## Reconstruye una partida desde su estado guardado. Devuelve null si no es válido.
static func from_state(state: Dictionary) -> RefCounted:
	if not state.get("version") in range(1, STATE_VERSION + 1) or state.get("map_version") != Map.VERSION:
		return null
	var g = create(int(state.get("seed", 0)), 0)
	var loaded := state.duplicate(true)
	for k in LATER:
		if not loaded.has(k):
			loaded[k] = g.s[k]
	for k in g.s:
		if not loaded.has(k) or typeof(loaded[k]) != typeof(g.s[k]):
			return null
	if loaded.level < 0 or loaded.level > Cat.MAX_LEVEL:
		return null
	g.s = loaded
	return g


static func phone_zone() -> int:
	return Time.get_time_zone_from_system().bias * 60


## Aplica una orden. Devuelve {ok, error, events}. `error` es un código, no un texto visible.
func apply(op: Dictionary, now: int) -> Dictionary:
	_events = []
	tick(now)
	var id := str(op.get("id", ""))
	if id != "" and s.ops.has(id):
		return {"ok": true, "error": "", "repeated": true, "events": _events}
	var before: Dictionary = s
	var events_before := _events.duplicate()
	s = before.duplicate(true)
	var error: String = _run(op)
	if error != "":
		s = before
		_events = events_before
		return {"ok": false, "error": error, "events": _events}
	if id != "":
		s.ops.append(id)
		if s.ops.size() > OP_MEMORY:
			s.ops.pop_front()
	_level_up()
	_fill_orders()
	s.rev += 1
	return {"ok": true, "error": "", "events": _events}


## Pone la finca al día: energía y obra. Cultivos y lotes se calculan por su hora de inicio.
func tick(now: int) -> void:
	s.time = maxi(s.time, now)
	if not s.work.is_empty() and s.time >= s.work.ready_at:
		var w: Dictionary = s.work
		s.work = {}
		if w.kind == "house":
			s.house = w.stage
		else:
			s.placed[w.uid].erase("building")
		_event("work_done", {"kind": w.kind})
		s.rev += 1
	_new_day()
	var top := energy_max()
	if s.energy >= top:
		s.energy_at = s.time
	else:
		var gained: int = (s.time - s.energy_at) / Cat.ENERGY_SECONDS
		if gained > 0:
			s.energy_at += gained * Cat.ENERGY_SECONDS
			s.energy = mini(top, s.energy + gained)
			if s.energy == top:
				s.energy_at = s.time


func _run(op: Dictionary) -> String:
	var c := Vector2i(int(op.get("x", -1)), int(op.get("y", -1)))
	match str(op.get("op", "")):
		"till": return _near(op, c, _till)
		"sow": return _near(op, c, _sow.bind(str(op.get("crop", ""))))
		"water": return _near(op, c, _water)
		"helped": return _helped(c, int(op.get("at", s.time)))
		"harvest": return _near(op, c, _harvest)
		"clear": return _near(op, c, _clear)
		"sow_many": return _many(op, "sow")
		"water_many": return _many(op, "water")
		"refill": return _refill()
		"buy": return _buy(str(op.get("kind", "")), str(op.get("item", "")), int(op.get("count", 0)))
		"sell": return _sell(str(op.get("item", "")), int(op.get("count", 0)))
		"rescue": return _rescue()
		"claim": return _claim()
		"tool": return _tool(str(op.get("item", "")))
		"buy_sector": return _buy_sector(Vector2i(int(op.get("sx", -1)), int(op.get("sy", -1))))
		"upgrade_house": return _upgrade_house(bool(op.get("confirm", false)))
		"build": return _build(str(op.get("item", "")), c, int(op.get("rot", 0)))
		"move": return _move(str(op.get("uid", "")), c, int(op.get("rot", 0)))
		"store": return _store(str(op.get("uid", "")))
		"start_batch": return _start_batch(str(op.get("uid", "")))
		"collect_batch": return _collect_batch(str(op.get("uid", "")))
		"deliver_order": return _deliver_order(int(op.get("index", -1)))
		"swap_order": return _swap_order(int(op.get("index", -1)))
		"deliver_special": return _deliver_special()
		"deliver_basket": return _deliver_basket()
		"claim_task": return "expired" if _old_day(op) else _claim_task(int(op.get("index", -1)))
		"swap_task": return "expired" if _old_day(op) else _swap_task(int(op.get("index", -1)))
		"rename": return _rename(str(op.get("name", "")))
	return "unknown_op"


# --- Consultas para la interfaz ------------------------------------------------

static func key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


static func cell_of(k: String) -> Vector2i:
	var p := k.split(",")
	return Vector2i(int(p[0]), int(p[1]))


func energy_max() -> int:
	return Cat.ENERGY_BASE + Cat.ENERGY_PER_LEVEL * int(s.level)


func item(id: String) -> int:
	return s.items.get(id, 0)


func owns(c: Vector2i) -> bool:
	return s.sectors.has(key(Map.sector_of(c)))


func obstacle_at(c: Vector2i) -> String:
	var kind: String = _obstacles.get(c, "")
	if kind == "" or s.removed.get(key(Map.sector_of(c)), []).has(_index(c)):
		return ""
	return kind


## Lo que cuesta retirar el obstáculo de una casilla. El hacha II y el pico II ahorran 1 de energía.
func clear_cost(c: Vector2i) -> int:
	var kind := obstacle_at(c)
	if kind == "tree":
		return Cat.TREES[Map.species(c, s.seed)].energy - int(s.axe >= 2)
	return Cat.OBSTACLES[kind].energy - int(kind == "rock" and s.pick >= 2)


func house_rect() -> Rect2i:
	var stage: int = s.house
	if s.work.get("kind", "") == "house":
		stage = s.work.stage
	return Map.house_rect(Cat.HOUSE[stage].size)


## uid de la construcción que ocupa la casilla, o "".
func placed_at(c: Vector2i) -> String:
	for uid in s.placed:
		if rect_of(s.placed[uid]).has_point(c):
			return uid
	return ""


static func rect_of(b: Dictionary) -> Rect2i:
	return Rect2i(Vector2i(b.x, b.y), _turned(b.kind, b.rot))


## "", "tilled", "dry", "growing" o "ripe".
func plot_state(c: Vector2i) -> String:
	var p = s.plots.get(key(c))
	if p == null:
		return ""
	if p.crop == "":
		return "tilled"
	if p.watered_at < 0:
		return "dry"
	return "ripe" if s.time >= p.watered_at + Cat.CROPS[p.crop].time else "growing"


func active_crops() -> int:
	var n := 0
	for k in s.plots:
		if s.plots[k].crop != "":
			n += 1
	return n


## "building", "idle", "working" o "ready".
func batch_state(uid: String) -> String:
	var b: Dictionary = s.placed[uid]
	if b.has("building"):
		return "building"
	if not b.has("batch_at"):
		return "idle"
	return "ready" if s.time >= b.batch_at + Cat.RECIPES[b.kind].time else "working"


func walkable(c: Vector2i) -> bool:
	return owns(c) and not _solid(c)


## Camino hasta la casilla o, si no se puede pisar, hasta una vecina. Vacío si no hay ruta.
func path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var solid := _solid_cells()
	var goals := {}
	if owns(to) and not solid.has(to):
		goals[to] = true
	else:
		for d in Map.DIRS:
			if owns(to + d) and not solid.has(to + d):
				goals[to + d] = true
	var out: Array[Vector2i] = []
	if not owns(from) or goals.is_empty():
		return out
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if goals.has(c):
			while c != from:
				out.push_front(c)
				c = came[c]
			out.push_front(from)
			return out
		for d in Map.DIRS:
			var n := c + d
			if not came.has(n) and owns(n) and not solid.has(n):
				came[n] = c
				queue.append(n)
	return out


func sector_price() -> int:
	return Cat.SECTOR_PRICE * (s.sectors.size() - 3)


## Misión actual: objetivos con su avance, premio, XP necesaria y si se puede reclamar.
func mission() -> Dictionary:
	var m: Dictionary = Cat.MISSIONS[s.level]
	var goals := []
	var done := true
	for g in m.goals:
		var have: int = goal_value(g[0]) - s.since.get(g[0], 0)
		done = done and have >= g[1]
		goals.append({"id": g[0], "have": mini(have, g[1]), "need": g[1]})
	return {
		"goals": goals, "xp": m.xp, "coins": m.coins, "claimed": s.claimed,
		"can_claim": done and not s.claimed,
		"xp_needed": Cat.XP_TO_LEAVE[s.level] if s.level < Cat.MAX_LEVEL else 0,
	}


func goal_value(id: String) -> int:
	match id:
		"house", "axe", "pick": return s[id]
		"sectors": return s.sectors.size() - 4
		"orders_since_5": return stat("orders") - int(s.orders_at_5)
	if id.begins_with("has_"):
		for uid in s.placed:
			if s.placed[uid].kind == id.substr(4) and not s.placed[uid].has("building"):
				return 1
		return 0
	return stat(id)


func stat(id: String) -> int:
	return s.stats.get(id, 0)


## Lo que se paga por un pedido: venta × 1,2, redondeado arriba.
static func order_pay(goods: Dictionary) -> int:
	var v := 0
	for i in goods:
		v += Cat.SELL[i] * int(goods[i])
	return (v * 6 + 4) / 5


## XP de un pedido. Hasta el nivel 10 es fija.
func order_xp(goods: Dictionary) -> int:
	if s.level <= Cat.TROPHY_LEVEL:
		return Cat.ORDER_XP
	return maxi(Cat.ORDER_XP, order_pay(goods) * 5 / 6 / Cat.ORDER_XP_VALUE)


## Segundos que faltan para poder entregar el pedido de ese hueco.
func order_wait(index: int) -> int:
	return maxi(0, int(s.orders[index].get("ready_at", 0)) - s.time)


## Código que impide construir ahí, o "" si se puede. Para pintar la vista previa.
func build_error(kind: String, at: Vector2i, rot: int, ignore_uid := "") -> String:
	if not Cat.BUILDINGS.has(kind):
		return "unknown_item"
	var info: Dictionary = Cat.BUILDINGS[kind]
	var area := Rect2i(at, _turned(kind, rot))
	var decor: bool = info.get("decor", false)
	for c in _cells(area):
		if not owns(c):
			return "not_owned"
		if obstacle_at(c) != "" or s.plots.has(key(c)) or house_rect().has_point(c):
			return "occupied"
		if not decor and Map.PLOT.has_point(c):
			return "reserved"
		if info.blocks and c == Map.EXIT:
			return "exit_blocked"
		var other := placed_at(c)
		if other != "" and other != ignore_uid:
			return "occupied"
	if info.blocks:
		var b := {"kind": kind, "x": at.x, "y": at.y, "rot": rot}
		return _route_error(house_rect(), b, ignore_uid)
	return ""


# --- Cultivos y recursos -------------------------------------------------------

func _near(op: Dictionary, c: Vector2i, action: Callable) -> String:
	if not owns(c):
		return "not_owned"
	if op.has("from_x"):
		var d := Vector2i(int(op.from_x), int(op.from_y)) - c
		if absi(d.x) + absi(d.y) > 1:
			return "too_far"
	return action.call(c)


## Riego o siembra arrastrando. Hace lo que alcance y falla solo si no pudo con ninguna.
func _many(op: Dictionary, what: String) -> String:
	if s.level < Cat.DRAG_LEVEL:
		return "level"
	var error := "nothing_to_do"
	var done := 0
	for k in op.get("cells", []):
		var c := cell_of(str(k))
		if not owns(c):
			continue
		var crop := str(op.get("crop", ""))
		if what == "sow" and op.get("buy", false) and s.seeds.get(crop, 0) == 0 and _sow_error(c, crop) == "no_seeds":
			_buy("seed", crop, 1)
		var e: String = _sow(c, crop) if what == "sow" else _water(c)
		if e == "":
			done += 1
		else:
			error = e
	return "" if done > 0 else error


func _till(c: Vector2i) -> String:
	if s.plots.has(key(c)) or _solid(c) or obstacle_at(c) != "" or placed_at(c) != "" or c == Map.EXIT:
		return "occupied"
	s.plots[key(c)] = {"crop": "", "watered_at": -1}
	return ""


func _sow_error(c: Vector2i, crop: String) -> String:
	if not Cat.CROPS.has(crop):
		return "unknown_item"
	if s.level < Cat.CROPS[crop].level:
		return "level"
	if plot_state(c) != "tilled":
		return "not_tilled"
	if active_crops() >= Cat.CROP_LIMIT[s.level]:
		return "crop_limit"
	if s.seeds.get(crop, 0) < 1:
		return "no_seeds"
	return ""


func _sow(c: Vector2i, crop: String) -> String:
	var e := _sow_error(c, crop)
	if e == "":
		_add(s.seeds, crop, -1)
		s.plots[key(c)].crop = crop
	return e


func _water(c: Vector2i) -> String:
	if plot_state(c) != "dry":
		return "not_dry"
	if s.water < 1:
		return "no_water"
	s.water -= 1
	s.plots[key(c)].watered_at = s.time
	_count("water")
	return ""


## Riego de un amigo: no gasta agua y cuenta desde que ocurrió, aunque la finca estuviera cerrada.
func _helped(c: Vector2i, at: int) -> String:
	if plot_state(c) != "dry":
		return "not_dry"
	s.plots[key(c)].watered_at = clampi(at, s.started, s.time)
	return ""


func _harvest(c: Vector2i) -> String:
	if plot_state(c) != "ripe":
		return "not_ripe"
	var crop: String = s.plots[key(c)].crop
	s.plots[key(c)] = {"crop": "", "watered_at": -1}
	_add(s.items, crop, 1)
	_count("harvest_" + crop)
	if s.level <= Cat.TROPHY_LEVEL or Cat.CROPS[crop].time > Cat.SHORT_CROP:
		_xp(Cat.CROPS[crop].xp)
	elif s.today.short < Cat.SHORT_LIMIT:
		s.today.short += 1
		_xp(Cat.CROPS[crop].xp)
	else:
		_event("no_xp", {"item": crop})
	_event("got", {"item": crop, "count": 1})
	return ""


func _clear(c: Vector2i) -> String:
	var kind := obstacle_at(c)
	if kind == "":
		return "nothing_to_do"
	if kind == "log" and s.axe < 3:
		return "tool"
	var cost := clear_cost(c)
	if s.energy < cost:
		return "no_energy"
	s.energy -= cost
	_remove_obstacle(c)
	for i in Cat.OBSTACLES[kind].gives:
		_add(s.items, i, Cat.OBSTACLES[kind].gives[i])
		_event("got", {"item": i, "count": Cat.OBSTACLES[kind].gives[i]})
	_count("clear_" + kind)
	return ""


func _refill() -> String:
	if s.water == Cat.WATER_MAX:
		return "nothing_to_do"
	s.water = Cat.WATER_MAX
	return ""


# --- Mercado -------------------------------------------------------------------

func _buy(kind: String, id: String, count: int) -> String:
	if count < 1 or count > 9999:
		return "count"
	if kind == "seed" and Cat.CROPS.has(id):
		if s.level < Cat.CROPS[id].level:
			return "level"
		if not _pay({"coins": Cat.CROPS[id].cost * count}):
			return "no_coins"
		_add(s.seeds, id, count)
		return ""
	if kind == "material" and Cat.MATERIAL_COST.has(id):
		if not _pay({"coins": Cat.MATERIAL_COST[id] * count}):
			return "no_coins"
		_add(s.items, id, count)
		return ""
	return "unknown_item"


func _sell(id: String, count: int) -> String:
	if not Cat.SELL.has(id):
		return "unknown_item"
	if count < 1:
		return "count"
	if item(id) < count:
		return "no_items"
	_add(s.items, id, -count)
	s.coins += Cat.SELL[id] * count
	_count("sold_" + id, count)
	return ""


func can_rescue() -> bool:
	if s.coins >= Cat.CROPS.radish.cost or active_crops() > 0:
		return false
	for k in s.seeds:
		if s.seeds[k] > 0:
			return false
	for i in Cat.SELL:
		if item(i) > 0:
			return false
	for uid in s.placed:
		if s.placed[uid].has("batch_at"):
			return false
	return true


func _rescue() -> String:
	if not can_rescue():
		return "not_needed"
	_add(s.seeds, "radish", Cat.RESCUE_SEEDS)
	# Garantiza una casilla utilizable, aunque todo esté ocupado.
	for c in _owned_cells():
		if s.plots.has(key(c)) or _till(c) == "":
			return ""
	for c in _owned_cells():
		if obstacle_at(c) == "weed":
			_remove_obstacle(c)
			return _till(c)
	for uid in s.placed.keys():
		if Cat.BUILDINGS[s.placed[uid].kind].get("decor", false):
			_store(uid)
			return ""
	return ""


# --- Misiones, herramientas y terreno ------------------------------------------

func _claim() -> String:
	if s.claimed:
		return "claimed"
	var m := mission()
	if not m.can_claim:
		return "not_done"
	s.claimed = true
	s.coins += m.coins
	_xp(m.xp)
	_event("claimed", {"level": s.level})
	if s.level == Cat.TROPHY_LEVEL:
		s.trophy = true
		_event("trophy", {})
	return ""


func _level_up() -> void:
	if s.claimed and s.level < Cat.MAX_LEVEL and s.xp >= Cat.XP_TO_LEAVE[s.level]:
		s.level += 1
		s.claimed = false
		if s.level == 5:
			s.orders_at_5 = stat("orders")
		if s.level > Cat.TROPHY_LEVEL:
			s.version = STATE_VERSION
			s.since = {}
			for goal in Cat.MISSIONS[s.level].goals:
				s.since[goal[0]] = goal_value(goal[0])
		_event("level_up", {"level": s.level})
		_fill_tasks()


func _tool(id: String) -> String:
	if not Cat.TOOLS.has(id):
		return "unknown_item"
	var t: Dictionary = Cat.TOOLS[id]
	if s.house < 1:
		return "house"
	if s.level < t.level:
		return "level"
	if s[t.tool] != t.to - 1:
		return "claimed" if s[t.tool] >= t.to else "tool"
	if not _pay(t):
		return "no_materials"
	s[t.tool] = t.to
	return ""


func can_buy_sector(sector: Vector2i) -> String:
	if not Map.is_inner_sector(sector):
		return "not_for_sale"
	if s.sectors.has(key(sector)):
		return "claimed"
	if s.level < 3:
		return "level"
	for d in Map.DIRS:
		if s.sectors.has(key(sector + d)):
			return "" if s.coins >= sector_price() else "no_coins"
	return "not_adjacent"


func _buy_sector(sector: Vector2i) -> String:
	var e := can_buy_sector(sector)
	if e == "":
		s.coins -= sector_price()
		s.sectors.append(key(sector))
	return e


# --- Casa y construcciones -----------------------------------------------------

func _upgrade_house(confirm: bool) -> String:
	if s.house + 1 >= Cat.HOUSE.size():
		return "claimed"
	if not s.work.is_empty():
		return "builder_busy"
	var next: Dictionary = Cat.HOUSE[s.house + 1]
	if s.level < next.level:
		return "level"
	var area := Map.house_rect(next.size)
	var give_back := []
	var decor := {}
	for c in _cells(area):
		if obstacle_at(c) != "":
			return "occupied"
		if s.plots.has(key(c)):
			give_back.append(key(c))
		var uid := placed_at(c)
		if uid != "":
			decor[uid] = true
	if not confirm and not (give_back.is_empty() and decor.is_empty()):
		return "needs_confirm"
	if not _pay(next):
		return "no_materials"
	for k in give_back:
		if s.plots[k].crop != "":
			_add(s.seeds, s.plots[k].crop, 1)
		s.plots.erase(k)
	for uid in decor:
		_store(uid)
	if _route_error(area, {}, "") != "":
		return "exit_blocked"
	s.work = {"kind": "house", "stage": s.house + 1, "ready_at": s.time + int(next.time)}
	return ""


func _build(kind: String, at: Vector2i, rot: int) -> String:
	if not Cat.BUILDINGS.has(kind):
		return "unknown_item"
	var info: Dictionary = Cat.BUILDINGS[kind]
	if s.level < info.level:
		return "level"
	if s.house < info.house:
		return "house"
	if info.get("single", false):
		for uid in s.placed:
			if s.placed[uid].kind == kind:
				return "claimed"
	var time: int = info.get("time", 0)
	if time > 0 and not s.work.is_empty():
		return "builder_busy"
	var e := build_error(kind, at, rot)
	if e != "":
		return e
	if s.stored.get(kind, 0) > 0:
		_add(s.stored, kind, -1)
	elif _pay(info):
		_count("built_" + kind)
	else:
		return "no_materials"
	var uid := str(s.next_uid)
	s.next_uid += 1
	s.placed[uid] = {"kind": kind, "x": at.x, "y": at.y, "rot": posmod(rot, 4)}
	if time > 0:
		s.placed[uid].building = true
		s.work = {"kind": kind, "uid": uid, "ready_at": s.time + time}
	_event("placed", {"uid": uid})
	return ""


func _move(uid: String, at: Vector2i, rot: int) -> String:
	if not s.placed.has(uid):
		return "unknown_item"
	var b: Dictionary = s.placed[uid]
	if b.has("building"):
		return "builder_busy"
	var e := build_error(b.kind, at, rot, uid)
	if e == "":
		b.x = at.x
		b.y = at.y
		b.rot = posmod(rot, 4)
	return e


func _store(uid: String) -> String:
	if not s.placed.has(uid):
		return "unknown_item"
	var kind: String = s.placed[uid].kind
	if not Cat.BUILDINGS[kind].get("decor", false):
		return "not_decor"
	s.placed.erase(uid)
	_add(s.stored, kind, 1)
	return ""


func _start_batch(uid: String) -> String:
	if not s.placed.has(uid) or not Cat.RECIPES.has(s.placed[uid].kind):
		return "unknown_item"
	if batch_state(uid) != "idle":
		return "busy"
	if not _take(Cat.RECIPES[s.placed[uid].kind]["in"]):
		return "no_items"
	s.placed[uid].batch_at = s.time
	return ""


func _collect_batch(uid: String) -> String:
	if not s.placed.has(uid) or not Cat.RECIPES.has(s.placed[uid].kind):
		return "unknown_item"
	if batch_state(uid) != "ready":
		return "not_ready"
	var r: Dictionary = Cat.RECIPES[s.placed[uid].kind]
	s.placed[uid].erase("batch_at")
	for i in r.out:
		_add(s.items, i, r.out[i])
		_count("made_" + i, r.out[i])
		_event("got", {"item": i, "count": r.out[i]})
	_xp(r.xp)
	return ""


# --- Pedidos y entregas --------------------------------------------------------

func _fill_orders() -> void:
	if s.level < Cat.ORDER_LEVEL:
		return
	var slots := Cat.ORDER_SLOTS + goal_value("has_stand")
	while s.orders.size() < slots:
		s.orders.append(_new_order())


## Pedidos deterministas: misma semilla y número de pedido, mismas opciones.
func _new_order() -> Dictionary:
	var pool: Array[String] = []
	for crop in Cat.CROPS:
		if s.level >= Cat.CROPS[crop].level:
			pool.append(crop)
	for kind in Cat.RECIPES:
		if goal_value("has_" + kind) > 0:
			pool.append(Cat.RECIPES[kind].out.keys()[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.seed) * 1000003 + int(s.order_n) * 104729 + 3
	s.order_n += 1
	var goods := {}
	for i in rng.randi_range(1, 3):
		var id := pool[rng.randi_range(0, pool.size() - 1)]
		pool.erase(id)
		goods[id] = rng.randi_range(1, 2) if not Cat.CROPS.has(id) else rng.randi_range(2, 4)
	return {"n": s.order_n, "goods": goods}


func _deliver_order(index: int) -> String:
	if index < 0 or index >= s.orders.size():
		return "unknown_item"
	if order_wait(index) > 0:
		return "wait"
	var goods: Dictionary = s.orders[index].goods
	if not _take(goods):
		return "no_items"
	s.coins += order_pay(goods)
	_xp(order_xp(goods))
	_count("orders")
	s.orders[index] = _new_order()
	if s.level > Cat.TROPHY_LEVEL:
		s.orders[index].ready_at = s.time + Cat.ORDER_REFILL_SECONDS
	return ""


func _swap_order(index: int) -> String:
	if index < 0 or index >= s.orders.size():
		return "unknown_item"
	if s.time < s.order_swap_at:
		return "wait"
	s.order_swap_at = s.time + Cat.ORDER_SWAP_SECONDS
	# Cambiar un pedido no acorta la espera de su hueco.
	var ready: int = s.orders[index].get("ready_at", 0)
	s.orders[index] = _new_order()
	if ready > s.time:
		s.orders[index].ready_at = ready
	return ""


func _deliver_special() -> String:
	if s.level < 9:
		return "level"
	if stat("specials") >= Cat.SPECIAL_COUNT:
		return "claimed"
	if not _take(Cat.SPECIAL):
		return "no_items"
	s.coins += order_pay(Cat.SPECIAL)
	_xp(Cat.ORDER_XP)
	_count("specials")
	return ""


func _deliver_basket() -> String:
	if stat("basket") > 0:
		return "claimed"
	if s.level < Cat.TROPHY_LEVEL:
		return "level"
	if s.house < 5 or goal_value("has_stand") == 0:
		return "house"
	if not _take(Cat.BASKET):
		return "no_items"
	_count("basket")
	return ""


func _rename(value: String) -> String:
	value = value.strip_edges()
	if value.is_empty() or value.length() > 16:
		return "name"
	s.name = value
	return ""


# --- Tareas diarias y racha ----------------------------------------------------

## Cambia de día. No sube `rev`: abrir la finca otra vez da el mismo resultado.
## Si el reloj o la zona retroceden, el día no se repite.
func _new_day() -> void:
	var day: int = (s.time + zone) / 86400
	if day <= s.today.get("day", -1):
		return
	# Lo que quedó hecho y sin recoger se cobra solo, y cuenta para la racha de su día.
	for i in s.today.get("tasks", []).size():
		if task_have(i) >= s.today.tasks[i].need and not s.today.tasks[i].claimed:
			_pay_task(i)
	s.today = {"day": day, "short": 0, "swapped": false, "tasks": [], "used": 0, "lost": 0}
	_miss_days(day)
	_fill_tasks()


func _miss_days(day: int) -> void:
	var k: Dictionary = s.streak
	if k.count == 0:
		return
	var missed: int = maxi(0, day - k.last - 1)
	var used: int = mini(missed, k.jokers)
	k.jokers -= used
	k.last += used
	s.today.used = used
	if missed > used:
		s.today.lost = k.count % Cat.STREAK_WEEK
		k.count -= s.today.lost
		k.last = day - 1


## Tres tareas según lo que ya hay en la finca: una rápida, una de producción y una de venta.
func _fill_tasks() -> void:
	if s.level < Cat.TASK_LEVEL or s.today.is_empty() or not s.today.tasks.is_empty():
		return
	for kind in 3:
		s.today.tasks.append(_new_task(kind, 0))


func _new_task(kind: int, turn: int) -> Dictionary:
	var taken: Array = s.today.tasks.map(func(t): return t.id)
	var pool: Array = _task_pool(kind).filter(func(t): return not taken.has(t[0]))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.seed) * 1000003 + int(s.today.day) * 7919 + kind * 31 + turn
	var pick: Array = pool[rng.randi_range(0, pool.size() - 1)]
	return {"id": pick[0], "need": pick[1], "base": stat(pick[0]), "claimed": false}


## [contador, cantidad]. Nada bloqueado ni que tarde TASK_MAX_SECONDS o más.
func _task_pool(kind: int) -> Array:
	var crops := Cat.CROPS.keys().filter(func(c): return s.level >= Cat.CROPS[c].level and Cat.CROPS[c].time < Cat.TASK_MAX_SECONDS)
	var many: int = clampi(Cat.CROP_LIMIT[s.level] / 2, 5, 20)
	var out := []
	match kind:
		0:
			out.append(["water", many])
			for c in crops:
				if Cat.CROPS[c].time <= Cat.SHORT_CROP:
					out.append(["harvest_" + c, many])
		1:
			for made in [["coop", "made_egg", 2], ["mill", "made_flour", 2], ["oven", "made_bread", 1]]:
				if goal_value("has_" + made[0]) > 0:
					out.append([made[1], made[2]])
			for c in crops.slice(-2):
				out.append(["harvest_" + c, many])
			out.append(["harvest_radish", many])
		2:
			out.append(["orders", 1 if s.level < 5 else 2])
			out.append(["sold_" + crops.back(), many])
	return out


func task_have(index: int) -> int:
	var t: Dictionary = s.today.tasks[index]
	return clampi(stat(t.id) - t.base, 0, t.need)


## XP del tramo del nivel actual. En el último nivel se usa el tramo anterior.
func _stretch() -> int:
	var l: int = mini(s.level, Cat.MAX_LEVEL - 1)
	return Cat.XP_TO_LEAVE[l] - (Cat.XP_TO_LEAVE[l - 1] if l > 0 else 0)


func task_prize() -> Dictionary:
	return {"xp": maxi(1, _stretch() * Cat.TASK_XP / 100), "coins": _stretch() * Cat.TASK_COINS / 100}


func tasks_chest() -> int:
	return _stretch() * Cat.TASKS_CHEST_COINS / 100


## Hay alguna tarea terminada y sin cobrar.
func tasks_ready() -> bool:
	for i in s.today.get("tasks", []).size():
		if not s.today.tasks[i].claimed and task_have(i) >= s.today.tasks[i].need:
			return true
	return false


## La pantalla se quedó abierta y las tareas que muestra ya no son las de hoy.
func _old_day(op: Dictionary) -> bool:
	return op.has("day") and int(op.day) != s.today.day


func _claim_task(index: int) -> String:
	if index < 0 or index >= s.today.tasks.size():
		return "unknown_item"
	if s.today.tasks[index].claimed:
		return "claimed"
	if task_have(index) < s.today.tasks[index].need:
		return "not_done"
	_pay_task(index)
	return ""


func _pay_task(index: int) -> void:
	var prize := task_prize()
	s.today.tasks[index].claimed = true
	s.coins += prize.coins
	_xp(prize.xp)
	_count("daily")
	_event("task", {"index": index})
	_mark_day()
	if s.today.tasks.all(func(t): return t.claimed):
		s.coins += tasks_chest()
		_event("tasks_done", {})


## Una vez al día se puede cambiar una tarea sin terminar por otra del mismo tipo.
func _swap_task(index: int) -> String:
	if index < 0 or index >= s.today.tasks.size():
		return "unknown_item"
	if s.today.swapped or s.today.tasks[index].claimed:
		return "claimed"
	if task_have(index) >= s.today.tasks[index].need:
		return "nothing_to_do"
	s.today.swapped = true
	s.today.tasks[index] = _new_task(index, 1)
	return ""


func _mark_day() -> void:
	var k: Dictionary = s.streak
	if k.last == s.today.day:
		return
	k.last = s.today.day
	k.count += 1
	if k.count % Cat.STREAK_WEEK == 0:
		k.jokers = mini(Cat.JOKERS_MAX, k.jokers + 1)
	_event("streak", {"count": k.count})
	if Cat.STREAK_CHESTS.has(k.count) and not k.chests.has(k.count):
		k.chests.append(k.count)
		for id in Cat.STREAK_CHESTS[k.count]:
			_add(s.stored, id, Cat.STREAK_CHESTS[k.count][id])
		_event("chest", {"count": k.count})


# --- Utilidades ----------------------------------------------------------------

static func _index(c: Vector2i) -> int:
	return posmod(c.y, Map.SECTOR) * Map.SECTOR + posmod(c.x, Map.SECTOR)


static func _turned(kind: String, rot: int) -> Vector2i:
	var size: Vector2i = Cat.BUILDINGS[kind].size
	return Vector2i(size.y, size.x) if posmod(rot, 2) == 1 else size


## Casilla delante de la puerta: sur, oeste, norte o este según el giro.
static func front_of(b: Dictionary) -> Vector2i:
	var r := rect_of(b)
	match posmod(b.rot, 4):
		1: return Vector2i(r.position.x - 1, r.position.y + r.size.y / 2)
		2: return Vector2i(r.position.x + r.size.x / 2, r.position.y - 1)
		3: return Vector2i(r.end.x, r.position.y + r.size.y / 2)
	return Vector2i(r.position.x + r.size.x / 2, r.end.y)


static func _cells(r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			out.append(Vector2i(x, y))
	return out


func _owned_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k in s.sectors:
		out.append_array(_cells(Rect2i(cell_of(k) * Map.SECTOR, Vector2i(Map.SECTOR, Map.SECTOR))))
	return out


func _solid(c: Vector2i) -> bool:
	var kind := obstacle_at(c)
	if (kind != "" and Cat.OBSTACLES[kind].blocks) or house_rect().has_point(c):
		return true
	var uid := placed_at(c)
	return uid != "" and Cat.BUILDINGS[s.placed[uid].kind].blocks


func _solid_cells(house := house_rect(), ignore_uid := "") -> Dictionary:
	var out := {}
	for c in _obstacles:
		if owns(c) and _solid_obstacle(c):
			out[c] = true
	for c in _cells(house):
		out[c] = true
	for uid in s.placed:
		if uid != ignore_uid and Cat.BUILDINGS[s.placed[uid].kind].blocks:
			for c in _cells(rect_of(s.placed[uid])):
				out[c] = true
	return out


func _solid_obstacle(c: Vector2i) -> bool:
	return _obstacles[c] != "weed" and obstacle_at(c) != ""


## Comprueba que desde la casa se llegue a la salida oeste y a la puerta de cada edificio.
func _route_error(house: Rect2i, extra: Dictionary, ignore_uid: String) -> String:
	var solid := _solid_cells(house, ignore_uid)
	var fronts: Array[Vector2i] = [Map.WEST_EXIT]
	for uid in s.placed:
		if uid != ignore_uid and not Cat.BUILDINGS[s.placed[uid].kind].get("decor", false):
			fronts.append(front_of(s.placed[uid]))
	if not extra.is_empty():
		for c in _cells(rect_of(extra)):
			solid[c] = true
		if not Cat.BUILDINGS[extra.kind].get("decor", false):
			fronts.append(front_of(extra))
	var reach := Map.flood(Map.EXIT, func(c: Vector2i) -> bool: return owns(c) and not solid.has(c))
	for c in fronts:
		if not reach.has(c):
			return "exit_blocked"
	return ""


func _remove_obstacle(c: Vector2i) -> void:
	var k := key(Map.sector_of(c))
	if not s.removed.has(k):
		s.removed[k] = []
	s.removed[k].append(_index(c))


func _pay(cost: Dictionary) -> bool:
	if s.coins < cost.get("coins", 0) or item("wood") < cost.get("wood", 0) or item("stone") < cost.get("stone", 0):
		return false
	s.coins -= int(cost.get("coins", 0))
	_add(s.items, "wood", -int(cost.get("wood", 0)))
	_add(s.items, "stone", -int(cost.get("stone", 0)))
	return true


func _take(goods: Dictionary) -> bool:
	for i in goods:
		if item(i) < goods[i]:
			return false
	for i in goods:
		_add(s.items, i, -int(goods[i]))
	return true


static func _add(bag: Dictionary, id: String, n: int) -> void:
	var v: int = bag.get(id, 0) + n
	if v == 0:
		bag.erase(id)
	else:
		bag[id] = v


func _xp(n: int) -> void:
	s.xp += n


func _count(id: String, n := 1) -> void:
	s.stats[id] = stat(id) + n


func _event(kind: String, data: Dictionary) -> void:
	data.type = kind
	_events.append(data)
