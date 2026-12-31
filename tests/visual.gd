extends SceneTree

const V=preload("res://catalogs/visual.gd")
const World=preload("res://world.gd")
const Farm=preload("res://farm.gd")
const Avatar=preload("res://avatar.gd")
var palette:={}
var board:=Node2D.new()

func _initialize():
	run.call_deferred()

func run():
	for ramp in V.MATERIALS.values():
		assert(ramp.size()==6)
		var light:=-1.0
		for hex in ramp:
			var c:=Color(hex)
			assert(c!=Color.BLACK and c.get_luminance()>light,hex)
			palette[c.to_rgba32()]=true
			light=c.get_luminance()
	var lawn := World.GRASS.get_image()
	assert(lawn.get_size()==Vector2i(512,512))
	for y in 512:
		for x in 512:
			assert(palette.has(lawn.get_pixel(x,y).to_rgba32()))
	var soil := Farm.Ground.get_image()
	assert(soil.get_size()==Vector2i(64,64))
	var contrast := 0.0
	for y in 32:
		for x in 64:
			var dry := soil.get_pixel(x,y)
			var wet := soil.get_pixel(x,y+32)
			var inside := absf(x-31.5)+2*absf(y-15.5)<=31
			assert(dry.a==wet.a and (wet.a>0)==inside)
			if inside:
				assert(palette.has(dry.to_rgba32()) and palette.has(wet.to_rgba32()))
				contrast += dry.get_luminance()-wet.get_luminance()
	assert(contrast>60.0,"La tierra regada debe distinguirse de la seca")
	for sample in [[Farm.Art.SHEETS.hen[0],32,6,24],[World.HOUSES,224,5,10],[World.WILD,96,8,24],[Farm.PLANTS,32,6,30]]:
		var img:Image=sample[0].get_image()
		assert(img.get_size()==Vector2i(sample[1]*sample[2],sample[1]*sample[3]/sample[2]))
		for id in range(sample[3]):
			var tile:=img.get_region(Rect2i(V.region(id,sample[1],sample[2])))
			var bounds:=tile.get_used_rect()
			assert(bounds.has_area() and bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<tile.get_width() and bounds.end.y<tile.get_height(),str([id,bounds]))
			if sample[1]==224:
				assert(bounds.size.x==V.WIDTHS[id]+2 and bounds.end.y==V.BASE.y+1)
			if sample[1]==96:
				assert(bounds.end.y==V.TREE.y+1)
			for y in range(bounds.position.y,bounds.end.y):
				for x in range(bounds.position.x,bounds.end.x):
					var pixel:=tile.get_pixel(x,y)
					assert(pixel.a==0 or palette.has(pixel.to_rgba32()),str([id,x,y,pixel]))
					if pixel.a>0:
						for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
							if tile.get_pixelv(Vector2i(x,y)+delta).a==0:
								assert(pixel==Color("204539") or pixel==Color("542d1b"))
	assert(V.stage(0,60,0)==0)
	for i in range(5):
		assert(V.stage(160,60,100+15*i)==i+1)
	for key in Avatar.FRAMES:
		var image:Image=load("res://assets/characters/v2/"+key+".png").get_image()
		for dir in range(8):
			for frame in range(Avatar.FRAMES[key]):
				var body:=image.get_region(Rect2i(Vector2i(frame,dir)*96,V.FRAME))
				var feet:=body.get_region(Rect2i(34,76,28,20)).get_used_rect()
				assert(feet.end.y==V.FEET.y-76,str([key,frame,dir,feet]))
	if DisplayServer.get_name()!="headless":
		root.add_child(board)
		board.draw.connect(paint)
		for i in range(8):
			var actor:=Avatar.new()
			board.add_child(actor)
			actor.position=Vector2(65+i*63,376)
			actor.pose("walk",i,0.25)
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://docs/qa-assets/escala.png")==OK)
	print("PASS: 88 atlas regions, six-tone ramps, stages and 432 planted-foot checks")
	quit()

func title(x:int,y:int,txt:String):
	board.draw_string(preload("res://assets/fonts/title.ttf"),Vector2(x,y),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("542d1b"))

func paint():
	board.draw_rect(Rect2(0,0,960,540),Color("fff2d5"))
	title(28,32,"TINY ACRES    /    ESCALA 1×")
	board.draw_rect(Rect2(24,46,912,218),Color("b3d659"))
	var x:=38
	for i in range(6):
		x+=V.WIDTHS[i]/2
		board.draw_texture_rect_region(World.HOUSES,Rect2(Vector2(x,232)-Vector2(V.BASE),Vector2(224,224)),V.region(i,224,5))
		title(x-12,255,"C%d"%i)
		x+=V.WIDTHS[i]/2+9
	title(28,297,"8 DIRECCIONES   /   PIES EN (48,86)")
	title(560,297,"ENTORNO   /   64 × 32")
	board.draw_rect(Rect2(24,308,912,81),Color("b3d659"))
	for i in range(6):
		board.draw_texture_rect_region(World.WILD,Rect2(Vector2(571+i*64,379)-Vector2(V.TREE),Vector2(96,96)),V.region(i+8,96,8))
	title(28,425,"PALETA   /   6 TONOS")
	var k:=0
	for ramp in V.MATERIALS.values():
		for j in range(6):
			board.draw_rect(Rect2(28+(k%3)*137+20*j,442+(k/3)*25,20,22),Color(ramp[j]))
		k+=1
	title(480,425,"COSECHA   /   32 × 32")
	for i in range(5):
		board.draw_texture_rect_region(Farm.PLANTS,Rect2(492+i*85,457,32,32),V.region(i*6+5,32,6))

