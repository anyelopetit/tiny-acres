extends SceneTree

const World = preload("res://world.gd")
const Avatar = preload("res://avatar.gd")
const Portrait = preload("res://portrait.gd")
const V = preload("res://catalogs/visual.gd")
const Plants = preload("res://assets/plants.png")

func _initialize():
	run.call_deferred()

func tile(parent, texture, region, point, pivot):
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.centered = false
	sprite.position = point - Vector2(pivot)
	parent.add_child(sprite)

func run():
	var bg := ColorRect.new()
	bg.color = Color("fff2d5")
	bg.size = Vector2(960,540)
	root.add_child(bg)
	var field := Node2D.new()
	field.position = Vector2(480,52)
	root.add_child(field)
	for u in range(12):
		for v in range(12):
			var p := World.iso(World.START + Vector2i(u,v))
			assert(World.cell(p) == World.START + Vector2i(u,v))
			var grass := Polygon2D.new()
			grass.polygon = PackedVector2Array([Vector2(-32,0),Vector2(0,-16),Vector2(32,0),Vector2(0,16)])
			grass.position = p
			var path := u in [5,6] and v >= 5 or v == 7 and u >= 6
			if path:
				grass.color = Color("ffdb99")
			else:
				grass.texture = World.GRASS
				grass.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
				grass.uv = Transform2D(0,p) * grass.polygon
			field.add_child(grass)
	for i in range(12):
		for p in [Vector2i(i,0),Vector2i(0,i)]:
			if i%2 == 0 or i == 1:
				continue
			tile(field,World.WILD,V.region(16+i%4,96,8),World.iso(World.START+p),V.TREE)
	tile(field,World.HOUSES,V.region(0,224,5),Vector2(0,150),V.BASE)
	tile(field,World.HOUSES,V.region(6,224,5),Vector2(160,193),V.BASE)
	tile(field,preload("res://assets/animals/gallina.png"),Rect2(0,0,32,32),Vector2(141,216),Vector2(16,16))
	for i in range(5):
		for j in range(3):
			var p := World.iso(World.START+Vector2i(4-j,6+i))
			tile(field,preload("res://assets/terrain/surcos.png"),Rect2(0,32,64,32),p,Vector2(32,16))
			tile(field,Plants,V.region(i*6+5-j,32,6),p,V.PLANT)
	for i in range(3):
		var farmer := Avatar.new()
		farmer.position = Vector2(0,195) + Vector2(48*i,24*i)
		farmer.look[7] = [1,0,2][i]
		farmer.look[6] = i
		field.add_child(farmer)
		farmer.pose(["idle","wave","walk"][i],[2,1,4][i],0.45)
	for i in range(8):
		var face := Portrait.new()
		face.position = Vector2(68+108*i,448)
		face.mood = Portrait.MOODS[i]
		root.add_child(face)
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	var error := result.save_png("res://docs/arte/granjero/maqueta.png")
	if error == OK:
		print("PASS: maqueta 12 × 12")
	quit(error)

