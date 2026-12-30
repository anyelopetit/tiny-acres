extends Node2D

const Rules = preload("res://farming.gd")
const Art = preload("res://catalogs/art.gd")
const START := Vector2i(31,33)
const COOP := Rect2i(26,34,4,4)
const STARTERS := [Vector2i(27,32),Vector2i(26,33),Vector2i(30,36),Vector2i(31,35)]
var grid := AStarGrid2D.new()
var river_line:=PackedVector2Array()
var tiles := PackedInt32Array()
var trees := {}
const V=preload("res://catalogs/visual.gd")
const GRASS=preload("res://assets/terrain/pradera.png")
const WILD=preload("res://assets/wild.png")
const HOUSES=preload("res://assets/houses.png")
var farm
var path: Array[Vector2i] = []
var player := START
var goal := START
var focus := Vector2(0,-44)
var zoom := 0.66
var touches := {}
var origin := Vector2.ZERO
var dragged := false
var follow := false

static func iso(c:Vector2i) -> Vector2:
	var d := c-START
	return Vector2(d.x-d.y,d.x+d.y)*Vector2(V.TILE)*0.5

static func cell(p:Vector2) -> Vector2i:
	var unit:=p/Vector2(V.TILE)
	return START+Vector2i(Vector2(unit.y+unit.x,unit.y-unit.x).round())

static func point(id:int) -> Vector2i:
	return Vector2i(id%64,id>>6)

static func index(c:Vector2i) -> int:
	return c.y*64+c.x

static func beds() -> Array:
	var result:=[]
	for y in [33,34,35,36,37,32,31,30]:
		for x in range(33 if y>=33 else 35,38):
			result.append(iso(Vector2i(x,y)))
	for x in [32,31,30]:
		for y in range(34,38):
			var c:=Vector2i(x,y)
			if c not in STARTERS:
				result.append(iso(c))
	for y in [26,25]:
		for x in range(29,35):
			result.append(iso(Vector2i(x,y)))
	for x in range(30,38):
		result.append(iso(Vector2i(x,38)))
	for y in range(30,38):
		for x in [38,39]:
			result.append(iso(Vector2i(x,y)))
	return result

func setup(view):
	farm=view
	grid.region=Rect2i(0,0,64,64)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var key:=int(farm.host.state.seed)
	for i in range(253):
		var y:=i*0.25
		var x:=58.5+2*sin(y*0.29+key%11)
		river_line.append(Vector2((x-y+2)*32,(x+y-64)*16))
	for id in range(4096):
		var c:=point(id)
		var r:=hash(Vector3i(c.x,c.y,key))&65535
		tiles.append(r)
		if Rules.sector(id) in Rules.START:
			continue
		var river:=58+roundi(2*sin(c.y*0.29+key%11))
		if c.x in [river,river+1]:
			trees[id]=-1
		elif c.y<5+roundi(sin(c.x*0.38)):
			trees[id]=-2
		elif r%10<8:
			trees[id]=[0,1,2,3,0,1,8,9,10,11][(r>>5)%10]
	refresh()

func refresh():
	var f:Dictionary=farm.host.state.farm
	grid.fill_solid_region(grid.region,false)
	for id in range(4096):
		var c:=point(id)
		if Rules.sector(id) not in f.lots or Rules.feature(f,id) or f.placed.get(str(id),1)!=1:
			grid.set_point_solid(c)
	var houses:=[Rect2i(30,30,3,3),Rect2i(30,30,3,3),Rect2i(29,29,5,4),Rect2i(29,28,5,5),Rect2i(28,28,7,5),Rect2i(28,27,7,6)]
	grid.fill_solid_region(houses[f.house],true)
	if f.stall or f.stall_ready:
		grid.fill_solid_region(Rules.STALL,true)
	if f.oven or f.oven_ready:
		grid.fill_solid_region(Rules.OVEN,true)
		# The oven doorstep connects the northern beds to the west path.
		grid.fill_solid_region(Rect2i(27,26,1,2),false)
	if f.mill or f.mill_ready:
		grid.fill_solid_region(Rules.MILL,true)
	if f.get("coop",0) or f.get("coop_ready",0):
		grid.fill_solid_region(COOP,true)
	for i in range(4):
		if not f.cleared[i]:
			grid.set_point_solid(STARTERS[i])
	if grid.is_point_solid(player):
		player=START
		farm.actor.position=Vector2.ZERO
	if not path.is_empty():
		path.clear()
		route(goal)
	queue_redraw()

