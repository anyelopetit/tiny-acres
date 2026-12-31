extends Node2D
## Todo lo que se levanta del suelo: casa, edificios, cercas, cultivos, árboles y granjeros.
## Cada pieza es un nodo y Godot las ordena por su altura en pantalla, que es el centro de su terreno.

const Game := preload("res://core/game.gd")
const Map := Game.Map
const Cat := Game.Cat
const V := preload("res://catalogs/visual.gd")
const Terrain := preload("res://terrain.gd")
const HOUSES := preload("res://assets/houses.png")
const PLANTS := preload("res://assets/plants.png")
const GARDEN := preload("res://assets/decorations/garden.png")
const ISOMETRIC := preload("res://assets/decorations/isometric.png")
const HEN := preload("res://assets/animals/gallina.png")
const MODELS: Array[String] = ["coop", "mill", "oven", "stand"]
## A igual altura, el granjero va delante de lo que pisa.
const BEHIND := Vector2(0, 0.5)

var view
var pieces := {}
var actor_at := Vector2.INF


func _init() -> void:
	y_sort_enabled = true


## Punto central del terreno, en coordenadas de mundo.
static func middle(r: Rect2i) -> Vector2:
	return (Map.to_screen(r.position) + Map.to_screen(r.end - Vector2i.ONE)) / 2.0


## Vértices del terreno en pantalla: arriba, derecha, abajo, izquierda.
static func outline(r: Rect2i) -> PackedVector2Array:
	return PackedVector2Array([Map.to_screen(r.position) - Vector2(0, 16), Map.to_screen(Vector2i(r.end.x - 1, r.position.y)) + Vector2(32, 0),
		Map.to_screen(r.end - Vector2i.ONE) + Vector2(0, 16), Map.to_screen(Vector2i(r.position.x, r.end.y - 1)) - Vector2(32, 0)])


## Dónde se apoya el dibujo del edificio respecto al centro de su terreno.
static func seat(model: int, size: Vector2i) -> Vector2:
	return Vector2(0, 8 * (size.x + size.y)) + Vector2(V.SEATS[model])


## Punto justo encima del dibujo de un edificio, en coordenadas de mundo.
static func crown(model: int, r: Rect2i) -> Vector2:
	return middle(r) + seat(model, r.size) - Vector2(0, V.HEIGHTS[model] + 4)


## Vecinas de la misma clase que se unen a una cerca. Un bit por dirección de Map.DIRS.
static func links(game, c: Vector2i, ignore_uid := "") -> int:
	var mask := 0
	for i in 4:
		var uid: String = game.placed_at(c + Map.DIRS[i])
		if uid != "" and uid != ignore_uid and game.s.placed[uid].kind == "fence":
			mask |= 1 << i
	return mask


static func frame(kind: String, rot: int, mask := 0) -> int:
	if kind == "bench":
		return 16 + posmod(rot, 2)
	return mask if mask > 0 else (5 if posmod(rot, 2) == 0 else 10)


## Dibuja una construcción con el centro de su terreno en el origen de `on`.
static func stamp(on: CanvasItem, b: Dictionary, mask := 0) -> void:
	var model := MODELS.find(b.kind)
	if model >= 0:
		model += 6
		var base := seat(model, Game.rect_of(b).size)
		_tile(on, HOUSES, V.region(model, 224, 5), base - Vector2(V.BASE))
		if b.kind == "coop" and not b.has("building"):
			_tile(on, HEN, Rect2(0, 0, 32, 32), base - Vector2(30, 14))
	elif b.kind == "fountain":
		for ring in [[24, "625567"], [22, "d9c4ad"], [18, "56bdec"]]:
			var points := PackedVector2Array()
			for i in 32:
				points.append(Vector2.from_angle(i * TAU / 32) * ring[0] * Vector2(1, 0.5))
			on.draw_colored_polygon(points, Color(ring[1]))
		on.draw_rect(Rect2(-4, -17, 8, 19), Color("d9c4ad"))
		on.draw_circle(Vector2(0, -18), 6, Color("84e2ec"))
	elif b.kind in ["fence", "bench"]:
		var f := frame(b.kind, b.rot, mask)
		_tile(on, ISOMETRIC, Rect2(f % 6 * 64, f / 6 * 48, 64, 48), Vector2(-32, -34))
	else:
		_tile(on, GARDEN, Rect2(["", "path", "flowers"].find(b.kind) * 48, 0, 48, 48), Vector2(-24, -34))


static func _tile(on: CanvasItem, tex: Texture2D, region: Rect2, at: Vector2) -> void:
	on.draw_texture_rect_region(tex, Rect2(at, region.size), region)


