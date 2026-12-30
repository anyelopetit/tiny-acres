extends RefCounted
## Pasa una partida de la versión 0.2 (game.gd + farming.gd) a la campaña de core/.
## No modifica la original. Devuelve null si no hay una finca 0.2 válida.
##
## Se conservan nivel, XP, monedas, energía, agua, semillas, productos, herramientas, casa,
## obras, edificios, lotes en marcha, terrenos, cultivos y avance de misiones.
## El mapa es otro: los edificios y cultivos se recolocan, y los adornos quedan guardados.

const Old := preload("res://farming.gd")
const Game := preload("res://core/game.gd")
const Cat := Game.Cat
const Map := Game.Map
const CROPS: Array[String] = ["radish", "carrot", "wheat", "corn", "tomato"]
const DECOR: Array[String] = ["fence", "path", "flowers", "bench"]
## edificio: [terminado, fin de obra, fin del lote]
const SITES := {
	"coop": ["coop", "coop_ready", "batch"], "mill": ["mill", "mill_ready", "grind"],
	"oven": ["oven", "oven_ready", "bake"], "stand": ["stall", "stall_ready", ""],
}


static func convert(old: Dictionary, now: int) -> RefCounted:
	if int(old.get("seed", 0)) == 0 or not old.has("farm") or not Old.valid(old.farm):
		return null
	var f: Dictionary = old.farm.duplicate(true)
	Old.upgrade(f)
	var g = Game.create(int(old.seed), maxi(now, int(f.last)))
	var s: Dictionary = g.s
	s.level = int(old.level)
	s.xp = int(old.xp)
	s.coins = int(old.coins)
	s.energy = int(old.energy)
	s.energy_at = int(f.tick)
	s.water = int(f.water)
	s.axe = int(f.axe)
	s.pick = int(f.pickaxe)
	s.house = int(f.house)
	s.trophy = int(f.trophy) > 0
	s.claimed = s.trophy
	s.sectors = f.lots.map(func(lot): return Game.key(Vector2i(int(lot) % 8, int(lot) / 8)))
	s.seeds = {}
	s.plots = {}
	for i in CROPS.size():
		_put(s.seeds, CROPS[i], f.seeds[i])
		_put(s.items, CROPS[i], f.stock[i])
	for pair in [["wood", "wood"], ["stone", "stone"], ["egg", "eggs"], ["flour", "flour"], ["bread", "bread"]]:
		_put(s.items, pair[0], f[pair[1]])
	_stats(s, f)

	if int(f.finish) > 0:
		s.work = {"kind": "house", "stage": s.house + 1, "ready_at": int(f.finish)}
	for c in Game._cells(g.house_rect()):
		_free(g, c)
	for kind in SITES:
		_building(g, f, kind)
	var pieces: Array = f.placed.values().map(func(v): return int(v))
	for i in DECOR.size():
		_put(s.stored, DECOR[i], int(f.stash[i]) + pieces.count(i))
	_crops(g, f)
	g.tick(s.time)
	g._fill_orders()
	return g


static func _stats(s: Dictionary, f: Dictionary) -> void:
	var radishes := int(f.sold) + int(f.stock[0])
	var cleared: Array = f.cleared
	var watered: int = f.beds.filter(func(b): return b[0] >= 0 and b[1] > 0).size()
	var values := {
		"harvest_radish": radishes, "sold_radish": f.sold, "water": radishes + watered,
		"harvest_carrot": f.carrots, "orders": f.orders, "made_egg": f.laid, "made_flour": f.milled,
		"made_bread": f.baked, "specials": f.special, "basket": f.trophy,
		"clear_tree": int(cleared[0]) + int(cleared[1]), "clear_rock": int(cleared[2]) + int(cleared[3]),
		"clear_log": Old.LOGS.filter(func(id): return id in f.removed).size(),
		"built_fence": Old.fences(f) + int(f.stash[0]),
	}
	for id in values:
		_put(s.stats, id, values[id])
	if s.level == 5:
		s.orders_at_5 = maxi(0, int(f.orders) - int(f.new_orders))


