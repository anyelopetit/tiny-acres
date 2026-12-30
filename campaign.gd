extends Control
const Game=preload("res://core/game.gd")
const Cat=Game.Cat
const Map=Game.Map
const V=preload("res://catalogs/visual.gd")
const Grass=preload("res://assets/terrain/pradera.png")
const Wild=preload("res://assets/wild.png")
const Houses=preload("res://assets/houses.png")
const Soil=preload("res://assets/terrain/surcos.png")
const Plants=preload("res://assets/plants.png")
const Names={"radish":"Rábano","carrot":"Zanahoria","corn":"Maíz","wheat":"Trigo","tomato":"Tomate",
	"wood":"Madera","stone":"Piedra","fiber":"Fibra","egg":"Huevo","bread":"Pan","flour":"Harina",
	"coop":"Gallinero","mill":"Molino","oven":"Horno","stand":"Puesto","fence":"Cerca","flowers":"Flores",
	"path":"Camino","bench":"Banco","fountain":"Fuente","axe2":"Hacha II","pick2":"Pico II","axe3":"Hacha III",
	"water":"Regar","harvest_radish":"Cosechar rábanos","sold_radish":"Vender rábanos","harvest_carrot":"Cosechar zanahorias",
	"clear_tree":"Talar árboles","clear_rock":"Picar rocas","house":"Casa","orders":"Pedidos","sectors":"Comprar terrenos",
	"axe":"Hacha","built_fence":"Construir cercas","has_coop":"Gallinero","made_egg":"Producir huevos","pick":"Pico",
	"orders_since_5":"Nuevos pedidos","has_mill":"Molino","made_flour":"Producir harina","clear_log":"Retirar troncos",
	"has_oven":"Horno","made_bread":"Hornear pan","specials":"Entregas especiales","has_stand":"Puesto","basket":"Cesta final"}
var game
var save
var host
var hud:=VBoxContainer.new()
var board:=Node2D.new()
var actor:=preload("res://avatar.gd").new()
var player:=Map.EXIT
var focus:=Map.to_screen(Map.EXIT)-Vector2(0,38)
var zoom:=0.85
var route:Array[Vector2i]=[]
var pending:={}
var animation:=""
var elapsed:=0.0
var hit:=false
var last:=-1
var stats:=Label.new()
var info:=Label.new()
var until:=0
var panel:=PanelContainer.new()
var choices:=VBoxContainer.new()
var selected:="radish"
var placement:={}
var target:=Map.EXIT
var fingers:={}
var dragged:=false
var press:=Vector2.ZERO
var brush:=""
var cells:=[]
var frozen:=false
var walking:=false
var feedback:=Label.new()
var ground:=Node2D.new()
var cached_phase:={}
var stride:=0.0

func now()->int:
	return int(Time.get_unix_time_from_system())

func _ready():
	clip_contents=true
	mouse_filter=MOUSE_FILTER_IGNORE
	add_child(board)
	board.add_child(ground)
	ground.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	ground.draw.connect(paint_ground)
	board.draw.connect(paint)
	board.move_child(ground,0)
	ground.show_behind_parent=true
	actor.look=host.state.get("look",actor.look).duplicate()
	board.add_child(actor)
	actor.position=Map.to_screen(player)
	resized.connect(align_board)
	var ui:=hud
	add_child(ui)
	ui.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ui.mouse_filter=MOUSE_FILTER_IGNORE
	var top:=HBoxContainer.new()
	ui.add_child(top)
	top.alignment=BoxContainer.ALIGNMENT_CENTER
	button(top,"Menú",leave)
	var portrait:=preload("res://portrait.gd").new()
	portrait.look=actor.look.duplicate()
	var frame:=Control.new()
	frame.custom_minimum_size=Vector2(46,46)
	frame.mouse_filter=MOUSE_FILTER_IGNORE
	top.add_child(frame)
	frame.add_child(portrait)
	portrait.scale=Vector2.ONE*0.72
	top.add_child(stats)
	stats.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	button(top,"−",zoom_by.bind(0.8))
	button(top,"+",zoom_by.bind(1.25))
	button(top,"Centrar",center)
	ui.add_child(info)
	info.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for label in [stats,info]:
		label.mouse_filter=MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size",18)
		label.add_theme_stylebox_override("normal",skin("204539"))
	var space:=Control.new()
	space.mouse_filter=MOUSE_FILTER_IGNORE
	space.size_flags_vertical=SIZE_EXPAND_FILL
	ui.add_child(space)
	var bar:=HBoxContainer.new()
	bar.alignment=BoxContainer.ALIGNMENT_CENTER
	ui.add_child(bar)
	var icons:={"Semillas":10,"Mercado":13,"Misiones":14,"Construir":4,"Pedidos":11,"Acciones":1}
	for title in icons:
		var b:=button(bar,title,show_page.bind(title))
		b.icon=preload("res://catalogs/art.gd").sprite(icons[title],true)
		b.add_theme_constant_override("icon_max_width",28)
	add_child(panel)
	panel.add_theme_stylebox_override("panel",skin("542d1b"))
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel.offset_left=100
	panel.offset_right=-100
	panel.offset_top=52
	panel.offset_bottom=-54
	var box:=VBoxContainer.new()
	panel.add_child(box)
	button(box,"Cerrar",panel.hide)
	feedback.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	feedback.add_theme_color_override("font_color",Color("ffdb99"))
	feedback.hide()
	box.add_child(feedback)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	box.add_child(scroll)
	scroll.add_child(choices)
	choices.size_flags_horizontal=SIZE_EXPAND_FILL
	panel.hide()
	tick()
	align_board()

