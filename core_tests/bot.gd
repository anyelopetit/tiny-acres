extends RefCounted
## Jugador automático: completa la campaña con órdenes normales y el reloj simulado.

const Cat := preload("../core/catalog.gd")
const Map := preload("../core/world_map.gd")
const Game := preload("../core/game.gd")

var g
var now: int
var sectors: Array          # orden de expansión
var rejected: Array[String] = []
var log_lines: Array[String] = []
var on_op := Callable()     # permite guardar y recargar tras cada orden
var plots: Array[Vector2i] = []
var actions := 0


func _init(game, start: int, expansion: Array) -> void:
	g = game
	now = start
	sectors = expansion


func do(op: Dictionary) -> bool:
	now += 2
	actions += 1
	var r: Dictionary = g.apply(op, now)
	if not r.ok:
		rejected.append("%s -> %s" % [op, r.error])
	if on_op.is_valid():
		g = on_op.call(g)
	return r.ok


func at(op: String, c: Vector2i, more := {}) -> bool:
	more.merge({"op": op, "x": c.x, "y": c.y})
	return do(more)


func wait(seconds: int) -> void:
	now += seconds
	g.tick(now)


func grow(crop: String, count: int) -> void:
	var goal: int = g.item(crop) + count
	while g.item(crop) < goal:
		var n: int = mini(mini(goal - g.item(crop), Cat.CROP_LIMIT[g.s.level] - g.active_crops()), 12)
		n = mini(n, _affordable(crop))
		if n < 1:
			earn(Cat.CROPS[crop].cost)
			continue
		var used := _free_plots(n)
		var lack: int = used.size() - g.s.seeds.get(crop, 0)
		if lack > 0:
			do({"op": "buy", "kind": "seed", "item": crop, "count": lack})
		for c in used:
			at("sow", c, {"crop": crop})
			if g.s.water == 0:
				do({"op": "refill"})
			at("water", c)
		wait(Cat.CROPS[crop].time)
		for c in used:
			at("harvest", c)


func _affordable(crop: String) -> int:
	return g.s.coins / Cat.CROPS[crop].cost + g.s.seeds.get(crop, 0)


