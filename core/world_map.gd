extends RefCounted
## Mapa reproducible de 64×64 en sectores de 8×8 (issue #4). Misma semilla, mismo mapa.

const VERSION := 1
const SIZE := 64
const SECTOR := 8
const INNER := Rect2i(8, 8, 48, 48)   # casillas 8 a 55
const START := Rect2i(24, 24, 16, 16) # casillas 24 a 39
const CLEAR := Rect2i(29, 29, 5, 5)   # casillas 29 a 33
const PLOT := Rect2i(27, 27, 9, 9)    # solar reservado, casillas 27 a 35
const DOOR := Vector2i(31, 32)
const EXIT := Vector2i(31, 33)
const WEST_EXIT := Vector2i(24, 33)
const SPROUTS: Array[Vector2i] = [Vector2i(30, 33), Vector2i(32, 33), Vector2i(33, 33)]
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]


static func to_screen(cell: Vector2i) -> Vector2:
	return Vector2((cell.x - cell.y) * 32, (cell.x + cell.y) * 16)


## Inversa de to_screen: casilla cuyo rombo contiene el punto (coordenadas de mundo).
static func from_screen(p: Vector2) -> Vector2i:
	return Vector2i(roundi((p.x / 32.0 + p.y / 16.0) / 2.0), roundi((p.y / 16.0 - p.x / 32.0) / 2.0))


static func sector_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(SECTOR)), floori(cell.y / float(SECTOR)))


static func is_inner_sector(sector: Vector2i) -> bool:
	return INNER.has_point(sector * SECTOR)


static func house_rect(size: Vector2i) -> Rect2i:
	return Rect2i(DOOR.x - size.x / 2, DOOR.y - size.y + 1, size.x, size.y)


## Relieve: "hill", "river", "forest" fuera de la zona comprable; "grass" dentro.
static func terrain(cell: Vector2i, map_seed: int) -> String:
	if INNER.has_point(cell):
		return "grass"
	if cell.y < 8:
		return "hill"
	var bank := 58 + _rng(map_seed, 1, Vector2i(0, cell.y / 4)).randi_range(0, 1)
	return "river" if cell.x >= bank else "forest"


## Obstáculos iniciales de todos los sectores comprables: Vector2i -> tipo.
static func generate(map_seed: int) -> Dictionary:
	var out := {}
	_start_area(map_seed, out)
	for sy in range(1, 7):
		for sx in range(1, 7):
			var origin := Vector2i(sx, sy) * SECTOR
			if not START.has_point(origin):
				_sector(map_seed, Vector2i(sx, sy), out)
	return out


## Especie del árbol de una casilla: índice de Cat.TREES y columna de su dibujo.
static func species(c: Vector2i, map_seed: int) -> int:
	return absi(hash(Vector3i(c.x, c.y, map_seed))) % 4


static func _start_area(map_seed: int, out: Dictionary) -> void:
	var spots: Array[Vector2i] = []
	# El borde queda libre para que siempre se pueda pasar a los sectores vecinos.
	for y in range(START.position.y + 1, START.end.y - 1):
		for x in range(START.position.x + 1, START.end.x - 1):
			var c := Vector2i(x, y)
			if not PLOT.has_point(c) and c.y != WEST_EXIT.y:
				spots.append(c)
	var kinds: Array[String] = []
	for pair in [["tree", 12], ["rock", 8], ["log", 2]]:
		for i in pair[1]:
			kinds.append(pair[0])
	_scatter(_rng(map_seed, 2, Vector2i.ZERO), spots, kinds, START, EXIT, out)
	for y in range(START.position.y, START.end.y):
		for x in range(START.position.x, START.end.x):
			var c := Vector2i(x, y)
			if not CLEAR.has_point(c) and not out.has(c):
				out[c] = "weed"


static func _sector(map_seed: int, sector: Vector2i, out: Dictionary) -> void:
	var area := Rect2i(sector * SECTOR, Vector2i(SECTOR, SECTOR))
	var spots: Array[Vector2i] = []
	for y in range(area.position.y + 1, area.end.y - 1):
		for x in range(area.position.x + 1, area.end.x - 1):
			spots.append(Vector2i(x, y))
	var kinds: Array[String] = ["tree", "tree", "tree", "tree", "rock", "rock", "rock"]
	_scatter(_rng(map_seed, 2, sector), spots, kinds, area, area.position, out)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var c := Vector2i(x, y)
			if not out.has(c):
				out[c] = "weed"


## Reparte piezas y repite el reparto hasta que ninguna casilla libre quede encerrada.
static func _scatter(rng: RandomNumberGenerator, spots: Array[Vector2i], kinds: Array[String],
		area: Rect2i, origin: Vector2i, out: Dictionary) -> void:
	while true:
		for i in kinds.size():
			var j := rng.randi_range(i, spots.size() - 1)
			var t := spots[i]
			spots[i] = spots[j]
			spots[j] = t
		var blocked := {}
		for i in kinds.size():
			blocked[spots[i]] = true
		if area == START:
			var house := house_rect(Vector2i(3, 3))
			for y in range(house.position.y, house.end.y):
				for x in range(house.position.x, house.end.x):
					blocked[Vector2i(x, y)] = true
		var reach := flood(origin, func(c: Vector2i) -> bool: return area.has_point(c) and not blocked.has(c))
		if reach.size() == area.get_area() - blocked.size():
			for i in kinds.size():
				out[spots[i]] = kinds[i]
			return


static func flood(from: Vector2i, walkable: Callable) -> Dictionary:
	if not walkable.call(from):
		return {}
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in DIRS:
			var n := c + d
			if not seen.has(n) and walkable.call(n):
				seen[n] = true
				queue.append(n)
	return seen


static func _rng(map_seed: int, layer: int, at: Vector2i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed * 1000003 + layer * 7919 + at.x * 131 + at.y * 17 + VERSION
	return rng