func skin(code:String)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color(code)
	s.set_corner_radius_all(12)
	s.border_color=Color("ffbb55")
	s.set_border_width_all(2)
	s.set_content_margin_all(8)
	return s

func button(parent,text:String,action:Callable)->Button:
	var b:=Button.new()
	b.text=text
	b.custom_minimum_size=Vector2(46,46)
	b.add_theme_font_override("font",host.TitleFont)
	b.add_theme_font_size_override("font_size",23)
	for style in ["normal","hover","pressed"]:
		b.add_theme_stylebox_override(style,skin("99552d" if style=="normal" else "478726"))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func leave():
	if not route.is_empty() or animation!="":
		return
	set_process(false)
	hide()
	host.home()
	host.menu.show()
	queue_free()

func align_board():
	board.scale=Vector2.ONE*zoom
	board.position=size*0.5-focus*zoom

func center():
	focus=actor.position
	align_board()

func zoom_by(factor:float):
	zoom=clampf(zoom*factor,0.5,2.4)
	align_board()

func message(text:String):
	info.text=text
	until=Time.get_ticks_msec()+3200

func refresh():
	var s:Dictionary=game.s
	stats.text="Nv. %d · XP %d · Oro %d · Energía %d/%d · Agua %d/%d"%[s.level,s.xp,s.coins,s.energy,game.energy_max(),s.water,Cat.WATER_MAX]
	if Time.get_ticks_msec()>=until:
		var m:Dictionary=game.mission()
		info.text="%s ×%d · Toca el suelo para labrar o un brote para regar"%[Names[selected],s.seeds.get(selected,0)]
		if m.can_claim: info.text="¡Misión lista! Abre Misiones"
		if s.trophy: info.text="¡Trofeo de la cosecha!"
		if not placement.is_empty(): info.text="Toca la esquina del terreno · Acciones para cancelar"
		if walking: info.text="Caminar · Acciones para volver a cultivar"
		if brush!="": info.text="Arrastra por los cultivos · Acciones para cancelar"
	var phases:={}
	for key in s.plots:
		var plot:Dictionary=s.plots[key]
		if plot.crop!="":
			var duration:int=Cat.CROPS[plot.crop].time
			phases[key]=V.stage(0 if plot.watered_at<0 else plot.watered_at+duration,duration,s.time)
	if phases!=cached_phase or s.rev!=board.get_meta("revision",-1):
		cached_phase=phases
		board.set_meta("revision",s.rev)
		board.queue_redraw()
		ground.queue_redraw()

func tick():
	if frozen: return
	last=now()
	var work:bool=not game.s.work.is_empty()
	game.tick(last)
	if work and game.s.work.is_empty():
		if save.write(game.s)!=OK:
			frozen=true
			message("No se guardó la obra. Vuelve al menú.")
		else: message("Obra terminada")
	refresh()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_RESUMED and is_node_ready() and game!=null:
		tick()

func identify(op:Dictionary):
	if not op.has("id"): op.id=Crypto.new().generate_random_bytes(16).hex_encode()

