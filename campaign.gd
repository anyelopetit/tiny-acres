extends Control
const Game=preload("res://core/game.gd")
const Cat=Game.Cat
const Notice=preload("res://notice.gd")
const Map=Game.Map
const V=preload("res://catalogs/visual.gd")
const Props=preload("res://props.gd")
const Houses=preload("res://assets/houses.png")
const Soil=preload("res://assets/terrain/surcos.png")
const Names={"radish":"Rábano","carrot":"Zanahoria","corn":"Maíz","wheat":"Trigo","tomato":"Tomate",
	"wood":"Madera","stone":"Piedra","fiber":"Fibra","egg":"Huevo","bread":"Pan","flour":"Harina",
	"coop":"Gallinero","mill":"Molino","oven":"Horno","stand":"Puesto","fence":"Cerca","flowers":"Flores",
	"path":"Camino","bench":"Banco","fountain":"Fuente","axe2":"Hacha II","pick2":"Pico II","axe3":"Hacha III",
	"water":"Regar","harvest_radish":"Cosechar rábanos","sold_radish":"Vender rábanos","harvest_carrot":"Cosechar zanahorias",
	"daily":"Tareas diarias","harvest_wheat":"Cosechar trigo","harvest_corn":"Cosechar maíz","harvest_tomato":"Cosechar tomates",
	"clear_tree":"Talar árboles","clear_rock":"Picar rocas","house":"Ampliar la casa","orders":"Entregar pedidos","sectors":"Comprar terrenos",
	"axe":"Fabricar hacha","built_fence":"Construir cercas","has_coop":"Construir gallinero","made_egg":"Producir huevos","pick":"Fabricar pico",
	"orders_since_5":"Nuevos pedidos","has_mill":"Construir molino","made_flour":"Producir harina","clear_log":"Retirar troncos",
	"has_oven":"Construir horno","made_bread":"Hornear pan","specials":"Entregas especiales","has_stand":"Construir puesto","basket":"Cesta final"}
var game
var save
var host
var fx:=preload("res://ui/farm_fx.gd").new()
var rewards:=preload("res://ui/rewards.gd").new()
var hud:=preload("res://ui/hud.gd").new()
var social:=preload("res://ui/social.gd").new()
var board:=Node2D.new()
var props:=Props.new()
var actor:=preload("res://avatar.gd").new()
var player:=Map.EXIT
var focus:=Map.to_screen(Map.EXIT)-Vector2(0,38)
var zoom:=0.85
var route:Array[Vector2i]=[]
var pending:={}
var animation:=""
var elapsed:=0.0
var hit:=false
const SWING:=0.7
var span:=SWING     # duración de la faena en curso: un golpe, o la tala entera
var felled:={}      # segundos ya talados de cada árbol a medias
var last:=-1
var info:=Label.new()
var until:=0
var workshop:=preload("res://ui/workshop.gd").new()
const Goals=preload("res://ui/goals.gd")
var levelup:=preload("res://ui/levelup.gd").new()
var signs:=preload("res://ui/signs.gd").new()
var journal:=preload("res://ui/journal.gd").new()
var shop:=preload("res://ui/shop.gd").new()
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
var ground:=preload("res://terrain.gd").new()
var cached_phase:={}
var tracking:=""
var stride:=0.0
var online
var page:=""

func now()->int:
	return int(Time.get_unix_time_from_system())

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	add_child(board)
	board.add_child(ground)
	ground.setup(self)
	board.draw.connect(paint)
	board.move_child(ground,0)
	ground.show_behind_parent=true
	actor.look=host.state.get("look",actor.look).duplicate()
	props.view=self
	board.add_child(props)
	props.add_child(actor)
	actor.position=Map.to_screen(player)
	resized.connect(align_board)
	add_child(signs)
	add_child(fx)
	add_child(rewards)
	add_child(hud)
	hud.setup(self)
	add_child(shop)
	add_child(journal)
	add_child(workshop)
	add_child(social)
	add_child(levelup)
	for modal in [shop,journal,workshop,social,levelup]:
		modal.visibility_changed.connect(func():
			hud.visible=not busy()
			signs.queue_redraw()
		)
	tick()
	align_board()
	if save!=null:
		online=preload("res://online.gd").new()
		online.view=self
		add_child(online)

func busy()->bool:
	return social.visible or shop.visible or journal.visible or workshop.visible or levelup.visible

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
	preload("res://ui/finish.gd").bevel(b)
	return b

func felling()->bool:
	return animation!="" and span>SWING and route.is_empty()

