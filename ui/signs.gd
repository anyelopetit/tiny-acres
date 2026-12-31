extends Node2D
## Contadores sobre cultivos, obras y producción, y flecha hacia el objetivo pedido.
## Se dibujan en la pantalla y no en el tablero, para que el texto no cambie de tamaño con el zoom.

const Kit=preload("res://ui/kit.gd")
const Goals=preload("res://ui/goals.gd")
const Props=preload("res://props.gd")
const CLOSE:=0.7   # con menos zoom solo se ven los iconos de listo
var farm
var entries:=[]
var boxes:Array[Rect2]=[]
var mark:=Vector2i(-1,-1)
var until:=0
var pill:=Kit.style("183d30ec","f6b951",9,2)
var ready_skin:=Kit.style("fff0ccf4","4f9a2e",12,3)
var dry_skin:=Kit.style("fff0ccf4","258aba",12,2)
var drop:=Kit.Art.sprite(1,true)

func _ready():
	farm=get_parent()
	texture_filter=TEXTURE_FILTER_NEAREST
	set_process(false)

func point(c:Vector2i):
	mark=c
	until=Time.get_ticks_msec()+7000
	set_process(true)

func clear_mark():
	mark=Vector2i(-1,-1)
	set_process(false)
	queue_redraw()

func _process(_delta):
	if Time.get_ticks_msec()>until: clear_mark()
	queue_redraw()

## Los cultivos vecinos de la misma especie y en el mismo estado comparten contador.
func update():
	entries.clear()
	var game=farm.game
	var s:Dictionary=game.s
	var seen:={}
	for key in s.plots:
		if seen.has(key) or s.plots[key].crop=="": continue
		var crop:String=s.plots[key].crop
		var first:Vector2i=farm.Game.cell_of(key)
		var state:String=game.plot_state(first)
		var group:=[]
		var queue:=[first]
		seen[key]=true
		var left:=1<<30
		while not queue.is_empty():
			var c:Vector2i=queue.pop_back()
			var plot:Dictionary=s.plots[farm.Game.key(c)]
			group.append(c)
			left=mini(left,plot.watered_at+farm.Cat.CROPS[crop].time-s.time)
			for d in farm.Map.DIRS:
				var k:String=farm.Game.key(c+d)
				if not seen.has(k) and s.plots.has(k) and s.plots[k].crop==crop and game.plot_state(c+d)==state:
					seen[k]=true
					queue.append(c+d)
		# Sobre la casilla más cercana al centro del grupo, para que siempre señale un cultivo.
		var middle:=Vector2.ZERO
		for c in group: middle+=Vector2(c)/group.size()
		group.sort_custom(func(a,b): return middle.distance_squared_to(a)<middle.distance_squared_to(b))
		add(farm.Map.to_screen(group[0])-Vector2(0,24),state,left,crop)
	for uid in s.placed:
		var b:Dictionary=s.placed[uid]
		if not farm.Cat.RECIPES.has(b.kind): continue
		var state:String=game.batch_state(uid)
		var recipe:Dictionary=farm.Cat.RECIPES[b.kind]
		if state in ["working","ready"]:
			add(Props.crown(6+Props.MODELS.find(b.kind),farm.Game.rect_of(b)),"growing" if state=="working" else "ripe",b.batch_at+recipe.time-s.time,recipe.out.keys()[0])
	if not s.work.is_empty():
		var at:Vector2=Props.crown(s.house,farm.Map.house_rect(farm.Cat.HOUSE[s.house].size)) if s.work.kind=="house" else Props.crown(6+Props.MODELS.find(s.work.kind),farm.Game.rect_of(s.placed[s.work.uid]))
		add(at,"growing",s.work.ready_at-s.time,"")
	var order:=["ripe","dry","growing"]
	entries.sort_custom(func(a,b): return order.find(a.state)<order.find(b.state) if a.state!=b.state else a.at.y>b.at.y)
	queue_redraw()

func add(at:Vector2,state:String,left:int,item:String):
	entries.append({"at":at,"state":state,"left":left,"item":item})

## Lo que falta para que caiga el árbol, sobre su copa.
func fell():
	var at:Vector2=farm.board.transform*(farm.Map.to_screen(farm.target)-Vector2(0,74))
	var rect:=Rect2((at-Vector2(46,30)).round(),Vector2(92,32))
	draw_style_box(pill,rect)
	draw_string(Kit.FontTitle,rect.position+Vector2(0,16),"%d s"%ceili(farm.span-farm.elapsed),HORIZONTAL_ALIGNMENT_CENTER,92,16,Color(Kit.Paper))
	draw_rect(Rect2(rect.position+Vector2(8,20),Vector2(76,6)),Color("392516"))
	draw_rect(Rect2(rect.position+Vector2(8,20),Vector2(roundf(76*clampf(farm.elapsed/farm.span,0,1)),6)),Color("8fd14f"))

func _draw():
	boxes.clear()
	if farm.busy() or not (farm.hud.visible or "friend" in farm): return
	var area:=Rect2(Vector2.ZERO,farm.size).grow(40)
	for e in entries:
		if e.state!="ripe" and farm.zoom<CLOSE: continue
		var text:="" if e.state!="growing" else Goals.brief(e.left)
		var box:=Vector2(34,34) if text=="" else Vector2(Kit.FontTitle.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+16,24)
		var at:Vector2=farm.board.transform*e.at
		var rect:=Rect2((at-Vector2(box.x/2,box.y)).round(),box)
		if not area.has_point(at) or boxes.any(func(b): return b.intersects(rect)): continue
		boxes.append(rect)
		if text!="":
			draw_style_box(pill,rect)
			draw_string(Kit.FontTitle,rect.position+Vector2(8,17),text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(Kit.Paper))
		else:
			draw_style_box(ready_skin if e.state=="ripe" else dry_skin,rect)
			draw_texture_rect(drop if e.state=="dry" else Kit.item_texture(e.item),rect.grow(-4),false)
	if farm.felling(): fell()
	if mark.x<0: return
	var spot:Vector2=farm.board.transform*farm.Map.to_screen(mark)
	var ring:=PackedVector2Array()
	for offset in [Vector2.UP*16,Vector2.RIGHT*32,Vector2.DOWN*16,Vector2.LEFT*32,Vector2.UP*16]: ring.append(spot+offset*farm.zoom)
	draw_polyline(ring,Color("522915"),6)
	draw_polyline(ring,Color("ffdb61"),3)
	var lift:=0.0 if farm.host.state.reduced else 7*absf(sin(Time.get_ticks_msec()/260.0))
	var tip:=spot-Vector2(0,64*farm.zoom+lift+8)
	for part in [[4,"522915"],[0,"ffdb61"]]:
		var g:int=part[0]
		draw_colored_polygon(PackedVector2Array([tip+Vector2(-15-g*1.6,-20-g),tip+Vector2(15+g*1.6,-20-g),tip+Vector2(0,g*1.6)]),Color(part[1]))
