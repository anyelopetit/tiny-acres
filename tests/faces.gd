extends SceneTree
const Avatar=preload("res://avatar.gd")
const Portrait=preload("res://portrait.gd")

func _initialize():
	run.call_deferred()

func run():
	var hair:=Avatar.HEAD.get_image()
	var face_sheet:=Avatar.FACE.get_image()
	assert(hair.get_size()==Vector2i(96*35,96*8) and face_sheet.get_size()==Vector2i(96*8,96*5))
	for style in range(35):
		for dir in range(5):
			# Pupilas y boca libres de pelo y de ala en las vistas de cara.
			var hidden:=0
			for part in [1,5]:
				for y in range(40,62):
					for x in range(96):
						if face_sheet.get_pixel(part*96+x,dir*96+y).a>0 and hair.get_pixel(style*96+x,dir*96+y).a>0:
							hidden+=1
			assert(hidden<=4,str([style,dir,hidden]))
	for key in Avatar.FRAMES:
		var sheet:Image=load("res://assets/characters/v2/%s.png"%key).get_image()
		assert(Avatar.BOB[key].size()==Avatar.FRAMES[key])
		for dir in range(8):
			var rest:int=sheet.get_region(Rect2i(44,dir*96,8,60)).get_used_rect().position.y-Avatar.BOB[key][0]
			for frame in range(Avatar.FRAMES[key]):
				var crown:=sheet.get_region(Rect2i(frame*96+44,dir*96,8,60)).get_used_rect().position.y
				assert(crown==rest+Avatar.BOB[key][frame],str([key,dir,frame,crown]))
	# Un píxel suelto solo tiene un vecino.
	var idle:=preload("res://assets/characters/v2/idle.png").get_image()
	for dir in range(8):
		for style in range(8):
			for hat in range(4):
				var tile:=idle.get_region(Rect2i(0,dir*96,96,96))
				for layer in ([style] if hat==0 else [3+8*hat+style,7+hat]):
					tile.blend_rect(hair,Rect2i(layer*96,dir*96,96,96),Vector2i.ZERO)
				for y in range(1,86):
					for x in range(1,95):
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
		face.scale=Vector2.ONE*3
		if i>=5:
			face.look=[[0,1,3,4,5][i-5],[3,1,0,5,2][i-5],i%6,i%5,0,0,[1,4,0,6,7][i-5],[0,0,1,3,2][i-5],0,2 if i==6 else 0,i-5 if i<8 else 0,i%3]
		root.add_child(face)
		face.pose("wave" if i in [5,8] else "idle",[2,1,0,3,4,2,2,1,2,2][i],0.5)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://docs/qa-assets/rostros.png")==OK)
	for child in root.get_children():
		if child!=bg:
			child.queue_free()
	assert(Portrait.BUST.get_size()==Vector2(96*36,96) and Portrait.FACES.get_size()==Vector2(96*Portrait.MOODS.size(),288))
	var bust:=Portrait.BUST.get_image()
	var marks:=Portrait.FACES.get_image()
	for layer in range(35):
		for mood in range(Portrait.MOODS.size()):
			for part in range(2):
				var hidden:=0
				for y in range(46,72):
					for x in range(96):
						if bust.get_pixel(layer*96+x,y).a>0 and marks.get_pixel(mood*96+x,part*96+y).a>0:
							hidden+=1
				assert(hidden<=6,str(["busto",layer,mood,part,hidden]))
	for i in range(18):
		var portrait:=Portrait.new()
		portrait.mood=Portrait.MOODS[i%8] if i<8 else "tranquila"
		portrait.look=[0,0,0,0,0,0,0,1,0,0,0,0] if i<8 else [i%6,i%8,i%6,i%5,0,i%4,i%8,0 if i<14 else i%4,i%3,(i+1)%3,0,0]
		portrait.scale=Vector2.ONE*(1 if i<16 else 2)
		portrait.position=Vector2(i%8*(118 if i<16 else 220)+8,[20,160,300][i>>3])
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
		var area := Rect2i(i*118+8+30,160+40,40,30)
		assert(rendered.get_region(area).get_data()!=surprised.get_region(area).get_data(),str(["gesto",i]))
	print("PASS: face preview")
	quit()