static func _building(g, f: Dictionary, kind: String) -> void:
	var keys: Array = SITES[kind]
	var ready_at := int(f[keys[1]])
	if int(f[keys[0]]) == 0 and ready_at == 0:
		return
	var at := _site(g, kind)
	if at.x < 0:
		# Sin sitio: se devuelve lo que costó para volver a construirlo.
		g.s.coins += int(Cat.BUILDINGS[kind].coins)
		_put(g.s.items, "wood", Cat.BUILDINGS[kind].wood)
		_put(g.s.items, "stone", Cat.BUILDINGS[kind].stone)
		return
	var b := {"kind": kind, "x": at.x, "y": at.y, "rot": 0}
	for c in Game._cells(Game.rect_of(b)):
		_free(g, c)
	_free(g, Game.front_of(b))
	var uid := str(g.s.next_uid)
	g.s.next_uid += 1
	if ready_at > 0:
		b.building = true
		g.s.work = {"kind": kind, "uid": uid, "ready_at": ready_at}
	elif keys[2] != "" and int(f[keys[2]]) > 0:
		b.batch_at = int(f[keys[2]]) - int(Cat.RECIPES[kind].time)
	g.s.placed[uid] = b


## El sitio con menos que despejar. Prefiere no tocar troncos, que cuentan para una misión.
static func _site(g, kind: String) -> Vector2i:
	var size: Vector2i = Cat.BUILDINGS[kind].size
	var best := Vector2i(-1, -1)
	var best_cost := 1 << 30
	for at in g._owned_cells():
		var cost := 0
		var front := Vector2i(at.x + size.x / 2, at.y + size.y)
		for c in Game._cells(Rect2i(at, size)) + [front]:
			if not g.owns(c) or Map.PLOT.has_point(c) or c.y == Map.WEST_EXIT.y or g.placed_at(c) != "" or _is_front(g, c):
				cost = 1 << 30
				break
			cost += {"": 0, "weed": 1, "tree": 20, "rock": 20, "log": 500}[g.obstacle_at(c)]
		if cost < best_cost and _reachable(g, kind, at):
			best = at
			best_cost = cost
	return best


## La nueva pieza no puede encerrar la casa ni los edificios ya colocados.
static func _reachable(g, kind: String, at: Vector2i) -> bool:
	var solid: Dictionary = g._solid_cells()
	var b := {"kind": kind, "x": at.x, "y": at.y, "rot": 0}
	var fronts := [Map.WEST_EXIT, Game.front_of(b)]
	for uid in g.s.placed:
		fronts.append(Game.front_of(g.s.placed[uid]))
	solid.erase(Game.front_of(b))
	for c in Game._cells(Game.rect_of(b)):
		solid[c] = true
	var reach := Map.flood(Map.EXIT, func(c: Vector2i) -> bool: return g.owns(c) and not solid.has(c))
	return fronts.all(func(c): return reach.has(c))


static func _is_front(g, c: Vector2i) -> bool:
	for uid in g.s.placed:
		if Game.front_of(g.s.placed[uid]) == c:
			return true
	return false


## Replanta lo que estaba en la tierra con el mismo tiempo pendiente. Si faltara sitio,
## lo maduro va a la mochila y lo demás vuelve como semilla.
static func _crops(g, f: Dictionary) -> void:
	var spots: Array[Vector2i] = []
	for c in g._owned_cells():
		if c != Map.EXIT and c.y != Map.WEST_EXIT.y and not Map.house_rect(Cat.HOUSE[5].size).has_point(c) \
				and g.obstacle_at(c) in ["", "weed"] and g.placed_at(c) == "" and not _is_front(g, c):
			spots.append(c)
	spots.sort_custom(func(a, b): return _distance(a) < _distance(b))
	for bed in f.beds:
		if int(bed[0]) < 0:
			continue
		var crop := CROPS[int(bed[0])]
		var ready_at := int(bed[1])
		if spots.is_empty():
			var ripe: bool = ready_at > 0 and ready_at <= g.s.time
			Game._add(g.s.items if ripe else g.s.seeds, crop, 1)
			g.s.xp += Cat.CROPS[crop].xp if ripe else 0
			continue
		var c: Vector2i = spots.pop_front()
		_free(g, c)
		g.s.plots[Game.key(c)] = {"crop": crop, "watered_at": -1 if ready_at == 0 else ready_at - int(Cat.CROPS[crop].time)}


## Primero las filas al sur de la casa, que ninguna obra ocupa.
static func _distance(c: Vector2i) -> int:
	var d := c - Map.EXIT
	return absi(d.x) + absi(d.y) + (0 if d.y > 0 else 100) + c.x % 2


static func _free(g, c: Vector2i) -> void:
	if g.obstacle_at(c) != "":
		g._remove_obstacle(c)


static func _put(bag: Dictionary, id: String, n: Variant) -> void:
	if int(n) > 0:
		Game._add(bag, id, int(n))
