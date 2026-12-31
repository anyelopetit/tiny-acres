extends Node2D
## Efectos transitorios. La tierra sigue el mapa y las monedas siguen la interfaz.
const Kit=preload("res://ui/kit.gd")
const Map=preload("res://core/world_map.gd")
const Art=Kit.Art
const MAX_PLOTS:=24
const FLIGHT:=0.63
const STAGGER:=0.075
const Soil:=[Color("71321b"),Color("b65a29"),Color("ed9b4c")]
const Drops:=[Color("187abe"),Color("56d7ff"),Color("e4ffff")]
const Seeds:=[Color("864021"),Color("efab39"),Color("ffed9d")]
var plots:Array[Dictionary]=[]
var flights:Array[Dictionary]=[]
var sprouts:={}
var farm
var tutorial_coin:Control
var tutorial_sale:Control
var coin:=Art.sprite(0,true)

func _ready():
	farm=get_parent()
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)

func center(control:Control)->Vector2:
	return to_local(control.get_global_transform()* (control.size/2))

func destination()->Control:
	for ui in [farm.shop,farm.journal,farm.workshop,farm.social,farm.hud]:
		if ui.visible and is_instance_valid(ui.gold_icon) and ui.gold_icon.is_visible_in_tree():
			return ui.gold_icon
	if is_instance_valid(tutorial_coin) and tutorial_coin.is_visible_in_tree(): return tutorial_coin
	return null

func play(op:Dictionary,before:Dictionary,result:Dictionary):
	if farm.host.state.reduced or result.get("repeated",false): return
	match op.op:
		"sell":
			if farm.game.s.coins<=before.coins: return
			var source:Vector2=farm.size*Vector2(0.5,0.57)
			if farm.shop.visible and is_instance_valid(farm.shop.product): source=center(farm.shop.product)
			elif is_instance_valid(tutorial_sale) and tutorial_sale.is_inside_tree(): source=center(tutorial_sale)
			var count:=clampi(op.count+2,3,7)
			if flights.size()>=4: flights.pop_front()
			var target:=destination()
			flights.append({"start":source,"age":0.0,"count":count,"end":center(target) if target else source})
		"water_many","sow_many":
			var index:=0
			var seen:={}
			for key in op.cells:
				if seen.has(key) or before.plots.get(key)==farm.game.s.plots.get(key): continue
				seen[key]=true
				add_plot(op.op.trim_suffix("_many"),farm.Game.cell_of(key),minf(index*0.045,0.32))
				index+=1
		"till","sow","water","helped","harvest":
			var crop:Texture2D
			if op.op=="harvest":
				for event in result.events:
					if event.type=="got": crop=Kit.item_texture(event.item)
			add_plot("water" if op.op=="helped" else op.op,Vector2i(op.x,op.y),0,crop)
		_: return
	move_to_front()
	set_process(true)
	queue_redraw()

## Astillas en cada golpe de hacha.
func strike(cell:Vector2i):
	if farm.host.state.reduced: return
	add_plot("chop",cell,0)
	farm.props.shake(cell)
	set_process(true)

func add_plot(kind:String,cell:Vector2i,delay:float,crop:Texture2D=null):
	if plots.size()>=MAX_PLOTS: plots.pop_front()
	plots.append({"kind":kind,"point":Map.to_screen(cell),"age":-delay,"crop":crop})

func growth(previous:Dictionary,current:Dictionary):
	if farm.host.state.reduced or previous==current: return
	for key in previous:
		if not current.has(key): sprouts.erase(key)
		elif current[key]>previous[key]: sprouts[key]=0.0
	if not sprouts.is_empty(): set_process(true)