func send(op:Dictionary):
	if frozen: return
	identify(op)
	var before:Dictionary=game.s.duplicate(true)
	var r:Dictionary=game.apply(op,now())
	if not r.ok:
		message(problem(r.error))
		feedback.text=info.text
		feedback.show()
		return
	if save.write(game.s)!=OK:
		game=Game.from_state(before)
		frozen=true
		panel.hide()
		message("Error al guardar. Vuelve al menú.")
		refresh()
		return
	var text:="Listo"
	for e in r.events:
		match e.type:
			"got": text="+%d %s"%[e.count,Names[e.item]]
			"level_up": text="¡Nivel %d!"%e.level
			"claimed": text="¡Misión completada!"
			"placed": text="Construcción colocada"
			"work_done": text="Obra terminada"
			"trophy": text="¡Trofeo de la cosecha!"
	message(text)
	panel.hide()
	placement.clear()
	if not game.walkable(player):
		player=Map.EXIT
		actor.position=Map.to_screen(player)
	refresh()

func problem(code:String)->String:
	return {"level":"Nivel insuficiente","no_energy":"Sin energía","no_water":"Recarga agua en la casa","no_seeds":"Compra semillas en Mercado",
		"no_coins":"Falta oro","no_items":"Faltan productos","no_materials":"Faltan recursos","occupied":"Despeja el terreno primero",
		"exit_blocked":"Deja libre el acceso","not_owned":"Terreno sin comprar","tool":"Mejora la herramienta","house":"Mejora la casa",
		"builder_busy":"Hay una obra en curso","reserved":"Zona reservada","crop_limit":"Límite de cultivos","not_ready":"Todavía no está listo",
		"claimed":"Ya completado","not_done":"Faltan objetivos","nothing_to_do":"Sin cambios","wait":"Espera para cambiar el pedido",
		"not_adjacent":"Elige un terreno contiguo","not_decor":"Solo se guardan adornos","busy":"En uso","name":"Revisa el nombre",
		"not_needed":"No necesitas rescate","not_ripe":"Todavía está creciendo","not_tilled":"Labra el suelo primero"}.get(code,"Acción no disponible")

func _process(delta):
	if now()!=last: tick()
	if not route.is_empty():
		var dest:=Map.to_screen(route.front())
		var diff:=dest-actor.position
		actor.position=actor.position.move_toward(dest,delta*180)
		stride+=delta
		actor.pose("walk",roundi(diff.angle()/(PI/4)),stride*1.6)
		if actor.position==dest: player=route.pop_front()
		if not Rect2(Vector2(35,95),size-Vector2(70,165)).has_point(board.transform*actor.position): center()
		return
	if animation=="":
		actor.pose("idle",actor.direction,0 if host.state.reduced else Time.get_ticks_msec()/2000.0)
		return
	elapsed+=delta
	var phase:=elapsed/0.7
	var diff:=Map.to_screen(target)-actor.position
	actor.pose(animation,roundi(diff.angle()/(PI/4)) if diff!=Vector2.ZERO else 2,phase)
	if not hit and phase>=0.5:
		hit=true
		pending.from_x=player.x
		pending.from_y=player.y
		send(pending)
	if phase>=1:
		animation=""
		pending={}

func travel(c:Vector2i,op:Dictionary,pose:String):
	var path:Array[Vector2i]=game.path(player,c)
	if path.is_empty():
		message("No hay camino")
		return
	if path.size()>1 and path.back()==c and pose!="" and op.op!="refill": path.pop_back()
	path.pop_front()
	route=path
	pending=op
	target=c
	identify(op)
	animation=pose
	elapsed=0
	hit=false
	panel.hide()

func _unhandled_input(event):
	if panel.visible or frozen or not is_visible_in_tree(): return
	if event is InputEventMagnifyGesture:
		zoom_by(event.factor)
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_by(1.12 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.89)
		return
	if event.device==InputEvent.DEVICE_ID_EMULATION: return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventMouseMotion): return
	var id:int=event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	var pos:Vector2=event.position
	var c:=Map.from_screen(board.to_local(pos))
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			fingers[id]=pos
			press=pos
			dragged=fingers.size()>1
			cells=[Game.key(c)]
		elif fingers.has(id):
			fingers.erase(id)
			if not fingers.is_empty() or animation!="" or not route.is_empty(): return
			if brush!="" and not dragged:
				travel(Game.cell_of(cells.front()),{"op":brush,"cells":cells.duplicate(),"crop":selected,"buy":false},"water" if brush=="water_many" else "sow")
			elif not dragged: tap(c)
	elif fingers.has(id):
		var prev:Vector2=fingers[id]
		fingers[id]=pos
		if fingers.size()==2:
			var other:Vector2=fingers.values()[1 if fingers.keys()[0]==id else 0]
			zoom_by(other.distance_to(pos)/maxf(1,other.distance_to(prev)))
		elif brush!="":
			if not cells.has(Game.key(c)): cells.append(Game.key(c))
		elif dragged or pos.distance_to(press)>7:
			dragged=true
			focus-=(pos-prev)/zoom
			focus=Map.to_screen(Map.from_screen(focus).clampi(0,Map.SIZE-1)) if not Rect2i(Vector2i.ZERO,Vector2i.ONE*Map.SIZE).has_point(Map.from_screen(focus)) else focus
			align_board()

