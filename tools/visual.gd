extends SceneTree
const V=preload("res://catalogs/visual.gd")
var colors:Array[Color]=[]
var cache:={}
var plants:=Image.create(192,160,false,Image.FORMAT_RGBA8)
var origin:=Vector2i.ZERO

func nearest(c:Color)->Color:
	var key:=c.to_rgba32()
	if cache.has(key):
		return cache[key]
	var best:=Color.TRANSPARENT
	var distance:=INF
	for option in colors:
		var delta:=Vector3(c.r-option.r,c.g-option.g,c.b-option.b)
		var error:=delta.length_squared()
		if error<distance:
			best=option
			distance=error
	cache[key]=best
	return best

func outline(image:Image,ink:Color):
	var mask:=image.duplicate() as Image
	var size:=image.get_size()
	for y in range(size.y):
		for x in range(size.x):
			var p:=Vector2i(x,y)
			if mask.get_pixelv(p).a>0:
				continue
			for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var q:Vector2i=p+step
				if Rect2i(Vector2i.ZERO,size).has_point(q) and mask.get_pixelv(q).a>0:
					image.set_pixelv(p,ink)
					break

func bake(source:Image,dest:Image,offset:Vector2i,size:int,anchor:Vector2i,width:int,ink:Color):
	for y in range(source.get_height()):
		for x in range(source.get_width()):
			if source.get_pixel(x,y).a<0.55:
				source.set_pixel(x,y,Color.TRANSPARENT)
	var sprite:=source.get_region(source.get_used_rect())
	var height:=roundi(width*float(sprite.get_height())/sprite.get_width())
	sprite.resize(width,height,Image.INTERPOLATE_NEAREST)
	var tile:=Image.create(size,size,false,Image.FORMAT_RGBA8)
	var top:=anchor-Vector2i(width/2,height)
	assert(top.y>0)
	for y in range(height):
		for x in range(width):
			var c:=sprite.get_pixel(x,y)
			if c.a>0:
				tile.set_pixelv(top+Vector2i(x,y),nearest(c))
	outline(tile,ink)
	dest.blit_rect(tile,Rect2i(0,0,size,size),offset)

func dot(x:int,y:int,w:int,h:int,mat:String,tone:int):
	var pos:=Vector2i(x,y)
	assert(Rect2i(1,1,30,30).encloses(Rect2i(pos,Vector2i(w,h))))
	plants.fill_rect(Rect2i(origin+pos,Vector2i(w,h)),Color(V.MATERIALS[mat][tone]))

func fruit(x:int,y:int,r:int,mat:String):
	for j in range(-r,r+1):
		var d:=roundi(sqrt((r+0.25)*(r+0.25)-j*j))
		dot(x-d,y+j,d*2+1,1,mat,1 if j>=r-1 else 2)
		if j<r-1:
			dot(x-d,y+j,maxi(1,2*d-1),1,mat,3 if j>=0 else 4)
	dot(x-2,y-1,2,1,"stone",5)
	dot(x-2,y-r,5,1,"leaf",1)
	dot(x-1,y-r-1,2,2,"leaf",3)

func leaves(x:int,y:int,n:int):
	for s in [-1,1]:
		var length:int=n if s<0 else n-1
		for j in range(length):
			var t:=float(j)/length
			var h:=roundi(2.6*sin(t*PI))
			var top:=maxi(2,y-roundi(0.52*j)-h)
			var u:int=x+s*j
			dot(u,top,1,2*h+2,"leaf",1)
			dot(u,top,1,h+2,"leaf",3 if s<0 else 2)
			if h>0:
				dot(u,top,1,1,"leaf",5 if s<0 else 4)
				dot(u,top+h,1,1,"leaf",4 if s<0 else 3)

func grow(kind:int,stage:int):
	origin=Vector2i(stage,kind)*32
	var y:=22 if stage==0 else 23-stage*3
	dot(15,y,3,28-y,"leaf",1)
	if kind==2 and stage>=2:
		leaves(16,25,11)
		for i:int in [-1,1,0]:
			var x:=16+i*8
			var tip:=y+absi(i)*4
			var mat:="gold" if stage==5 else "leaf"
			for row in range(tip+3,28):
				var stem:=x-roundi(i*4.0*(row-tip-3)/(25-tip))
				dot(stem-1,row,2,1,mat,2)
				dot(stem-1,row,1,1,mat,4)
			dot(x-1,tip-4,3,5,mat,3)
			dot(x-1,tip-4,1,3,mat,5)
			for j in range(3):
				var h:=tip+j*3-1
				dot(x-3,h,3,2,mat,4)
				dot(x-2,h+2,3,1,mat,2)
				dot(x-3,h,2,1,mat,5)
				dot(x+1,h-1,3,2,mat,3)
				dot(x+2,h-1,2,1,mat,4)
				dot(x,h+1,3,1,mat,1)
	elif kind==3 and stage>=2:
		if stage>=4:
			dot(15,y-4,2,6,"gold",4)
			dot(12,y-3,3,2,"gold",3)
			dot(17,y-2,3,2,"gold",3)
		leaves(16,23,10)
		leaves(16,y+4,7)
		if stage>=4:
			for x in [9,18]:
				dot(x,13,6,10,"leaf",1)
				for j in range(4):
					dot(x,10+j*2,5,2,"gold" if stage==5 else "leaf",3)
					dot(x+3,10+j*2,1,1,"gold" if stage==5 else "leaf",4)
					dot(x,10+j*2,2,1,"gold" if stage==5 else "leaf",5)
	else:
		leaves(16,y,9 if stage==0 else 9+stage)
		if stage>=2 and kind in [0,1]:
			dot(15,y-5,3,7,"leaf",3)
			dot(15,y-5,1,4,"leaf",5)
			if kind==1:
				leaves(16,y-3,4)
			else:
				dot(11,y-4,4,4,"leaf",4)
				dot(18,y-3,4,4,"leaf",2)
		if stage>=2:
			leaves(16,y+5,6+stage)
		if stage>=3 and kind==0:
			fruit(16,22,stage,"blossom")
		elif stage>=3 and kind==1:
			for j in range(5):
				dot(16-stage+j,18+j*2,maxi(1,2*(stage-j)+1),2,"gold",2)
				dot(16-stage+j,18+j*2,1,1,"gold",4)
		elif stage>=3 and kind==4:
			leaves(16,22,11)
			for p in [Vector2i(9,19),Vector2i(22,16),Vector2i(17,24)]:
				fruit(p.x,p.y,stage-1,"tile" if stage==5 else "leaf")
	var tile:=plants.get_region(Rect2i(origin,Vector2i(32,32)))
	outline(tile,Color("204539"))
	plants.blit_rect(tile,Rect2i(0,0,32,32),origin)