func _process(delta):
	if not sprouts.is_empty():
		for key in sprouts.keys():
			sprouts[key]+=delta
			if sprouts[key]>=0.42 or farm.host.state.reduced: sprouts.erase(key)
			farm.props.sprout(key)
	if farm.host.state.reduced:
		plots.clear()
		flights.clear()
	for i in range(plots.size()-1,-1,-1):
		var p:=plots[i]
		p.age+=delta
		if p.age>=0.78: plots.remove_at(i)
	for i in range(flights.size()-1,-1,-1):
		var f:=flights[i]
		f.age+=delta
		var target:=destination()
		var left:float=FLIGHT+(f.count-1)*STAGGER-f.age
		if target:
			f.end=f.end.lerp(center(target),clampf(delta/maxf(delta,minf(0.09,left+delta)),0,1))
		if left<=0:
			if target: Kit.Finish.pulse(target)
			flights.remove_at(i)
	queue_redraw()
	if plots.is_empty() and flights.is_empty() and sprouts.is_empty(): set_process(false)

func _draw():
	if not (farm.shop.visible or farm.journal.visible or farm.social.visible or (farm.workshop.visible and not farm.workshop.sees_map())):
		for p in plots:
			if p.age>=0: field(p)
	if flights.is_empty(): return
	if not destination(): return
	for f in flights:
		var end:Vector2=f.end
		for i in f.count:
			var t:float=(f.age-i*STAGGER)/FLIGHT
			if t<0 or t>=1: continue
			var mid:Vector2=f.start.lerp(end,0.78)+Vector2((i%3-1)*32,14+i*8)
			var pos:Vector2=f.start.bezier_interpolate(f.start+Vector2(-54,-65),mid,end,t)
			var radius:=roundf(12+6*sin(t*PI))
			var half:=Vector2(maxf(3,roundf(radius*absf(cos(t*TAU+i*0.35)))),radius)
			draw_texture_rect(coin,Rect2(pos.round()-half,half*2),false)
			if t<0.85: draw_rect(Rect2(pos.round()+Vector2(-3,-radius+3),Vector2(5,3)),Color("fffcc2"))

func field(p:Dictionary):
	var origin:Vector2=farm.board.transform*p.point
	var k:=clampf(float(farm.zoom),0.65,1.6)
	var age:float=p.age
	var wet:bool=p.kind=="water"
	var sow:bool=p.kind=="sow"
	var colors:Array=Drops if wet else (Seeds if sow else Soil)
	var unit:=maxf(1,roundf(2*k))
	for i in (5 if sow else 10):
		var t:float=(age-(i%4)*0.026)/(0.36+(i%3)*0.055)
		if t<0 or t>=1: continue
		var dx:float=(-1 if i%2 else 1)*(11+i*2.4)
		var dy:float=(i%3-1)*6
		var offset:=Vector2(dx*t,dy*t-4*t*(1-t)*(14+(i*7)%24))
		if sow: offset=Vector2(dx*(1.3-t),-42+42*t*t+dy)
		var at:Vector2=(origin+offset*k).round()
		var d:=unit*(2 if t<0.7 else 1)
		draw_rect(Rect2(at,Vector2(d+unit,d+unit)),colors[0])
		draw_rect(Rect2(at,Vector2(d,d)),colors[1])
		draw_rect(Rect2(at,Vector2(unit,unit)),colors[2])
	if wet and age<0.56:
		for i in 12:
			var a:=i*TAU/12
			var pos:=origin+Vector2(cos(a),sin(a)*0.47)*(6+39*age)*k
			draw_rect(Rect2(pos.round(),Vector2(3,1)*unit),Color(0.68,0.94,1,1-age/0.56))
	if p.crop:
		var t:=age/0.78
		var h:=4*t*(1-t)*60+20*t
		var point:=origin+Vector2(26*t-4,-h)*k
		var side:=roundf(k*(25+31*sin(PI*t)))
		var shadow:=roundf(k*(13-6*sin(PI*t)))
		draw_rect(Rect2((origin+Vector2(26*t*k-shadow,0)).round(),Vector2(shadow*2,4)),Color("53220e73"))
		draw_texture_rect(p.crop,Rect2((point-Vector2.ONE*side/2).round(),Vector2.ONE*side),false,Color(1,1,1,clampf((1-t)*5,0,1)))