func tap(c:Vector2i):
	target=c
	var sector:=Map.sector_of(c)
	if walking:
		travel(c,{},"")
		return
	if not game.owns(c):
		var reason:String=game.can_buy_sector(sector)
		if reason!="": message(problem(reason))
		else: show_page("Terreno")
		return
	if not placement.is_empty():
		placement.x=c.x
		placement.y=c.y
		show_page("Colocar")
		return
	if game.house_rect().has_point(c):
		show_page("Casa")
		return
	if game.placed_at(c)!="":
		show_page("Edificio")
		return
	var kind:String=game.obstacle_at(c)
	var state:String=game.plot_state(c)
	var op:={"x":c.x,"y":c.y,"crop":selected}
	if kind!="":
		op.op="clear"
		message("Despejar · %d de energía"%game.clear_cost(kind))
		travel(c,op,"mine" if kind=="rock" else ("pick" if kind=="weed" else "chop"))
	elif state=="growing":
		var p:Dictionary=game.s.plots[Game.key(c)]
		message("Cosecha en %d s"%(p.watered_at+Cat.CROPS[p.crop].time-game.s.time))
	elif c==Map.EXIT: travel(c,{},"")
	else:
		op.op={"":"till","tilled":"sow","dry":"water","ripe":"harvest"}[state]
		travel(c,op,{"till":"dig","sow":"sow","water":"water","harvest":"pick"}[op.op])

func draw_tile(tex,region,point,anchor):
	board.draw_texture_rect_region(tex,Rect2(point-Vector2(anchor),region.size),region)

func paint_ground():
	var s:Dictionary=game.s
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for c in [Vector2i.ZERO,Vector2i(Map.SIZE,0),Vector2i.ONE*Map.SIZE,Vector2i(0,Map.SIZE)]:
		var p:=Map.to_screen(c)-Vector2(0,16)
		points.append(p)
		uv.append(p/Grass.get_size())
	ground.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,Grass)
	for depth in range(Map.SIZE*2-1):
		for x in range(maxi(0,depth-Map.SIZE+1),mini(Map.SIZE,depth+1)):
			var c:=Vector2i(x,depth-x)
			var p:=Map.to_screen(c)
			var r:=absi(hash(Vector3i(x,c.y,s.seed)))
			var kind:String=game.obstacle_at(c)
			if not Map.INNER.has_point(c):
				kind={"forest":"tree","river":"river","hill":"rock"}[Map.terrain(c,s.seed)]
			if kind=="river":
				ground.draw_colored_polygon(PackedVector2Array([p+Vector2(-32,0),p+Vector2(0,-16),p+Vector2(32,0),p+Vector2(0,16)]),Color("56bdec"))
			elif kind=="weed":
				var tuft:=p+Vector2(r%17-8,(r>>6)%9-4)
				for j in 3:
					var foot:=tuft+Vector2(j*3,absi(j-1))
					ground.draw_line(foot,foot+Vector2(j*2-2,-5-r%4),Color("498736"),3)
					ground.draw_rect(Rect2(foot+Vector2(j*2-3,-6-r%4),Vector2(2,2)),Color("d3ec79"))
			elif kind!="":
				var tile:int={"tree":r%4,"rock":4,"log":5}[kind]
				ground.draw_texture_rect_region(Wild,Rect2(p-Vector2(V.TREE),Vector2(96,96)),V.region(tile+8*(r%3),96,8))
	for key in s.sectors:
		var sector:=Game.cell_of(key)
		var start:=Map.to_screen(sector*Map.SECTOR)-Vector2(0,16)
		for d in Map.DIRS:
			if not s.sectors.has(Game.key(sector+d)):
				var edge:=Map.to_screen(Vector2i(maxi(0,d.x),maxi(0,d.y))*Map.SECTOR)
				ground.draw_dashed_line(start+edge,start+edge+Map.to_screen(Vector2i(absi(d.y),absi(d.x))*Map.SECTOR),Color("fff2d5"),2,6)

