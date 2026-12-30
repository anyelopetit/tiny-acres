extends SceneTree
# Bake modules offline. All ten tiles share a 160px canvas and baseline.
var atlas:=Image.create(800,320,false,Image.FORMAT_RGBA8)
var valley:=Image.load_from_file("res://assets/terrain/valley.png")
var origin:=Vector2i.ZERO

func module(id:int,x:int,y:int,width:int):
	var xs:=[0,316,628,939,1254]
	var ys:=[0,310,631,940,1254]
	var col:=id%4
	var row:=id>>2
	var tile:=valley.get_region(Rect2i(xs[col],ys[row],xs[col+1]-xs[col],ys[row+1]-ys[row]))
	for j in range(tile.get_height()):
		for i in range(tile.get_width()):
			if tile.get_pixel(i,j).a<0.45:
				tile.set_pixel(i,j,Color.TRANSPARENT)
	tile=tile.get_region(tile.get_used_rect())
	var height:=roundi(float(width)*tile.get_height()/tile.get_width())
	tile.resize(width,height,Image.INTERPOLATE_NEAREST)
	atlas.blend_rect(tile,Rect2i(0,0,width,height),origin+Vector2i(x-width/2,y-height))

func box(x:int,y:int,w:int,h:int,c:String):
	atlas.fill_rect(Rect2i(origin+Vector2i(x,y),Vector2i(w,h)),Color(c))

func balcony(x:int,y:int,length:int):
	for i in range(length):
		var top:=y+i/3
		box(x+i,top+10,1,5,"55252a")
		box(x+i,top+10,1,2,"efa357")
		if i%5<2:
			box(x+i,top,1,11,"763623" if i%5 else "fff1bd")
		box(x+i,top-2,1,4,"57242b")
		box(x+i,top-1,1,1,"ffcf7a")

func bakery():
	module(5,88,133,111)
	# Mampostería en profundidad y boca orientada hacia el camino.
	for i in range(17):
		var x:=47+i
		var y:=42+mini(i,16-i)/2
		box(x,y,1,39,"542d1b")
		for row in range(6):
			box(x,y+row*6+1,1,5,"bf7338" if i<9 else "94372b")
			if (i+row*4)%8!=0:
				box(x,y+row*6+1,1,3,"f4784d" if i<9 else "d84932")
	for i in range(-12,13):
		var y:=32+absi(i)/2
		box(55+i,y,1,19-absi(i),"542d1b")
		box(55+i,y+1,1,15-absi(i),"ffdb99" if i<0 else "bf7338")
		if absi(i)<8:
			box(55+i,y+3,1,8-absi(i),"542d1b")
	for depth in range(18,-1,-1):
		for u in range(-21,22):
			var x:=47+u+depth
			var base:=123+floori((u-depth)*0.5)
			var rise:=roundi(sqrt(441-u*u))
			var y:=base-21-rise
			box(x,y,1,base-y+2,"542d1b")
			if depth>0:
				box(x,y+2,1,base-y-2,"99552d" if depth%7 else "743d22")
				continue
			if absi(u)<21:
				box(x,y+2,1,base-y-2,"e8a861" if u<7 else "bf7338")
				box(x,y+2,1,2,"ffdb99")
				if u%6==0:
					box(x,y+3,1,6,"99552d")
				for row in range(3):
					box(x,base-6-row*6,1,1,"99552d")
			if absi(u)<15:
				var inner:=roundi(sqrt(225-u*u))
				box(x,base-19-inner,1,20+inner,"542d1b")
				var flame:=roundi(8+5*cos(u*0.63)+4*cos(u*0.32))
				box(x,base-flame,1,flame+1,"d84932")
				box(x,base-flame/2,1,flame/2+1,"ffc445")
				box(x,base-2,1,3,"ffed93")
	for u in range(-24,25):
		var y:=123+floori(u*0.5)
		box(47+u,y,1,7,"542d1b")
		box(47+u,y+1,1,3,"ffdb99" if u%9 else "bf7338")
	# Letrero lateral con pan de corteza dorada.
	for i in range(-19,20):
		var y:=84-floori(i*0.5)
		box(105+i,y,1,21,"542d1b")
		if absi(i)<18:
			box(105+i,y+2,1,17,"99552d")
		if absi(i)<14:
			var h:=roundi(sqrt(196-i*i)*0.45)
			box(105+i,y+11-h,1,h+4,"ffc445")
			box(105+i,y+11-h,1,2 if i%7>2 else 4,"ffed93")
	module(11,120,137,33)

func _initialize():
	valley.convert(Image.FORMAT_RGBA8)
	for id in range(10):
		origin=Vector2i(id%5,id/5)*160
		match id:
			0: module(4,80,135,91)
			1: module(5,80,135,106)
			2:
				module(4,106,114,85)
				module(5,64,135,110)
				balcony(23,98,26)
			3: module(6,80,135,130)
			4:
				module(7,80,135,133)
				balcony(29,73,49)
			5:
				module(6,108,110,102)
				module(7,61,135,119)
				balcony(15,78,45)
				balcony(12,103,42)
				module(11,117,124,32)
			6: module(12,80,135,119)
			7: module(13,80,135,109)
			8: bakery()
			9: module(15,80,135,128)
	assert(atlas.save_png("res://assets/buildings/farm.png")==OK)
	quit()
