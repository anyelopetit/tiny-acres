extends SceneTree
const Avatar=preload("res://avatar.gd")
const Portrait=preload("res://portrait.gd")

func _initialize():
	run.call_deferred()

func run():
	var hair:=Avatar.HEAD.get_image()
	for style in range(21):
		for dir in [1,2,3]:
			# Ojos, mejillas y boca: libres de pelo y de ala en las tres vistas de cara.
			var left:int=style*64+32+[2,-5,-8][dir-1]-(4 if dir==1 else 0)
			var zone:=Rect2i(left,dir*64+26,10,7)
			assert(not hair.get_region(zone).get_used_rect().has_area(),str([style,dir]))
	for key in Avatar.FRAMES:
		var sheet:Image=load("res://assets/characters/%s.png"%key).get_image()
		assert(Avatar.BOB[key].size()==Avatar.FRAMES[key])
		for dir in range(8):
			for frame in range(Avatar.FRAMES[key]):
				var crown:=sheet.get_region(Rect2i(frame*64+30,dir*64,4,30)).get_used_rect().position.y
				assert(crown==11+Avatar.BOB[key][frame],str([key,dir,frame,crown]))
	# A single projecting pixel has only one filled axial neighbour.
	var idle:=preload("res://assets/characters/idle.png").get_image()
	for dir in range(8):
		for style in range(6):
			for hat in range(6,9):
				var tile:=idle.get_region(Rect2i(0,dir*64,64,64))
				for layer in [style if hat==6 else 9+6*(hat-7)+style,hat]:
					tile.blend_rect(hair,Rect2i(layer*64,dir*64,64,64),Vector2i.ZERO)
				for y in range(1,54):
					for x in range(1,63):
						if tile.get_pixel(x,y).a==0:
							continue
						var neighbours:=0
						for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
							if tile.get_pixelv(Vector2i(x,y)+d).a>0:
								neighbours+=1
						assert(neighbours>=2,str([dir,style,hat,x,y]))
	var bg:=ColorRect.new()
	bg.color=Color("fff2d5")
	bg.size=Vector2(960,540)
	root.add_child(bg)
	for i in range(10):
		var face:=Avatar.new()
		face.position=Vector2(96+192*(i%5),232 if i<5 else 491)
		face.scale=Vector2.ONE*4
		if i>=5:
			face.look=[[0,1,3,4,5][i-5],[3,1,0,5,2][i-5],i%6,i%5,0,0,[1,4,0,2,3][i-5],[0,0,1,1,2][i-5],0,0,0,0]
		root.add_child(face)
		face.pose("wave" if i in [5,8] else "idle",[2,1,0,3,4,2,2,1,2,2][i],0.5)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://docs/qa-assets/rostros.png")==OK)
	for child in root.get_children():
		if child!=bg:
			child.queue_free()
	assert(Portrait.BUST.get_size()==Vector2(64*21,64) and Portrait.FACES.get_size()==Vector2(64*Portrait.MOODS.size(),128))
	var bust:=Portrait.BUST.get_image()
	var marks:=Portrait.FACES.get_image()
	for layer in range(21):
		if layer!=6:
			for mood in range(Portrait.MOODS.size()):
				for part in range(2):
					for y in range(35,47):
						for x in range(64):
							var covered:=bust.get_pixel(layer*64+x,y).a>0 and marks.get_pixel(mood*64+x,part*64+y).a>0
							assert(not covered,str(["busto",layer,mood,x,y]))
	for i in range(18):
		var portrait:=Portrait.new()
		portrait.mood=Portrait.MOODS[i%8] if i<8 else "tranquila"
		portrait.look=[0,0,0,0,0,0,0,1,0,0,0,0] if i<8 else [i%6,i%8,i%6,i%5,0,i%4,(i-8)%6,0 if i<14 else 1+i%2,i%3,(i+1)%3,0,0]
		portrait.scale=Vector2.ONE*(2 if i<16 else 1)
		portrait.position=Vector2(i%8*118-8,[20,160,300][i>>3])
		root.add_child(portrait)
	await process_frame
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	assert(rendered.save_png("res://docs/qa-assets/retratos.png")==OK)
	# El busto sin sombrero debe conservar el gesto al cambiar de expresión.
	for i in range(6):
		var face = root.get_child(9+i)
		face.feel("sorpresa")
	await process_frame
	await RenderingServer.frame_post_draw
	var surprised := root.get_texture().get_image()
	for i in range(6):
		var area := Rect2i(i*118-8+40,160+72,48,22)
		assert(rendered.get_region(area).get_data()!=surprised.get_region(area).get_data(),str(["gesto",i]))
	print("PASS: face preview")
	quit()