func route(target:Vector2i, approach:=false) -> bool:
	if not grid.is_in_boundsv(target):
		return false
	var options: Array[Vector2i]=[target]
	if approach or grid.is_point_solid(target):
		options.clear()
		for d in [Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP]:
			options.append(target+d)
	var best:Array[Vector2i]=[]
	for c in options:
		if not grid.is_in_boundsv(c) or grid.is_point_solid(c):
			continue
		var candidate:=grid.get_id_path(player,c)
		if not candidate.is_empty() and (best.is_empty() or candidate.size()<best.size()):
			best=candidate
	if best.is_empty():
		return false
	goal=best.back()
	path=best
	follow=true
	return true

func walk(delta:float) -> bool:
	while not path.is_empty():
		var diff:Vector2=iso(path[0])-farm.actor.position
		if diff.length()<0.01:
			player=path.pop_front()
			continue
		var motion:=diff.limit_length(delta*205)
		farm.actor.position+=motion
		farm.walk_cycle+=motion.length()/48
		farm.actor.pose("walk",roundi(diff.angle()/(PI/4)),farm.walk_cycle)
		if follow:
			var margin:Vector2=farm.size*Vector2(0.25,0.19)/zoom
			var offset:Vector2=farm.actor.position-focus
			focus+=offset-offset.clamp(-margin,margin)
			align()
		return true
	return false

func align():
	var a:=Vector2(focus.y/32+focus.x/64,focus.y/32-focus.x/64)+Vector2(START)
	a=a.clamp(Vector2.ZERO,Vector2(63,63))-Vector2(START)
	focus=Vector2((a.x-a.y)*32,(a.x+a.y)*16)
	scale=Vector2.ONE*zoom
	position=farm.center-focus*zoom

func zoom_at(anchor:Vector2, factor:float):
	var fixed:Vector2=(anchor-position)/zoom
	zoom=clampf(zoom*factor,0.5,2.4)
	focus=fixed-(anchor-farm.center)/zoom
	align()

func gesture(event:InputEvent):
	var slot:=0
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		slot=event.index
	elif event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMagnifyGesture:
		zoom_at(event.position,event.factor)
		return
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(event.position,1.15 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.15)
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed:
			touches[slot]=event.position
			origin=event.position
			dragged=touches.size()>1
		elif touches.has(slot):
			touches.erase(slot)
			if not dragged and origin.distance_to(event.position)<7:
				farm.tap_world((event.position-position)/zoom)
		return
	if not (event is InputEventScreenDrag or event is InputEventMouseMotion) or not touches.has(slot):
		return
	if not dragged and origin.distance_to(event.position)<7:
		return
	dragged=true
	follow=false
	var prev:Vector2=touches[slot]
	touches[slot]=event.position
	if touches.size()==2:
		var other:Vector2=touches.values()[0] if touches.keys()[0]!=slot else touches.values()[1]
		zoom_at((prev+other)/2,other.distance_to(event.position)/maxf(1,prev.distance_to(other)))
		focus-=(event.position-prev)/(2*zoom)
	else:
		focus-=(event.position-prev)/zoom
	align()

func stamp(id:int,base:Vector2,variant:int):
	var col:=id if id<4 else id-4
	var p:=base.round()
	var radius:float=[13,17,21][variant] if col<4 else [7,10,14][variant]
	draw_set_transform(p+Vector2(4,1),0,Vector2(1,0.36))
	draw_circle(Vector2.ZERO,radius,Color("20453955"))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(WILD,Rect2(p-Vector2(V.TREE),Vector2(96,96)),V.region(col+8*variant,96,8))

func building(id:int,base:Vector2):
	draw_set_transform(base+Vector2(4,-11),0,Vector2(1,0.27))
	draw_circle(Vector2.ZERO,V.WIDTHS[id]*0.40,Color("20453942"))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(HOUSES,Rect2(base-Vector2(V.BASE),Vector2(224,224)),V.region(id,224,5))