## Crea, cambia o retira solo las piezas que ya no coinciden con la finca.
func refresh() -> void:
	var game = view.game
	var s: Dictionary = game.s
	var want := {}
	var size: Vector2i = Cat.HOUSE[s.house].size
	want["house"] = [middle(Map.house_rect(size)), "house", s.house, size]
	for k in s.plots:
		if s.plots[k].crop != "":
			want["plot " + k] = [Map.to_screen(Game.cell_of(k)), "crop", Cat.CROPS.keys().find(s.plots[k].crop) * 6 + view.cached_phase.get(k, 0), k]
	for uid in s.placed:
		var b: Dictionary = s.placed[uid]
		if b.kind != "path":
			var mask := links(game, Vector2i(b.x, b.y)) if b.kind == "fence" else 0
			want["placed " + uid] = [middle(Game.rect_of(b)), "placed", {"kind": b.kind, "x": b.x, "y": b.y, "rot": b.rot, "work": b.has("building")}, mask]
	for c in game._obstacles:
		if game._obstacles[c] != "weed" and game.obstacle_at(c) != "":
			want[c] = [Map.to_screen(c), "wild", Terrain.tile(game._obstacles[c], c, s.seed), game._obstacles[c]]
	for id in pieces.keys():
		if not want.has(id):
			pieces[id].queue_free()
			pieces.erase(id)
	for id in want:
		if not pieces.has(id):
			var piece := Node2D.new()
			piece.draw.connect(_paint.bind(piece))
			pieces[id] = piece
			add_child(piece)
		elif pieces[id].get_meta("look") == want[id]:
			continue
		pieces[id].set_meta("look", want[id])
		pieces[id].position = want[id][0] - BEHIND
		pieces[id].queue_redraw()
	actor_at = Vector2.INF


## Una planta que está brotando se repinta en cada cuadro; las demás no.
func sprout(key: String) -> void:
	if pieces.has("plot " + key):
		pieces["plot " + key].queue_redraw()


## El árbol tiembla con cada golpe.
func shake(c: Vector2i) -> void:
	if not pieces.has(c):
		return
	var x: float = pieces[c].get_meta("look")[0].x
	var sway := create_tween()
	for dx in [2, -2, 1, 0]:
		sway.tween_property(pieces[c], "position:x", x + dx, 0.05)
	sway.bind_node(pieces[c])


func _paint(piece: Node2D) -> void:
	var look: Array = piece.get_meta("look")
	piece.draw_set_transform(BEHIND)
	match look[1]:
		"house":
			_tile(piece, HOUSES, V.region(look[2], 224, 5), seat(look[2], look[3]) - Vector2(V.BASE))
		"crop":
			var stretch := Vector2.ONE
			if view.fx.sprouts.has(look[3]):
				var t: float = view.fx.sprouts[look[3]] / 0.42
				var bounce := sin(t * TAU) * (1 - t)
				stretch = Vector2(1 - 0.17 * bounce, 1 + 0.43 * bounce)
			var region := V.region(look[2], 32, 6)
			piece.draw_texture_rect_region(PLANTS, Rect2(-(Vector2(V.PLANT) * stretch).round(), (region.size * stretch).round()), region)
		"placed":
			var b: Dictionary = look[2].duplicate()
			if b.work:
				b.building = true
			stamp(piece, b, look[3])
		"wild":
			_tile(piece, Terrain.WILD, V.region(look[2], 96, 8), -Vector2(V.TREE))


## Tejados y copas se aclaran mientras tapan al granjero.
func _process(_delta: float) -> void:
	var at: Vector2 = view.actor.position
	if at == actor_at:
		return
	actor_at = at
	for id in pieces:
		var tall := cover(pieces[id].get_meta("look"))
		if tall.has_area():
			var hides: bool = pieces[id].position.y > at.y and Rect2(tall.position + pieces[id].position, tall.size).has_point(at - Vector2(0, 20))
			pieces[id].modulate.a = 0.5 if hides else 1.0


## Zona que puede ocultar al granjero, respecto al centro de la pieza. Vacía si es baja.
static func cover(look: Array) -> Rect2:
	if look[1] == "wild" and look[3] == "tree":
		return Rect2(-28, -72, 56, 62)
	var model := -1
	var size := Vector2i.ZERO
	if look[1] == "house":
		model = look[2]
		size = look[3]
	elif look[1] == "placed" and MODELS.has(look[2].kind):
		model = 6 + MODELS.find(look[2].kind)
		size = Game.rect_of(look[2]).size
	if model < 0:
		return Rect2()
	return Rect2(seat(model, size) - Vector2(V.WIDTHS[model] / 2.0, V.HEIGHTS[model]), Vector2(V.WIDTHS[model], V.HEIGHTS[model]))