func _free_plots(n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	# Primero las filas al sur de la casa. El solar queda libre para las obras.
	var spots: Array[Vector2i] = []
	for y in [34, 35, 36, 37, 38]:
		for x in range(27, 38):
			spots.append(Vector2i(x, y))
	for c in g._owned_cells():
		if not Map.PLOT.has_point(c) and c.y != Map.WEST_EXIT.y and not spots.has(c):
			spots.append(c)
	for c in spots:
		if out.size() == n:
			return out
		if not g.owns(c) or g.placed_at(c) != "" or g.obstacle_at(c) in ["tree", "rock", "log"] or _front(c):
			continue
		if g.obstacle_at(c) == "weed":
			clear(c)
		if g.plot_state(c) == "":
			at("till", c)
		if g.plot_state(c) == "tilled":
			out.append(c)
	return out


func _front(c: Vector2i) -> bool:
	return g.s.placed.values().any(func(b): return Game.front_of(b) == c)


func clear(c: Vector2i) -> void:
	var cost: int = g.clear_cost(g.obstacle_at(c))
	while g.s.energy < cost:
		wait(Cat.ENERGY_SECONDS)
	at("clear", c)


func clear_kind(kind: String, count: int) -> void:
	for c in g._owned_cells():
		if count == 0:
			return
		if g.obstacle_at(c) == kind and not g.path(Map.EXIT, c).is_empty():
			clear(c)
			count -= 1


## Gana dinero con el mejor cultivo disponible.
func earn(coins: int) -> void:
	while g.s.coins < coins:
		if g.can_rescue():
			do({"op": "rescue"})
		if _affordable("radish") == 0:
			# Sin monedas ni semillas: vende algo de lo guardado, como haría cualquiera.
			for i in Cat.SELL:
				if g.item(i) > 0:
					do({"op": "sell", "item": i, "count": 1})
					break
			continue
		var crop := "radish"
		for c in Cat.CROPS:
			if g.s.level >= Cat.CROPS[c].level and _affordable(c) >= 4:
				crop = c
		grow(crop, clampi(_affordable(crop), 1, Cat.CROP_LIMIT[g.s.level]))
		do({"op": "sell", "item": crop, "count": g.item(crop)})


func afford(cost: Dictionary) -> void:
	for m in ["wood", "stone"]:
		var lack: int = cost.get(m, 0) - g.item(m)
		if lack > 0:
			clear_kind("tree" if m == "wood" else "rock", ceili(lack / 4.0))
			lack = cost.get(m, 0) - g.item(m)
		if lack > 0:
			earn(lack * 5)
			do({"op": "buy", "kind": "material", "item": m, "count": lack})
	earn(cost.get("coins", 0))


func house() -> void:
	var next: Dictionary = Cat.HOUSE[g.s.house + 1]
	for c in g._cells(Map.house_rect(next.size)):
		if g.obstacle_at(c) != "":
			clear(c)
	afford(next)
	do({"op": "upgrade_house", "confirm": true})
	wait(next.time)


func build(kind: String) -> String:
	afford(Cat.BUILDINGS[kind])
	var size: Vector2i = Cat.BUILDINGS[kind].size
	# Busca el lugar con menos que despejar, fuera del solar y de las filas de cultivo.
	var best := Vector2i(-1, -1)
	var best_cost := 9999
	for o in g._owned_cells():
		var cost := 0
		for c in g._cells(Rect2i(o, size)):
			var k: String = g.obstacle_at(c)
			if not g.owns(c) or Map.PLOT.has_point(c) or c.y == Map.WEST_EXIT.y or g.placed_at(c) != "" \
					or g.plot_state(c) != "" or (k == "log" and g.s.axe < 3):
				cost = 9999
				break
			cost += 0 if k == "" else g.clear_cost(k)
		if cost < best_cost and g._route_error(g.house_rect(), {"kind": kind, "x": o.x, "y": o.y, "rot": 0}, "") == "":
			best = o
			best_cost = cost
	for c in g._cells(Rect2i(best, size)):
		if g.obstacle_at(c) != "":
			clear(c)
	if not at("build", best, {"item": kind}):
		return ""
	wait(Cat.BUILDINGS[kind].get("time", 0))
	return str(g.s.next_uid - 1)


func batches(uid: String, count: int) -> void:
	var r: Dictionary = Cat.RECIPES[g.s.placed[uid].kind]
	for i in count:
		for need in r["in"]:
			if Cat.CROPS.has(need) and g.item(need) < r["in"][need]:
				grow(need, r["in"][need] - g.item(need))
		do({"op": "start_batch", "uid": uid})
		wait(r.time)
		do({"op": "collect_batch", "uid": uid})


func order() -> void:
	# Elige el primer hueco sin espera.
	var index := 0
	for i in g.s.orders.size():
		if g.order_wait(i) < g.order_wait(index):
			index = i
	wait(g.order_wait(index))
	var goods: Dictionary = g.s.orders[index].goods
	var ready := false
	# Se repite porque, para comprar semillas, puede haber vendido algo ya reunido.
	while not ready:
		ready = true
		for i in goods:
			if g.item(i) >= goods[i]:
				continue
			ready = false
			if not Cat.CROPS.has(i):
				wait(maxi(0, g.s.order_swap_at - now))
				do({"op": "swap_order", "index": index})
				return
			grow(i, goods[i] - g.item(i))
	do({"op": "deliver_order", "index": index})


func buy_sector() -> void:
	earn(g.sector_price())
	var c: Vector2i = sectors[g.s.sectors.size() - 4]
	do({"op": "buy_sector", "sx": c.x, "sy": c.y})


func finish_level() -> void:
	var level: int = g.s.level
	do({"op": "claim"})
	while g.s.level == level and level < Cat.TROPHY_LEVEL:
		if level >= 2:
			order()
		else:
			grow("radish", 3)
	log_lines.append("nivel %d completado: %.1f h, %d monedas, %d XP, %d acciones" % [
		level, (now - g.s.started) / 3600.0, g.s.coins, g.s.xp, actions])


func play_0_to_2() -> void:
	for c in Map.SPROUTS:
		at("water", c)
	wait(60)
	for c in Map.SPROUTS:
		at("harvest", c)
	do({"op": "sell", "item": "radish", "count": 3})
	finish_level()
	clear_kind("tree", 2)
	clear_kind("rock", 2)
	grow("carrot", 5)
	do({"op": "sell", "item": "carrot", "count": 5})
	finish_level()


func play_2_to_10() -> void:
	house()
	order()
	finish_level()                                   # 2
	buy_sector()
	afford(Cat.TOOLS.axe2)
	do({"op": "tool", "item": "axe2"})
	for x in [27, 28, 29]:
		if g.obstacle_at(Vector2i(x, 28)) != "":
			clear(Vector2i(x, 28))
		at("build", Vector2i(x, 28), {"item": "fence"})
	finish_level()                                   # 3
	house()
	var coop := build("coop")
	grow("corn", 1)
	batches(coop, 1)
	finish_level()                                   # 4
	afford(Cat.TOOLS.pick2)
	do({"op": "tool", "item": "pick2"})
	buy_sector()
	while g.goal_value("orders_since_5") < 3:
		order()
	finish_level()                                   # 5
	house()
	var mill := build("mill")
	batches(mill, 3)
	finish_level()                                   # 6
	afford(Cat.TOOLS.axe3)
	do({"op": "tool", "item": "axe3"})
	clear_kind("log", 2)
	buy_sector()
	finish_level()                                   # 7
	house()
	var oven := build("oven")
	batches(coop, 5)
	batches(mill, maxi(0, 11 - g.item("flour")))
	batches(oven, 4)
	finish_level()                                   # 8
	buy_sector()
	for i in 3:
		need_bread(coop, mill, oven, 2, 2)
		while g.item("tomato") < 2:
			grow("tomato", 2)
		do({"op": "deliver_special"})
	finish_level()                                   # 9
	house()
	build("stand")
	need_bread(coop, mill, oven, 5, 0)
	for i in ["tomato", "corn"]:
		if g.item(i) < 5:
			grow(i, 5 - g.item(i))
	do({"op": "deliver_basket"})
	finish_level()                                   # 10


## Del trofeo al último nivel, resolviendo cada misión según sus objetivos.
func play_on() -> void:
	while true:
		var level: int = g.s.level
		if not g.s.claimed:
			for goal in g.mission().goals:
				while g.goal_value(goal.id) - g.s.since.get(goal.id, 0) < goal.need:
					_work(goal.id)
			do({"op": "claim"})
		while g.s.level == level and level < Cat.MAX_LEVEL:
			order()
		log_lines.append("nivel %d completado: %.1f h, %d monedas, %d XP" % [level, (now - g.s.started) / 3600.0, g.s.coins, g.s.xp])
		if level == Cat.MAX_LEVEL:
			return


func _work(goal: String) -> void:
	var by := {}
	for uid in g.s.placed:
		by[g.s.placed[uid].kind] = uid
	match goal:
		"orders": order()
		"made_egg": batches(by.coop, 1)
		"made_flour": batches(by.mill, 1)
		"made_bread": need_bread(by.coop, by.mill, by.oven, g.item("bread") + 1, 0)
		"water": grow("radish", 3)
		"daily": _daily()
		_:
			var crop := goal.get_slice("_", 1)
			if goal.begins_with("sold_"):
				grow(crop, maxi(0, 4 - g.item(crop)))
				do({"op": "sell", "item": crop, "count": 4})
			else:
				grow(crop, 12)


func _daily() -> void:
	for i in g.s.today.tasks.size():
		if g.s.today.tasks[i].claimed:
			continue
		var day: int = g.s.today.day
		while g.s.today.day == day and g.task_have(i) < g.s.today.tasks[i].need:
			_work(g.s.today.tasks[i].id)
		if g.s.today.day == day:
			do({"op": "claim_task", "index": i})
		return
	wait(3600)


func need_bread(coop: String, mill: String, oven: String, bread: int, eggs: int) -> void:
	var lack: int = maxi(0, bread - g.item("bread"))
	batches(coop, maxi(0, ceili((lack + eggs - g.item("egg")) / 2.0)))
	batches(mill, maxi(0, lack - g.item("flour")))
	batches(oven, lack)