func _draw():
	var f:Dictionary=farm.host.state.farm
	# Un solo plano continuo para las 4096 casillas, con la misma proyección que iso().
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var boundary:=PackedVector2Array([Vector2(64,-1040),Vector2(2112,-16),Vector2(64,1008),Vector2(-1984,-16)])
	var uv:=PackedVector2Array()
	for corner in boundary:
		uv.append(corner/GRASS.get_size())
	draw_polygon(boundary,PackedColorArray([Color.WHITE]),uv,GRASS)
	for id in range(4096):
		var p:=iso(point(id))
		var r:=tiles[id]
		if r%2==0 and not (Rules.sector(id) in Rules.START and absf(p.x)<185 and absf(p.y)<140):
			wildflowers(p,r)
	for j in range(4):
		draw_polyline(river_line,[Color("77a141"),Color("baebad"),Color("69e3fc"),Color("35b4eb")][j],[54,47,42,34][j])
	for j in range(2,251,3):
		var p:=river_line[j]+Vector2(tiles[j]%15-7,tiles[j+1]%17-8)
		draw_rect(Rect2(p,Vector2(8,2)),Color("c6fbff"))
		if j%4==0:
			stamp(8,p+Vector2(0,20),0)
	draw_brook(f)
	for lot in f.lots:
		var c:=Vector2i(lot%8*8,(int(lot)>>3)*8)
		var a:=iso(c)-Vector2(0,16)
		for side in [Vector2(256,128),Vector2(-256,128)]:
			var neighbor:int=lot+(-8 if side.x>0 else -1)
			if neighbor not in f.lots:
				draw_dashed_line(a,a+side,Color("fff3bc"),2,6)
			if lot+(1 if side.x>0 else 8) not in f.lots:
				draw_dashed_line(a+side,a+Vector2(0,256),Color("fff3bc"),2,6)
	for depth in range(127):
		for x in range(maxi(0,depth-63),mini(64,depth+1)):
			var c:=Vector2i(x,depth-x)
			var id:=index(c)
			var p:=iso(c)
			var r:=tiles[id]
			var own:bool=Rules.sector(id) in f.lots
			var kind:int=trees.get(id,-1)
			if own:
				var feature:=Rules.feature(f,id)
				kind=[-1,r%4,8,9][feature]
				if f.placed.has(str(id)):
					draw_texture_rect(farm.decor(f.placed[str(id)]),Rect2(p-Vector2(24,34),Vector2(48,48)),false)
			elif absf(p.x-brook(p.y))<46:
				continue
			elif p.x < -355 and p.y < -90 and p.x+p.y*1.5 < -685+28*sin(p.x/39):
				kind=-2
			if kind==-2:
				ledge(p,r)
			elif kind>=0:
				var variant:=r%3
				if own:
					variant=2 if kind==9 else 1
				stamp(kind,p+Vector2(0 if own else r%21-10,0),variant)
			elif not own and r%4==0 and kind==-1 and not trees.has(id):
				stamp(11,p,0)
			elif own and Rules.sector(id) in Rules.START and (c.x==24 or c.x==39 or c.y==24 or c.y==39) and r%4!=0:
				stamp(11,p,1+r%2)
			elif own and r%9==0 and not Rules.occupied(f,id):
				stamp(11,p,0)
	for i in range(4):
		var p:Vector2=farm.OBSTACLE[i]
		if not f.cleared[i]:
			stamp([0,1,8,8][i],p,2)
		elif i<2:
			stamp(10,p,1)
	draw_polyline(PackedVector2Array([Vector2(-14,-50),Vector2(-48,-26),Vector2(0,1)]),Color("f1c47e"),17)
	building(f.house,Vector2(0,-50))
	if f.stall or f.stall_ready:
		var base:=iso(Rules.STALL.get_center())
		building(9,base)
	if f.oven or f.oven_ready:
		var oven_pos:=iso(Rules.OVEN.get_center())
		building(8,oven_pos)
	if f.mill or f.mill_ready:
		var mill_pos:=iso(Rules.MILL.get_center())
		building(7,mill_pos)
	if f.coop or f.coop_ready:
		var coop_pos:=iso(Vector2i(28,35))
		building(6,coop_pos)
		if f.coop:
			draw_set_transform(coop_pos+Vector2(-17,34),0,Vector2(1,0.3))
			draw_circle(Vector2.ZERO,12,Color("542d1b55"))
			draw_set_transform(Vector2.ZERO)

# Timed overlays share the crop layer so a timer never redraws 4096 tiles.
static func phase(construction:int,deadline:int,now:int,active:int,ready:int) -> int:
	if construction:
		return 0
	if not deadline:
		return -1
	return active if deadline>now else ready

func marker(layer:Node2D,base:Vector2,id:int):
	if id<0:
		return
	var center:=base+Vector2(34,-34)
	layer.draw_circle(center,24,Color("562d21"))
	layer.draw_circle(center,21,Color("ffdf94"))
	layer.draw_texture_rect_region(Art.PRODUCTION,Rect2(center-Vector2(16,16),Vector2(32,32)),Art.production(id))