## Deja la tala a medias. Al volver a tocar el árbol sigue por donde iba.
func rest():
	if not felling() or hit: return
	felled[Game.key(target)]=elapsed
	animation=""
	pending={}
	message("Tala en pausa · Toca el árbol para seguir")
	signs.queue_redraw()

func leave():
	rest()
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
	signs.queue_redraw()
	if workshop.visible: workshop.queue_redraw()

## La cámara se detiene en el límite de lo comprable y se desliza por él.
static func hold(p:Vector2)->Vector2:
	var c:=(Vector2(p.x/32+p.y/16,p.y/16-p.x/32)/2).clamp(Map.INNER.position,Map.INNER.end)
	return Vector2((c.x-c.y)*32,(c.x+c.y)*16)

func center():
	focus=actor.position
	align_board()

func zoom_by(factor:float):
	zoom=clampf(zoom*factor,0.5,2.4)
	align_board()

func message(text:String):
	tracking=""
	info.text=text
	until=Time.get_ticks_msec()+3200

## Lleva la cámara a una casilla y la señala.
func point_at(c:Vector2i,text:String):
	focus=hold(Map.to_screen(c))
	zoom=maxf(zoom,0.85)
	align_board()
	message(text)
	until+=4000
	signs.point(c)

func explain(index:int):
	message(Goals.resource(game,index))
	until+=2000

func harvest_clock():
	if tracking=="": return
	if not game.s.plots.has(tracking) or game.plot_state(Game.cell_of(tracking))!="growing":
		tracking=""
		until=0
		return
	var plot:Dictionary=game.s.plots[tracking]
	var seconds:int=plot.watered_at+Cat.CROPS[plot.crop].time-game.s.time
	info.text="%s · Cosecha en %02d:%02d:%02d"%[Names[plot.crop],seconds/3600,(seconds/60)%60,seconds%60]

func refresh():
	var s:Dictionary=game.s
	hud.update_values(self)
	harvest_clock()
	if Time.get_ticks_msec()>=until:
		var m:Dictionary=game.mission()
		info.text=Goals.hint(self)
		if m.can_claim: info.text="¡Misión lista! Abre Misiones"
		elif game.tasks_ready(): info.text="¡Tarea lista! Abre Misiones"
		if s.trophy and s.level==Cat.TROPHY_LEVEL: info.text="¡Trofeo de la cosecha!"
		if not placement.is_empty(): info.text="Toca la esquina del terreno · Acciones para cancelar"
		if walking: info.text="Caminar · Acciones para volver a cultivar"
		if brush!="": info.text="Arrastra por los cultivos · Acciones para cancelar"
	redraw()

func redraw():
	var s:Dictionary=game.s
	var phases:={}
	for key in s.plots:
		var plot:Dictionary=s.plots[key]
		if plot.crop!="":
			var duration:int=Cat.CROPS[plot.crop].time
			phases[key]=V.stage(0 if plot.watered_at<0 else plot.watered_at+duration,duration,s.time)
	if tracking!="" and Time.get_ticks_msec()>=until: tracking=""
	if hud.visible and not cached_phase.is_empty() and phases!=cached_phase:
		var ripe:=0
		for key in phases:
			if phases[key]==5 and cached_phase.get(key,5)!=5: ripe+=1
		if ripe>0:
			rewards.pop("¡Cosecha lista!" if ripe==1 else "¡%d cultivos listos!"%ripe,Vector2(size.x/2,171),host.state.reduced,10)
	signs.update()
	if phases!=cached_phase or s.rev!=board.get_meta("revision",-1):
		fx.growth(cached_phase,phases)
		cached_phase=phases
		board.set_meta("revision",s.rev)
		board.queue_redraw()
		ground.refresh()
		props.refresh()

func tick():
	if frozen: return
	last=now()
	var work:bool=not game.s.work.is_empty()
	game.tick(last)
	workshop.update_time()
	if work and game.s.work.is_empty():
		if save.write(game.s)!=OK:
			frozen=true
			message("No se guardó la obra. Vuelve al menú.")
		else:
			message("Obra terminada")
			rewards.pop("¡Obra terminada!",size/2,host.state.reduced,3)
			if online: online.changed()
	refresh()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_RESUMED and is_node_ready() and game!=null:
		Game.zone=Game.phone_zone()
		tick()

func identify(op:Dictionary):
	if not op.has("id"): op.id=Crypto.new().generate_random_bytes(16).hex_encode()