func paint():
	var s:Dictionary=game.s
	draw_tile(Houses,V.region(s.house,224,5),Map.to_screen(Map.DOOR),V.BASE)
	for k in s.plots:
		var p:=Map.to_screen(Game.cell_of(k))
		var plot:Dictionary=s.plots[k]
		draw_tile(Soil,Rect2(0,0 if plot.watered_at<0 else 32,64,32),p,Vector2(32,16))
		if plot.crop!="":
			draw_tile(Plants,V.region(Cat.CROPS.keys().find(plot.crop)*6+cached_phase[k],32,6),p,V.PLANT)
	for uid in s.placed:
		var b:Dictionary=s.placed[uid]
		var point:=Map.to_screen(Game.rect_of(b).get_center())
		var index:=["coop","mill","oven","stand"].find(b.kind)
		if index>=0:
			draw_tile(Houses,V.region(index+6,224,5),point,V.BASE)
			if b.kind=="coop" and not b.has("building"):
				draw_tile(preload("res://assets/animals/gallina.png"),Rect2(0,0,32,32),point,Vector2(30,0))
		else:
			if b.kind=="fountain":
				board.draw_set_transform(point,0,Vector2(1,0.5))
				for ring in [[24,"625567"],[22,"d9c4ad"],[18,"56bdec"]]:
					board.draw_circle(Vector2.ZERO,ring[0],Color(ring[1]))
				board.draw_set_transform(Vector2.ZERO)
				board.draw_rect(Rect2(point-Vector2(4,17),Vector2(8,19)),Color("d9c4ad"))
				board.draw_circle(point-Vector2(0,18),6,Color("84e2ec"))
			else:
				var tile:int={"fence":0,"path":1,"flowers":2,"bench":3}[b.kind]
				draw_tile(preload("res://assets/decorations/garden.png"),Rect2(tile*48,0,48,48),point,Vector2(24,34))

func row(text:String,action:Callable):
	return button(choices,text,action)

func order(text:String,op:Dictionary):
	row(text,send.bind(op))

func line(text:String):
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",17)
	choices.add_child(label)

func goods(items:Dictionary)->String:
	var parts:=PackedStringArray()
	for key in items: parts.append("%s ×%d"%[Names.get(key,key),items[key]])
	return " · ".join(parts)

func cost(data:Dictionary)->String:
	var parts:=PackedStringArray(["%d oro"%data.coins])
	for key in Cat.MATERIAL_COST:
		if data.get(key,0)>0: parts.append("%d %s"%[data[key],Names[key]])
	if data.get("time",0)>0: parts.append("%d s"%data.time)
	return " · ".join(parts)

func mode(op:Dictionary,tool:String=""):
	placement=op.duplicate()
	walking=tool=="walk"
	brush="" if walking else tool
	panel.hide()
	until=0
	refresh()

func choose(crop:String):
	selected=crop
	mode({})

func rotate():
	placement.rot=posmod(placement.rot+1,4)
	show_page("Colocar")