func draw_production(layer:Node2D,f:Dictionary,now:int):
	marker(layer,iso(Vector2i(28,35)),phase(f.coop_ready,f.batch,now,6,2))
	marker(layer,iso(Rules.MILL.get_center()),phase(f.mill_ready,f.grind,now,7,3))
	marker(layer,iso(Rules.OVEN.get_center()),phase(f.oven_ready,f.bake,now,8,4))
	var stall:=iso(Rules.STALL.get_center())
	if f.stall_ready:
		marker(layer,stall,0)
	elif f.stall:
		marker(layer,stall,1 if f.offer_ready>now else 9)
	if f.trophy:
		layer.draw_texture_rect_region(Art.PRODUCTION,Rect2(stall+Vector2(-51,-30),Vector2(32,32)),Art.production(5))
	if f.finish:
		marker(layer,Vector2(-75,-18),0)
		layer.draw_rect(Rect2(-25,-60,108,26),Color("542d1b"))
		layer.draw_string(farm.get_theme_default_font(),Vector2(-18,-41),"Obra %ds"%maxi(0,f.finish-now),0,-1,16)

# A winding tributary in the eastern forest. Owned lots have timber crossings.
func brook(y:float) -> float:
	var phase:=int(farm.host.state.seed)%7
	return 595+44*sin(y*0.017+phase)+17*sin(y*0.042)

func draw_brook(f:Dictionary):
	var stream:=PackedVector2Array()
	for i in range(-166,167):
		var y:=i*4.0
		stream.append(Vector2(brook(y),y))
	for i in range(5):
		draw_polyline(stream,[Color("7c9c3a"),Color("e0ca7d"),Color("9cfaef"),Color("5ccffa"),Color("379fe8")][i],[58,51,46,39,29][i])
	for i in range(1,stream.size()-1,2):
		var p:=stream[i]
		var n:=tiles[900+i]
		draw_rect(Rect2(p+Vector2(n%25-12,n%7-3),Vector2(n%8+3,2)),Color("c9fbff"))
		if i%13==0:
			draw_rect(Rect2(p+Vector2(0,-4),Vector2(2,9)),Color.WHITE)
			draw_rect(Rect2(p+Vector2(-3,-1),Vector2(8,2)),Color.WHITE)
		var sign_x:=1 if n%2==0 else -1
		if n%4==0:
			stamp(8,p+Vector2(sign_x*23,0),n%2)
		elif n%5==0:
			stamp(11,p+Vector2(sign_x*38,0),0)
		var c:=cell(p)
		if Rules.sector(index(c)) in f.lots and (c.x%8==0 or c.y%8==0):
			draw_rect(Rect2(p-Vector2(28,5),Vector2(56,10)),Color("834825"))
			draw_rect(Rect2(p-Vector2(27,4),Vector2(54,7)),Color("dfa668"))

func ledge(p:Vector2, n:int):
	var top:=PackedVector2Array([p+Vector2(-33,-20),p+Vector2(0,-37),p+Vector2(33,-20),p+Vector2(0,-3)])
	for s in [-1,1]:
		var edge:=p+Vector2(s*32,-20)
		var foot:=p+Vector2(0,-4)
		var wall:=Vector2(0,21)
		draw_colored_polygon(PackedVector2Array([edge,foot,foot+wall,edge+wall]),Color("b69c82" if s<0 else "897782"))
		for rib in [6,17,27]:
			var q:=foot+Vector2(s*rib,-rib*0.5)
			draw_line(q,q+Vector2(0,13+n%7),Color("695968"),3)
			draw_line(q+Vector2(3,0),q+Vector2(3,12),Color("d6c1a6"),2)
		draw_line(edge,foot,Color("7e9e3b"),7)
	draw_colored_polygon(top,Color("adce50"))
	if n%5==0:
		stamp(n%4,p-Vector2(0,21),n%3)
	elif n%3==0:
		stamp(11,p-Vector2(0,21),0)

func wildflowers(p:Vector2,r:int):
	var tuft:=p+Vector2(r%27-13,(r>>6)%13-6)
	for j in range(3):
		var base:=tuft+Vector2(j*4,2*(j%2))
		draw_line(base,base+Vector2(j-1,-4-r%3),Color("498736"),3)
		draw_rect(Rect2(base+Vector2(j-2,-4),Vector2(2,3)),Color("d3ec79"))
	if r%6==0:
		for j in range(2+(r>>5)%3):
			var bud:=tuft+Vector2(j*7,-5-(j*7)%9)
			draw_circle(bud,5,Color("4d8b28"))
			draw_circle(bud-Vector2(0,2),4,Color("fff2d5" if r%4 else "f48693"))
			draw_rect(Rect2(bud-Vector2(2,4),Vector2(4,4)),Color("ffc445"))