func send(op:Dictionary)->bool:
	if frozen: return false
	identify(op)
	var before:Dictionary=game.s.duplicate(true)
	var r:Dictionary=game.apply(op,now())
	if not r.ok:
		message(problem(r.error))
		if hud.visible: rewards.pop(info.text,Vector2(size.x/2,156),host.state.reduced,14)
		return false
	if save.write(game.s)!=OK:
		game=Game.from_state(before)
		frozen=true
		message("Error al guardar. Vuelve al menú.")
		refresh()
		return false
	if r.get("repeated",false):
		refresh()
		return true
	var text:String=preload("res://ui/rewards.gd").Actions.get(op.op,"")
	if op.op=="sell": text="Venta · Saldo %d oro"%game.s.coins
	if op.op=="buy": text="Compra · Saldo %d oro"%game.s.coins
	if op.op=="harvest": text="Cosecha guardada · Puedes venderla en Mercado"
	for e in r.events:
		match e.type:
			"got": text="%s en la mochila · %d"%[Names[e.item],game.item(e.item)]
			"level_up": text="¡Nivel %d!"%e.level
			"claimed": text="¡Misión completada!"
			"placed": text="Construcción colocada"
			"work_done": text="Obra terminada"
			"trophy": text="¡Trofeo de la cosecha!"
	if text!="": message(text)
	fx.play(op,before,r)
	rewards.outcome(self,op,before,r)
	if online: online.changed()
	# La guía inicial tiene su propia pantalla de premio.
	if game.s.level>before.level and (hud.visible or busy()):
		journal.hide()
		workshop.hide()
		levelup.open(self)
	if op.op in ["water","clear"]: Notice.ask()
	placement.clear()
	if not game.walkable(player):
		player=Map.EXIT
		actor.position=Map.to_screen(player)
	refresh()
	return true

## Cambio que no pide el jugador, como el riego de un amigo. No toca paneles ni la acción en curso.
func quiet(op:Dictionary)->String:
	if frozen: return "save"
	var before:Dictionary=game.s.duplicate(true)
	var r:Dictionary=game.apply(op,now())
	if not r.ok: return r.error
	if save.write(game.s)!=OK:
		game=Game.from_state(before)
		return "save"
	fx.play(op,before,r)
	rewards.outcome(self,op,before,r)
	refresh()
	return "" if not r.get("repeated",false) else "repeated"

func reopen():
	set_process(false)
	hide()
	queue_free()
	host.open_campaign()