func show_page(title:String):
	if animation!="" or not route.is_empty() or frozen: return
	fingers.clear()
	feedback.hide()
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	var s:Dictionary=game.s
	panel.show()
	var scroll:=choices.get_parent() as ScrollContainer
	scroll.scroll_vertical=0
	line(title+" · "+str(s.coins)+" oro")
	match title:
		"Acciones":
			row("Cultivar · Cancelar herramienta",mode.bind({}))
			row("Caminar sin labrar",mode.bind({},"walk"))
			row("Recargar en la casa",travel.bind(Map.EXIT,{"op":"refill"},"water"))
			row("Regar arrastrando · Nv. %d"%Cat.DRAG_LEVEL,mode.bind({},"water_many"))
			row("Sembrar arrastrando · Nv. %d"%Cat.DRAG_LEVEL,mode.bind({},"sow_many"))
			var edit:=LineEdit.new()
			edit.text=s.name
			edit.placeholder_text="Nombre"
			choices.add_child(edit)
			row("Guardar nombre",func(): send({"op":"rename","name":edit.text}))
		"Semillas","Mercado":
			for crop in Cat.CROPS:
				var data:Dictionary=Cat.CROPS[crop]
				var caption:="%s ×%d · Nv. %d · %d s"%[Names[crop],s.seeds.get(crop,0),data.level,data.time]
				if title=="Semillas": row(caption,choose.bind(crop))
				else: order("Comprar 1 · %s · Nv. %d · %d oro · Tienes %d"%[Names[crop],data.level,data.cost,s.seeds.get(crop,0)],{"op":"buy","kind":"seed","item":crop,"count":1})
			if title=="Mercado":
				for id in Cat.MATERIAL_COST:
					order("Comprar %s · %d oro"%[Names[id],Cat.MATERIAL_COST[id]],{"op":"buy","kind":"material","item":id,"count":1})
				for id in Cat.SELL:
					if game.item(id)>0:
						order("Vender %s ×%d · %d oro"%[Names[id],game.item(id),game.item(id)*Cat.SELL[id]],{"op":"sell","item":id,"count":game.item(id)})
				if game.can_rescue(): order("Pedir ayuda",{"op":"rescue"})
		"Misiones":
			var m:Dictionary=game.mission()
			for g in m.goals: line("%s   %d/%d"%[Names[g.id],g.have,g.need])
			line("XP %d/%d · Premio %d XP y %d oro"%[s.xp,m.xp_needed,m.xp,m.coins])
			if m.can_claim: order("Reclamar",{"op":"claim"})
			line(goods(s.items))
		"Terreno":
			var sector:=Map.sector_of(target)
			order("Comprar terreno · %d oro"%game.sector_price(),{"op":"buy_sector","sx":sector.x,"sy":sector.y})
		"Casa","Construir":
			line(goods(s.items))
			if not s.work.is_empty(): line("Obra · %d s"%[s.work.ready_at-s.time])
			if s.house+1<Cat.HOUSE.size():
				row("Casa C%d · %s"%[s.house+1,cost(Cat.HOUSE[s.house+1])],show_page.bind("Ampliar"))
			for id in Cat.TOOLS:
				order(Names[id]+" · "+cost(Cat.TOOLS[id]),{"op":"tool","item":id})
			for id in Cat.BUILDINGS:
				var data:Dictionary=Cat.BUILDINGS[id]
				row("%s · Nv. %d · C%d · %s · Guardados %d"%[Names[id],data.level,data.house,cost(data),s.stored.get(id,0)],mode.bind({"op":"build","item":id,"rot":0}))
		"Ampliar":
			line("Se devuelven las semillas y adornos del área ampliada.")
			order("Confirmar ampliación",{"op":"upgrade_house","confirm":true})
		"Colocar":
			var kind:String=placement.item if placement.op=="build" else s.placed[placement.uid].kind
			var reason:String=game.build_error(kind,target,placement.rot,placement.get("uid",""))
			line("%s · %s · %d°"%[Names[kind],target,placement.rot*90])
			row("Girar",rotate)
			row("Elegir otra casilla",panel.hide)
			if reason=="": order("Confirmar",placement.duplicate())
			else: line(problem(reason))
		"Edificio":
			var uid:String=game.placed_at(target)
			var b:Dictionary=s.placed[uid]
			line(Names[b.kind])
			if Cat.RECIPES.has(b.kind):
				var recipe:Dictionary=Cat.RECIPES[b.kind]
				line(goods(recipe["in"])+" → "+goods(recipe.out))
				match game.batch_state(uid):
					"idle": order("Producir · %d s"%recipe.time,{"op":"start_batch","uid":uid})
					"ready": order("Recoger",{"op":"collect_batch","uid":uid})
					"working": line("Faltan %d s"%(b.batch_at+recipe.time-s.time))
					"building": line("En construcción")
			row("Mover",mode.bind({"op":"move","uid":uid,"rot":b.rot}))
			if Cat.BUILDINGS[b.kind].get("decor",false): order("Guardar",{"op":"store","uid":uid})
		"Pedidos":
			line(goods(s.items))
			for i in s.orders.size():
				var items:Dictionary=s.orders[i].goods
				order("Entregar "+goods(items)+" · %d oro"%Game.order_pay(items),{"op":"deliver_order","index":i})
				order("Cambiar pedido",{"op":"swap_order","index":i})
			order("Especial · "+goods(Cat.SPECIAL),{"op":"deliver_special"})
			order("Cesta · "+goods(Cat.BASKET),{"op":"deliver_basket"})