func _initialize():
	hens()
	for ramp in V.MATERIALS.values():
		for code in ramp:
			colors.append(Color(code))
	var houses:=preload("res://assets/buildings/farm.png").get_image()
	var built:=Image.create(1120,448,false,Image.FORMAT_RGBA8)
	for i in range(10):
		bake(houses.get_region(Rect2i(V.region(i,160,5))),built,Vector2i(i%5,i/5)*224,224,V.BASE,V.WIDTHS[i],Color("542d1b"))
	var wild:=Image.create(768,288,false,Image.FORMAT_RGBA8)
	var sheet:=preload("res://assets/terrain/valley.png").get_image()
	var xs:=[0,316,628,939,1254]
	var ys:=[0,310,631,940,1254]
	for i in range(8):
		var row:=0 if i<4 else 2
		var x:=i%4
		for j in range(3):
			var src:=sheet.get_region(Rect2i(xs[x],ys[row],xs[x+1]-xs[x],ys[row+1]-ys[row]))
			var width:int=[[50,60,70],[38,46,51],[41,47,54],[51,60,68],[18,29,42],[30,40,62],[20,28,34],[17,25,36]][i][j]
			bake(src,wild,Vector2i(i,j)*96,96,V.TREE,width,Color("204539" if i<4 or i==7 else "542d1b"))
	for i in range(5):
		for j in range(6):
			grow(i,j)
	var palette:=FileAccess.open("res://docs/Tiny-Acres.gpl",FileAccess.WRITE)
	palette.store_string("GIMP Palette\nName: Tiny Acres\nColumns: 6\n#\n")
	for mat in V.MATERIALS:
		for j in range(6):
			var c:=Color(V.MATERIALS[mat][j])
			palette.store_line("%3d %3d %3d  %s %d"%[c.r8,c.g8,c.b8,mat,j])
	palette.close()
	for name in ["houses","wild","plants"]:
		var image:Image={"houses":built,"wild":wild,"plants":plants}[name]
		assert(image.save_png("res://assets/"+name+".png")==OK)
	quit()


func oval(img:Image,x:int,y:int,w:int,h:int,code:String):
	for j in range(-h,h+1):
		var dx:=roundi(w*sqrt(1.0-pow(j/(h+0.3),2)))
		img.fill_rect(Rect2i(x-dx,y+j,2*dx+1,1),Color(code))

func hens():
	var sheet:=Image.create(192,128,false,Image.FORMAT_RGBA8)
	for row in 4:
		for frame in 6:
			var img:=Image.create(32,32,false,Image.FORMAT_RGBA8)
			var sign_x:=1 if row<2 else -1
			var front:=row==1 or row==3
			var dip:int=[0,1,3,7,9,4][frame]
			var x:=(15 if sign_x>0 else 16)+sign_x*(3 if front else 6)
			var y:=11+dip
			for leg in [11,18]:
				img.fill_rect(Rect2i(leg,23,2,5),Color("bf7338"))
				img.fill_rect(Rect2i(leg-1,26,4,2),Color("ffc445"))
			oval(img,15-sign_x*9,15,3,4,"ffd199")
			oval(img,15-sign_x*9,14,3,2,"fff2d5")
			oval(img,15,18,10,7,"e39e67")
			oval(img,15,17,10,7,"ffd199")
			oval(img,14,16,9,6,"fff2d5")
			var wing:=15-sign_x*4
			oval(img,wing,19,5,3,"e39e67")
			oval(img,wing,18,5,3,"ffd199")
			oval(img,wing-1,17,4,2,"fff2d5")
			oval(img,x,y+5,2,3,"d84932")
			oval(img,x,y,7,6,"ffd199")
			oval(img,x-1,y-1,6,5,"fff2d5")
			for i in range(-1,2):
				oval(img,x+i*2,y-6-absi(i-1)%2,2,2,"d84932")
			oval(img,x-1,y-8,1,1,"ffae76")
			var beak:=x+sign_x*(2 if front else 6)
			oval(img,beak,y+3,2,1,"bf7338")
			oval(img,beak,y+2,2,1,"ffc445")
			for eye in ([x-2*sign_x,x+4*sign_x] if front else [x+sign_x]):
				oval(img,eye-sign_x,y+2,1,1,"f48693")
				img.fill_rect(Rect2i(eye-1,y-2,2,3 if frame!=4 else 1),Color("542d1b"))
				if frame!=4:
					img.set_pixel(eye-1,y-2,Color("fff2d5"))
			outline(img,Color("542d1b"))
			sheet.blit_rect(img,Rect2i(0,0,32,32),Vector2i(frame,row)*32)
	assert(sheet.save_png("res://assets/animals/gallina.png")==OK)