func problem(code:String)->String:
	if code=="no_energy": return "Sin energía · +1 en %s"%Goals.brief(Goals.energy_wait(game,1))
	return {"level":"Nivel insuficiente","no_water":"Recarga agua en la casa","no_seeds":"Compra semillas en Mercado",
		"no_coins":"Falta oro","no_items":"Faltan productos","no_materials":"Faltan recursos","occupied":"Despeja el terreno primero",
		"exit_blocked":"Deja libre el acceso","not_owned":"Terreno sin comprar","tool":"Mejora la herramienta","house":"Mejora la casa",
		"builder_busy":"Hay una obra en curso","reserved":"Zona reservada","crop_limit":"Límite de cultivos","not_ready":"Todavía no está listo",
		"claimed":"Ya completado","not_done":"Faltan objetivos","nothing_to_do":"Sin cambios","expired":"Ya hay tareas nuevas","wait":"Espera para cambiar el pedido",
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
	var blow:=floori(elapsed/SWING+0.5)
	elapsed+=delta
	var phase:=elapsed/SWING
	var diff:=Map.to_screen(target)-actor.position
	actor.pose(animation,roundi(diff.angle()/(PI/4)) if diff!=Vector2.ZERO else 2,phase)
	if felling():
		signs.queue_redraw()
		if floori(phase+0.5)>blow: fx.strike(target)
	if not hit and elapsed>=span-SWING/2:
		hit=true
		pending.from_x=player.x
		pending.from_y=player.y
		if send(pending) and host.state.vibration and OS.has_feature("mobile"):
			Input.vibrate_handheld(25)
	if elapsed>=span:
		if span>SWING: felled.erase(Game.key(target))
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
	var tree:bool=op.get("op","")=="clear" and game.obstacle_at(c)=="tree"
	span=Cat.TREES[Map.species(c,game.s.seed)].time if tree else SWING
	elapsed=felled.get(Game.key(c),0.0) if tree else 0.0
	hit=false

func _unhandled_input(event):
	if (busy() and not (workshop.visible and workshop.sees_map())) or frozen or not is_visible_in_tree(): return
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
			if fingers.is_empty() and not dragged and felling():
				rest()
				if c==target: return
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
			focus=hold(focus-(pos-prev)/zoom)
			align_board()

func tap(c:Vector2i):
	signs.clear_mark()
	# Con una ficha abierta, tocar fuera la cierra o abre la de otro edificio.
	if workshop.visible and workshop.page!="Colocar":
		workshop.hide()
		if game.placed_at(c)=="": return
	target=c
	var sector:=Map.sector_of(c)
	if not placement.is_empty():
		placement.x=c.x
		placement.y=c.y
		show_page("Colocar")
		return
	if walking:
		travel(c,{},"")
		return
	if not game.owns(c):
		var reason:String=game.can_buy_sector(sector)
		if reason!="": message(problem(reason))
		else: show_page("Terreno")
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
		var cost:int=game.clear_cost(c)
		if game.s.energy<cost and not (kind=="log" and game.s.axe<3):
			message("%s · Necesitas %d"%[problem("no_energy"),cost])
			return
		op.op="clear"
		var tree:Dictionary=Cat.TREES[Map.species(c,game.s.seed)]
		message("%s · %d de energía · %d s"%[tree.name,cost,tree.time] if kind=="tree" else "Despejar · %d de energía"%cost)
		travel(c,op,"mine" if kind=="rock" else ("pick" if kind=="weed" else "chop"))
	elif state=="growing":
		tracking=Game.key(c)
		until=Time.get_ticks_msec()+8000
		harvest_clock()
	elif c==Map.EXIT: travel(c,{},"")
	else:
		op.op={"":"till","tilled":"sow","dry":"water","ripe":"harvest"}[state]
		travel(c,op,{"till":"dig","sow":"sow","water":"water","harvest":"pick"}[op.op])

func draw_tile(tex,region,point,anchor):
	board.draw_texture_rect_region(tex,Rect2(point-Vector2(anchor),region.size),region)

## Lo que está en el suelo. Todo lo que se levanta vive en props.gd.
func paint():
	var s:Dictionary=game.s
	yard(game.house_rect())
	for uid in s.placed:
		if not Cat.BUILDINGS[s.placed[uid].kind].get("decor",false): yard(Game.rect_of(s.placed[uid]))
	for k in s.plots:
		draw_tile(Soil,Rect2(0,0 if s.plots[k].watered_at<0 else 32,64,32),Map.to_screen(Game.cell_of(k)),Vector2(32,16))
	for uid in s.placed:
		var b:Dictionary=s.placed[uid]
		if b.kind=="path":
			board.draw_set_transform(Map.to_screen(Vector2i(b.x,b.y)))
			Props.stamp(board,b)
			board.draw_set_transform(Vector2.ZERO)

## Terreno reservado de un edificio: ahí no se labra ni se construye.
func yard(r:Rect2i):
	var points:=Props.outline(r)
	board.draw_colored_polygon(points,Color("e8a86178"))
	points.append(points[0])
	board.draw_polyline(points,Color("bf7338aa"),1)

func goods(items:Dictionary)->String:
	var parts:=PackedStringArray()
	for key in items: parts.append("%s ×%d"%[Names.get(key,key),items[key]])
	return " · ".join(parts)

func mode(op:Dictionary,tool:String=""):
	placement=op.duplicate()
	walking=tool=="walk"
	brush="" if walking else tool
	until=0
	refresh()

func choose(crop:String):
	selected=crop
	mode({})

func rotate():
	placement.rot=posmod(placement.rot+1,2)
	show_page("Colocar")

## Empieza a colocar con la pieza ya a la vista sobre la casilla.
func start_placing(op:Dictionary,at:Vector2i):
	mode(op)
	target=at
	placement.x=at.x
	placement.y=at.y
	show_page("Colocar")
	reveal(at)

## Sube la cámara si la ficha de abajo taparía la casilla.
func reveal(c:Vector2i):
	var y:float=(board.transform*Map.to_screen(c)).y
	if y>size.y*0.6 or y<size.y*0.15:
		focus=hold(focus+Vector2(0,(y-size.y*0.4)/zoom))
		align_board()

func show_page(title:String):
	rest()
	if animation!="" or not route.is_empty() or frozen: return
	fingers.clear()
	page=title
	social.hide()
	if title!="Colocar" or workshop.page!=title: workshop.hide()
	journal.hide()
	shop.hide()
	levelup.hide()
	if title in ["Amigos","Competiciones"]:
		social.open(self,title)
		return
	if title in ["Construir","Casa","Pedidos","Acciones","Colocar","Ampliar","Edificio","Terreno"]:
		workshop.open(self,title)
		if title in ["Edificio","Terreno"]: reveal(target)
		return
	if title=="Misiones":
		journal.open(self)
		return
	if title in ["Semillas","Mercado"]:
		shop.open(self,title)
		return
