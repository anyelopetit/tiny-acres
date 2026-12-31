extends Node2D
## Terreno de la campaña dividido en sectores. Godot descarta los que no se ven y solo se
## repinta el que cambia. La hierba y el agua de cada sector van en una única malla.
## Fuera del mapa siguen el bosque, la sierra y el río, solo como decoración.

const Game := preload("res://core/game.gd")
const Map := Game.Map
const V := preload("res://catalogs/visual.gd")
const GRASS := preload("res://assets/terrain/pradera.png")
const WILD := preload("res://assets/wild.png")
const CENTER := Vector2(0, Map.SIZE * 16)
## Media pantalla más ancha y más alta con el mapa alejado al máximo, más medio sector y la copa de un árbol.
const MARGIN := Vector2(1400, 760) + Vector2(256, 224)

var view
var edges := Node2D.new()
var chunks := {}
var seen := {}
var owned := -1


func setup(owner_view) -> void:
	view = owner_view
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	# De atrás hacia delante, para que los árboles se tapen en el orden correcto.
	for depth in range(-20, 37):
		for x in range(-10, 19):
			var sector := Vector2i(x, depth - x)
			if not reachable(sector):
				continue
			var chunk := Node2D.new()
			chunk.draw.connect(paint_sector.bind(chunk, sector))
			add_child(chunk)
			chunks[Game.key(sector)] = chunk
	edges.draw.connect(paint_edges)
	add_child(edges)


## Sectores que la cámara puede enseñar: el rombo comprable, donde se detiene, y una pantalla alrededor.
static func reachable(sector: Vector2i) -> bool:
	var away := ((Map.to_screen(sector * Map.SECTOR + Vector2i.ONE * 4) - CENTER).abs() - MARGIN).max(Vector2.ZERO)
	return away.x / (Map.INNER.size.x * 32) + away.y / (Map.INNER.size.y * 16) <= 1


static func relief(c: Vector2i, map_seed: int) -> String:
	return "forest" if c.x >= Map.SIZE or c.y < -4 else Map.terrain(c, map_seed)


## Repinta solo los sectores donde se retiró algo y los límites si se compró terreno.
func refresh() -> void:
	var s: Dictionary = view.game.s
	for k in s.removed:
		if seen.get(k, 0) != s.removed[k].size():
			seen[k] = s.removed[k].size()
			chunks[k].queue_redraw()
	if owned != s.sectors.size():
		owned = s.sectors.size()
		edges.queue_redraw()


func _draw() -> void:
	# Empieza en un múltiplo de la textura para que el dibujo no se desplace.
	draw_texture_rect(GRASS, Rect2(-3584, -1024, 7168, 4096), true)


func paint_sector(chunk: Node2D, sector: Vector2i) -> void:
	var game = view.game
	var map_seed: int = game.s.seed
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var stamps := []
	var start := sector * Map.SECTOR
	for depth in range(Map.SECTOR * 2 - 1):
		for x in range(maxi(0, depth - Map.SECTOR + 1), mini(Map.SECTOR, depth + 1)):
			var c := start + Vector2i(x, depth - x)
			var p := Map.to_screen(c)
			var r := absi(hash(Vector3i(c.x, c.y, map_seed)))
			var kind: String = game.obstacle_at(c)
			if not Map.INNER.has_point(c):
				kind = {"forest": "tree", "river": "river", "hill": "rock"}[relief(c, map_seed)]
			if kind == "river":
				quad(points, colors, [p + Vector2(-32, 0), p + Vector2(0, -16), p + Vector2(32, 0), p + Vector2(0, 16)], Color("56bdec"))
			elif kind == "weed":
				var tuft := p + Vector2(r % 17 - 8, (r >> 6) % 9 - 4)
				for j in 3:
					var foot := tuft + Vector2(j * 3, absi(j - 1))
					var tip := foot + Vector2(j * 2 - 2, -5 - r % 4)
					var half := (tip - foot).orthogonal().normalized() * 1.5
					quad(points, colors, [foot - half, foot + half, tip + half, tip - half], Color("498736"))
					var q := foot + Vector2(j * 2 - 3, -6 - r % 4)
					quad(points, colors, [q, q + Vector2(2, 0), q + Vector2(2, 2), q + Vector2(0, 2)], Color("d3ec79"))
			elif kind != "" and not Map.INNER.has_point(c):
				# Los de la zona comprable son piezas de props.gd, para que el granjero pase por detrás.
				stamps.append([p, tile(kind, c, map_seed)])
	if not points.is_empty():
		var indices := PackedInt32Array()
		for i in range(0, points.size(), 4):
			indices.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
		RenderingServer.canvas_item_add_triangle_array(chunk.get_canvas_item(), indices, points, colors)
	for s in stamps:
		chunk.draw_texture_rect_region(WILD, Rect2(s[0] - Vector2(V.TREE), Vector2(96, 96)), V.region(s[1], 96, 8))


static func tile(kind: String, c: Vector2i, map_seed: int) -> int:
	var r := absi(hash(Vector3i(c.x, c.y, map_seed)))
	return {"tree": Map.species(c, map_seed), "rock": 4, "log": 5}[kind] + 8 * (r % 3)


static func quad(points: PackedVector2Array, colors: PackedColorArray, corners: Array, color: Color) -> void:
	for p in corners:
		points.append(p)
		colors.append(color)


func paint_edges() -> void:
	var s: Dictionary = view.game.s
	for key in s.sectors:
		var sector := Game.cell_of(key)
		var start := Map.to_screen(sector * Map.SECTOR) - Vector2(0, 16)
		for d in Map.DIRS:
			if not s.sectors.has(Game.key(sector + d)):
				var edge := Map.to_screen(Vector2i(maxi(0, d.x), maxi(0, d.y)) * Map.SECTOR)
				edges.draw_dashed_line(start + edge, start + edge + Map.to_screen(Vector2i(absi(d.y), absi(d.x)) * Map.SECTOR), Color("fff2d5"), 2, 6)
