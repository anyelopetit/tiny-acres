extends Control

const Rules = preload("res://farming.gd")
const Art = preload("res://catalogs/art.gd")
const Ground = preload("res://assets/terrain/surcos.png")
const V=preload("res://catalogs/visual.gd")
const PLANTS=preload("res://assets/plants.png")
const World = preload("res://world.gd")
var world := World.new()
var BED := World.beds()
var OBSTACLE := World.STARTERS.map(func(c): return World.iso(c))
var host
var actor := preload("res://avatar.gd").new()
var face := preload("res://portrait.gd").new()
var mood_until := 0
var hud := VBoxContainer.new()
var popup := PanelContainer.new()
var hen := Sprite2D.new()
var peck_time := 0.0
var info := Label.new()
var profile: Button
var xp_bar := Label.new()
var xp_fill := ColorRect.new()

func profile_style() -> StyleBoxFlat:
	var style:=skin("a85b29")
	style.content_margin_bottom=29
	return style
var bag: Button
var bar_water: Button
var coins: Button
var power: Button
var selected := 0
var seed_button: Button
var icons := []
var woods := []
var center: Vector2
var last_second := 0
static var speed := 1
var skipped := 0.0
var message_until := 0
var crop_layer:Node2D
var walk_cycle := 0.0
var action_time := 0.0
var action := "idle"
var audio := AudioStreamPlayer.new()

func skin(c: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("8e4926" if c=="63331c" else c)
	style.set_corner_radius_all(14)
	style.set_border_width_all(3)
	style.border_width_bottom=5
	style.border_color = Color("f9b64a")
	style.shadow_color = Color("401e19")
	style.shadow_size = 4
	style.shadow_offset.y = 2
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style

func btn(parent: Node, text: String, icon: int, callback: Callable, color := "63331c") -> Button:
	var b := Button.new()
	b.text = text
	if icon>=0:
		b.icon = icons[icon]
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",42)
	b.custom_minimum_size = Vector2(70,52)
	if icon>=0:
		b.custom_minimum_size.x=62 + preload("res://assets/fonts/title.ttf").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x
	b.add_theme_font_override("font",preload("res://assets/fonts/title.ttf"))
	b.add_theme_font_size_override("font_size",27)
	b.add_theme_constant_override("outline_size",5)
	b.add_theme_color_override("font_outline_color",Color("401d12"))
	b.add_theme_color_override("font_color",Color("fff2d5"))
	b.add_theme_stylebox_override("normal",skin(color))
	b.add_theme_stylebox_override("hover",skin("90512c"))
	b.add_theme_stylebox_override("pressed",skin("3f2319"))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _ready():
	for i in range(16):
		icons.append(Art.sprite(i,true))
		woods.append(Art.sprite(i))
	add_child(audio)
	actor.look = host.state.get("look",actor.look).duplicate()
	add_child(world)
	world.setup(self)
	hen.texture = Art.SHEETS.hen[0]
	hen.hframes = 6
	hen.vframes = 4
	hen.position = world.iso(Vector2i(28,35))+Vector2(-19,23)
	world.add_child(hen)
	world.add_child(actor)
	var crops:=Node2D.new()
	world.add_child(crops)
	world.move_child(crops,0)
	crops.draw.connect(draw_beds.bind(crops))
	crop_layer=crops
	add_child(hud)
	hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hud.mouse_filter = MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",10)
	hud.add_child(top)
	var portrait := btn(top,"",-1,recenter,"56b9ca")
	portrait.custom_minimum_size=Vector2(66,66)
	portrait.clip_contents=true
	face.look=actor.look.duplicate()
	face.crop=face.CLOSE
	face.position=Vector2(1,-4)
	portrait.add_child(face)
	profile = btn(top,"Nivel 0",-1,dialog.bind("Misiones"))
	profile.custom_minimum_size.x=208
	profile.add_theme_stylebox_override("normal",profile_style())
	profile.add_theme_stylebox_override("hover",profile_style())
	profile.add_child(xp_bar)
	profile.add_child(xp_fill)
	profile.move_child(xp_fill,0)
	xp_fill.mouse_filter=MOUSE_FILTER_IGNORE
	xp_fill.position=Vector2(19,38)
	xp_fill.color=Color("22a3d8")
	xp_bar.position=Vector2(10,34)
	xp_bar.size=Vector2(188,24)
	xp_bar.mouse_filter=MOUSE_FILTER_IGNORE
	var track:=Panel.new()
	track.mouse_filter=MOUSE_FILTER_IGNORE
	track.add_theme_stylebox_override("panel",skin("176188"))
	track.position=xp_bar.position
	track.size=xp_bar.size
	profile.add_child(track)
	profile.move_child(track,0)
	xp_bar.add_theme_constant_override("outline_size",4)
	xp_bar.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	xp_bar.add_theme_font_override("font",preload("res://assets/fonts/title.ttf"))
	xp_bar.add_theme_font_size_override("font_size",20)
	top.add_spacer(false)
	if OS.is_debug_build():
		var fast := btn(top,"%dx"%speed,-1,func(): pass,"6d428e")
		fast.pressed.connect(func():
			speed = {1:10,10:100,100:1}[speed]
			skipped = 0.0
			fast.text = "%dx"%speed
		)
	coins = btn(top,"1000",0,dialog.bind("Mercado"))
	power = btn(top,"30/30",7,dialog.bind("Mochila"),"478726")
	btn(top,"Menú",-1,leave)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ribbon := skin("204539f5")
	ribbon.set_border_width_all(2)
	ribbon.shadow_size = 1
	ribbon.content_margin_top = 4
	ribbon.content_margin_bottom = 4
	info.add_theme_stylebox_override("normal",ribbon)
	info.add_theme_color_override("font_color",Color("fff2d5"))
	info.add_theme_constant_override("outline_size",2)
	info.add_theme_color_override("font_outline_color",Color("422112"))
	hud.add_child(info)
	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	hud.add_child(spacer)
	var bar := HBoxContainer.new()
	hud.add_child(bar)
	bar.add_theme_constant_override("separation",6)
	bag = btn(bar,"",6,dialog.bind("Mochila"))
	bar.add_spacer(false)
	btn(bar,"",13,dialog.bind("Mercado"))
	for i in [3,4]:
		var tool := btn(bar,"",i,tool_help.bind(i),"fff2d5")
		tool.custom_minimum_size.x=62
	seed_button = btn(bar,"Zanahoria ×99",2,cycle)
	bar_water=btn(bar,"10/10",1,refill)
	bar_water.custom_minimum_size.x=114
	bar.add_spacer(false)
	btn(bar,"",14,dialog.bind("Misiones"))
	build_button=btn(bar,"Construir",3,dialog.bind("Construir"),"417b31")
	add_child(popup)
	popup.add_theme_stylebox_override("panel",skin("542d1b"))
	popup.hide()
	resized.connect(layout)
	layout()
	update_hud()

func layout():
	center = (size/2).round()
	world.align()
	hud.offset_left=16
	hud.offset_top=12
	hud.offset_right=-16
	hud.offset_bottom=-12
	popup.position = (size-popup.size)/2
	queue_redraw()

func leave():
	host.home()
	host.menu.show()
	queue_free()

func cycle():
	selected = (selected+1)%[1,2,3,3,4,4,5,5,5,5,5][host.state.level]
	update_hud()

func hint(text: String):
	info.text=text
	message_until=Time.get_ticks_msec()+2600

func tool_help(id:int):
	hint("Toca un árbol a la izquierda para talar" if id==3 else "Toca una roca para extraer piedra")

func refill():
	if host.state.farm.water==10:
		hint("Regadera llena · Toca un brote para regar")
	else:
		commit("refill",0)

func commit(op: String, id: int):
	var s: Dictionary = host.state
	var n := Rules.apply(s,op,id,int(Time.get_unix_time_from_system()),s.revision)
	if n.is_empty():
		hint("Revisa tus recursos y el objetivo de la misión")
		return
	if not host.disk.save(n):
		hint("No se guardó el cambio")
		return
	host.state=n
	var mood: String = {"claim":"orgullo","finish":"sorpresa","open_coop":"sorpresa","open_mill":"sorpresa","open_oven":"sorpresa","open_stall":"sorpresa","land":"sorpresa","deliver":"felicidad","special":"felicidad","fair":"felicidad","offer":"felicidad","clear":"concentracion","sell":"risa"}.get(op,"")
	if mood:
		face.feel(mood)
		mood_until=Time.get_ticks_msec()+2600
	if op=="claim":
		selected=[0,1,2,2,3,3,4,4,4,4,4][n.level]
	if op in ["stall","open_stall","claim","oven","open_oven","mill","open_mill","coop","open_coop","feed","collect","clear","place0","place1","place2","place3","recover","land","gather","finish"]:
		world.refresh()
	action = {"clear":"chop" if id<2 else "mine","water":"water","pick":"pick","claim":"wave"}.get(op,"sow" if op.begins_with("sow") else "idle")
	action_time=0
	audio.stream = preload("res://assets/audio/water.wav") if op=="water" else preload("res://assets/audio/hoe.wav") if op=="clear" else preload("res://assets/audio/tap.wav")
	audio.play()
	message_until=0
	update_hud()

func update_hud():
	var s: Dictionary = host.state.duplicate(true)
	Rules.regen(s,Time.get_unix_time_from_system())
	var f: Dictionary = s.farm
	build_button.visible=s.level>=2
	profile.text="Nivel %d"%s.level
	var threshold:int=[10,35,80,155,270,440,680,1010,1450,2050,2050][s.level]
	xp_fill.size=Vector2(170*minf(1,float(s.xp)/threshold),16)
	xp_bar.text="XP  %d/%d"%[s.xp,threshold] if s.level<10 else "XP %d · MÁX"%s.xp
	coins.text=str(int(s.coins))
	power.text="%d/%d"%[s.energy,30+s.level*3]
	bag.tooltip_text="Mochila"
	bar_water.text="%d/10"%f.water
	seed_button.text="%s ×%d"%[Rules.CROPS[selected],f.seeds[selected]]
	if Time.get_ticks_msec()>mood_until:
		face.feel("cansancio" if s.energy<3 else "tranquila")
	if Time.get_ticks_msec()>message_until:
		info.text=objective()
	crop_layer.queue_redraw()


func objective() -> String:
	var s: Dictionary = host.state
	var f: Dictionary = s.farm
	if Rules.eligible(s):
		return "¡Objetivo cumplido! Abre Misiones para reclamar"
	if s.level==0:
		if f.stock[0]+f.sold>=3:
			return "Vende tus rábanos en el mercado"
		return "Toca los brotes para regar · Recoge los rábanos maduros"
	if s.level==1:
		return "Zanahorias %d/5   ·   Árboles %d/2   ·   Rocas %d/2"%[f.carrots,int(f.cleared[0])+int(f.cleared[1]),int(f.cleared[2])+int(f.cleared[3])]
	if s.level==2:
		return "Construir · Mejora la casa y entrega un pedido · %d/60 XP"%s.xp
	if s.level==3:
		return "Terreno %d/1 · Hacha %d/2 · Cercas %d/3 · %d/130 XP"%[f.lots.size()-4,f.axe,Rules.fences(f),s.xp]
	if s.level==4:
		return "Casa C2 · Gallinero · Huevos %d/2 · %d/235 XP"%[f.laid,s.xp]
	if s.level==5:
		return "Pico %d/2 · Terrenos %d/2 · Pedidos %d/3 · %d/395 XP"%[f.pickaxe,f.lots.size()-4,f.new_orders,s.xp]
	if s.level==6:
		return "Casa %d/3 · Molino %d/1 · Harina %d/3 · %d/620 XP"%[f.house,f.mill,f.milled,s.xp]
	if s.level==7:
		var logs:=Rules.LOGS.filter(func(id): return id in f.removed)
		return "Hacha %d/3 · Troncos %d/2 · Terrenos %d/3 · %d/935 XP"%[f.axe,logs.size(),f.lots.size()-4,s.xp]
	if s.level==8:
		return "C%d · Horno %d/1 · Panes %d/4 · %d/1355 XP"%[f.house,f.oven,mini(4,f.baked),s.xp]
	if s.level==9:
		return "Sectores %d/4 · Entregas %d/3 · %d/1930 XP"%[f.lots.size()-4,f.special,s.xp]
	if f.trophy:
		return "¡Trofeo de la cosecha! · Nivel máximo"
	return "Casa C%d · Puesto %d/1 · Cesta en Misiones"%[f.house,f.stall]

func trade(op: String, id: int):
	commit(op,id)
	dialog("Mercado")

func dialog(title: String):
	world.touches.clear()
	current_page=title
	next_refresh=int(Time.get_unix_time_from_system())+1
	for child in popup.get_children():
		popup.remove_child(child)
		child.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",4 if title=="Mercado" else 10)
	popup.add_child(box)
	var s: Dictionary = host.state
	var f: Dictionary = s.farm
	var heading := Label.new()
	heading.text=title
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font",preload("res://assets/fonts/title.ttf"))
	heading.add_theme_font_size_override("font_size",40)
	box.add_child(heading)
	if title=="Puesto":
		stall_view(box)
	elif title=="Horno":
		oven_view(box)
	elif title=="Feria de práctica":
		var now:=maxi(f.last,int(Time.get_unix_time_from_system()))
		var count:int=f.fair if f.week==int((now+259200)/604800) else 0
		line(box,"Semana local · %d/10 entregas · %d puntos"%[count,count*100])
		line(box,"Reinicia el lunes UTC. No se publican resultados.")
		if count<10:
			var submit:=btn(box,"Entregar 1 tomate · 100 puntos",13,do_build.bind("fair",count,title))
			submit.disabled=f.stock[4]<1
		else:
			line(box,"¡Completaste la feria de esta semana!")
	elif title=="Molino":
		mill_view(box)
	elif title=="Gallinero":
		coop_view(box)
	elif title in ["Terrenos","Parcela"]:
		heading.hide()
		land_view(box,title=="Terrenos")
	elif title=="Comprar terreno":
		var price:int=(f.lots.size()-3)*100
		line(box,"Sector %d · 64 casillas · 4 árboles y 3 rocas"%(current_lot+1))
		var buy:=btn(box,"Comprar por %d monedas"%price,0,do_build.bind("land",current_lot,"Terrenos"))
		buy.disabled=s.coins<price
		btn(box,"Volver",-1,dialog.bind("Terrenos"))
	elif title=="Construir":
		workshop_view(box)
	elif title=="Pedidos":
		orders_view(box)
	elif title=="Mercado":
		for i in range(7 if s.level>=6 else 6 if s.level>=4 else 5):
			if i<3 and i>s.level:
				continue
			var row := HBoxContainer.new()
			box.add_child(row)
			var subject: String = ["Semilla de rábano","Semilla de zanahoria","Semilla de trigo","Madera","Piedra","Semilla de maíz","Semilla de tomate"][i]
			var buy := btn(row,"%s  ·  Comprar por %d"%[subject,Rules.BUY[i]],8+i if i<4 else 4,trade.bind("buy",i))
			buy.disabled = s.coins<Rules.BUY[i]
			if i>=5:
				buy.icon=produce(i-2)
			if i<3 or i>=5:
				i=i-2 if i>=5 else i
				var sell := btn(row,"Vender %d por %d"%[f.stock[i],f.stock[i]*Rules.SELL[i]],0,trade.bind("sell",i),"467637")
				sell.disabled=f.stock[i]==0
	else:
		var details := Label.new()
		details.text="Madera %d   ·   Piedra %d   ·   Agua %d/10"%[f.wood,f.stone,f.water]
		if title=="Misiones":
			details.text=["Riega, recoge y vende 3 rábanos.\nVendidos %d/3 · Premio 15 monedas y 7 XP"%f.sold,"Compra semillas y recoge 5 zanahorias.\nTala los dos árboles y pica las dos rocas a la izquierda.\nPremio 25 monedas y 15 XP","Mejora la casa a C1 y completa un pedido.\nCasa %d/1 · Pedidos %d/1 · XP %d/60\nPremio 35 monedas y 20 XP"%[f.house,f.orders,s.xp],"Compra un terreno, fabrica el hacha II y coloca 3 cercas.\n"+objective()+"\nPremio 50 monedas y 25 XP","Completa C2 y construye el gallinero.\nUsa un maíz y recoge dos huevos.\n"+objective()+"\nPremio 35 XP y 75 monedas","Fabrica el pico II y compra un segundo terreno.\nEntrega tres pedidos desde el nivel 5.\n"+objective()+"\nPremio 45 XP y 100 monedas","Completa C3 y construye el molino. Muele 9 trigos en 3 tandas.\n"+objective()+"\nPremio 60 XP y 140 monedas","Mejora el hacha y corta los dos troncos detrás de la casa.\n"+objective()+"\nPremio 75 XP y 180 monedas","Completa C4 y produce cuatro panes en el horno.\n"+objective()+"\nPremio 95 XP y 240 monedas","Compra el cuarto sector adicional y completa tres entregas.\n"+objective()+"\nCada entrega usa 2 panes, 2 tomates y 2 huevos.\nPremio de nivel 120 XP y 300 monedas","¡Trofeo de la cosecha obtenido!\nPuedes seguir produciendo y vendiendo." if f.trophy else "Completa C5 y abre el puesto desde Construir.\nCesta · Pan %d/5 · Tomate %d/5 · Maíz %d/5\nPremio · Trofeo y 500 monedas"%[f.bread,f.stock[4],f.stock[3]]][s.level]
		else:
			details.text+=" · Huevos %d · Harina %d · Pan %d"%[f.eggs,f.flour,f.bread]
			for i in range(5):
				details.text+="\n%s · %d semillas · %d cosechados"%[Rules.CROPS[i],f.seeds[i],f.stock[i]]
		box.add_child(details)
		if title=="Misiones" and s.level==9 and f.special<3:
			line(box,"Pan %d · Tomate %d · Huevos %d"%[f.bread,f.stock[4],f.eggs])
			var special:=btn(box,"Entregar · %d monedas y 10 XP"%Rules.SPECIAL_PRICE,13,do_build.bind("special",int(f.special),"Misiones"))
			special.icon=Art.badge(11)
			special.disabled=f.bread<2 or f.stock[4]<2 or f.eggs<2
		if title=="Misiones" and Rules.eligible(s):
			var reward:=btn(box,"Entregar cesta" if s.level==10 else "Reclamar",0,claim,"417b31")
			reward.icon=Art.badge(11 if s.level==10 else 10)
	if title not in ["Terrenos","Parcela"]:
		btn(box,"Cerrar",-1,popup.hide)
	popup.show()
	popup.reset_size()
	popup.set_deferred("position",(size-popup.get_combined_minimum_size())/2)
	layout()

func _process(delta):
	hen.visible = bool(host.state.farm.coop)
	if hen.visible:
		peck_time = 0.0 if host.state.reduced else fmod(peck_time+delta,6.0)
		var step := int(peck_time*6)
		var facing := 0 if step<18 else 12
		hen.frame = facing + mini(step%18,6)
	if not world.walk(delta):
		action_time+=delta
		if action_time>=0.7:
			action="idle"
		var facing := 4 if action in ["chop","mine"] else 1
		actor.pose(action,actor.direction if action=="idle" else facing,0 if action=="idle" and host.state.reduced else action_time/(2.0 if action=="idle" else 0.7))
	if speed>1:
		skipped+=delta*(speed-1)
		if skipped>=speed/10.0:
			Rules.skip(host.state.farm,int(skipped))
			skipped-=int(skipped)
			update_hud()
	var now := int(Time.get_unix_time_from_system())
	if last_second!=now:
		last_second=now
		if host.state.farm.finish and host.state.farm.finish<=now:
			commit("finish",0)
		if host.state.farm.coop_ready and host.state.farm.coop_ready<=now:
			commit("open_coop",0)
		if host.state.farm.stall_ready and host.state.farm.stall_ready<=now:
			commit("open_stall",0)
		if host.state.farm.oven_ready and host.state.farm.oven_ready<=now:
			commit("open_oven",0)
		if host.state.farm.mill_ready and host.state.farm.mill_ready<=now:
			commit("open_mill",0)
		if popup.visible and current_page in ["Construir","Pedidos","Gallinero","Molino","Horno","Puesto"] and now>=next_refresh:
			dialog(current_page)
		update_hud()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(world):
		world.touches.clear()

func recenter():
	world.focus=actor.position
	world.zoom=1.0
	world.align()

func _gui_input(event):
	if popup.visible:
		if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
			popup.hide()
		return
	world.gesture(event)

func tap_world(p:Vector2):
	var f: Dictionary=host.state.farm
	for i in range(Rules.MAX_BEDS[host.state.level]):
		var bed: Array=f.beds[i]
		if absf(p.x-BED[i].x)+absf(p.y+6-BED[i].y)*2<=35:
			if not world.route(World.cell(BED[i]),true):
				hint("No hay camino hasta el cultivo")
				return
			actor.direction=1
			if bed[0]<0:
				if f.seeds[selected]>0:
					commit("sow%d"%selected,i)
				else:
					hint("Compra semillas en el mercado")
			elif bed[1]==0:
				if f.water>0:
					commit("water",i)
				else:
					hint("Toca la regadera para recargar")
			elif bed[1]<=Time.get_unix_time_from_system():
				commit("pick",i)
			else:
				hint("Cosecha en %d s"%ceili(bed[1]-Time.get_unix_time_from_system()))
			return
	for i in range(4):
		if not f.cleared[i] and p.distance_to(OBSTACLE[i]-Vector2(0,24 if i<2 else 6))<34:
			if not world.route(World.STARTERS[i],true):
				hint("No hay acceso")
				return
			actor.direction=4
			commit("clear",i)
			return
	if (f.stall or f.stall_ready) and (Rules.STALL.has_point(World.cell(p)) or p.distance_to(World.iso(Rules.STALL.get_center())-Vector2(0,36))<43):
		dialog("Puesto")
		return
	if (f.oven or f.oven_ready) and (Rules.OVEN.has_point(World.cell(p)) or p.distance_to(World.iso(Rules.OVEN.get_center())-Vector2(0,31))<40):
		dialog("Horno")
		return
	if (f.mill or f.mill_ready) and (Rules.MILL.has_point(World.cell(p)) or p.distance_to(World.iso(Rules.MILL.get_center())-Vector2(0,50))<60):
		dialog("Molino")
		return
	for log_id in Rules.LOGS:
		if log_id not in f.removed and p.distance_to(World.iso(World.point(log_id))-Vector2(0,17))<25:
			if f.axe<3:
				hint("Necesitas el hacha III del nivel 7")
			elif world.route(World.point(log_id),true):
				commit("gather",log_id)
			return
	if (f.coop or f.coop_ready) and (World.COOP.has_point(World.cell(p)) or p.distance_to(World.iso(Vector2i(28,35))-Vector2(0,40))<52):
		dialog("Gallinero")
		return
	if p.distance_to(Vector2(0,-90))<58:
		world.route(World.START)
		refill()
		return
	var c:=World.cell(p)
	if not world.grid.is_in_boundsv(c):
		return
	var id:=World.index(c)
	if Rules.sector(id) not in f.lots:
		if host.state.level>=3 and Rules.adjacent(f.lots,Rules.sector(id)):
			open_sector(Rules.sector(id))
		else:
			hint("Terreno sin adquirir")
		return
	if Rules.feature(f,id) and world.route(c,true):
		commit("gather",id)
	elif not world.route(c):
		hint("No hay camino libre")

func claim():
	commit("claim",int(host.state.level))
	popup.hide()

func _draw():
	if size.x<1 or size.y<1:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("48b5da"))
	for i in range(220):
		var p:=Vector2(posmod(i*239-int(world.focus.x),int(size.x)),posmod(i*131-int(world.focus.y),int(size.y)))
		draw_rect(Rect2(p,Vector2(6+i%14,2)),Color("b4efff66"))

func draw_beds(layer:Node2D):
	var f:Dictionary=host.state.farm
	var now:=int(Time.get_unix_time_from_system())
	for i in range(Rules.MAX_BEDS[host.state.level]):
		var p: Vector2=BED[i]
		var bed: Array=f.beds[i]
		var kind := int(bed[0])
		if kind<0:
			if world.zoom<0.9:
				layer.draw_rect(Rect2(p-Vector2(5,1),Vector2(10,2)),Color("fff2d5bc"))
				layer.draw_rect(Rect2(p-Vector2(1,5),Vector2(2,10)),Color("fff2d5bc"))
				continue
			layer.draw_dashed_line(p-Vector2(32,0),p-Vector2(0,16),Color("fff3bc"),2,5)
			layer.draw_dashed_line(p-Vector2(0,16),p+Vector2(32,0),Color("fff3bc"),2,5)
			layer.draw_string(theme.default_font if theme else get_theme_default_font(),p+Vector2(-6,4),"+",0,-1,22,Color("fff3bc"))
			continue
		layer.draw_texture_rect_region(Ground,Rect2(p-Vector2(32,16),Vector2(64,32)),Rect2(0,0 if bed[1]==0 else 32,64,32))
		var stage:=V.stage(bed[1],Rules.TIME[kind],now)
		layer.draw_texture_rect_region(PLANTS,Rect2(p-Vector2(V.PLANT),Vector2(32,32)),V.region(kind*6+stage,32,6))
		if bed[1]>now and world.zoom>=1.35:
			var seconds:=int(bed[1])-now
			var label:="%ds"%seconds if seconds<60 else "%dm"%ceili(seconds/60.0)
			layer.draw_string(get_theme_default_font(),p+Vector2(-16,11),label,HORIZONTAL_ALIGNMENT_CENTER,32,12,Color.WHITE)
	world.draw_production(layer,f,now)

var current_page := ""
var next_refresh := 0
var current_lot := 27
var selection := 0
var chosen := -1
var build_button:Button


func line(box:Control, text:String):
	var label:=Label.new()
	label.text=text
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",19)
	box.add_child(label)

func do_build(op:String,id:int,page:String):
	commit(op,id)
	dialog(page)

func open_sector(id:int):
	current_lot=id
	chosen=-1
	dialog("Parcela" if id in host.state.farm.lots else "Comprar terreno")

func choose_cell(cell:int):
	chosen=cell
	dialog("Parcela")

func rotate_item():
	selection=(selection+1)%4
	dialog("Parcela")

func grid_button(grid:GridContainer, text:String, color:String, callback:Callable) -> Button:
	var b:=Button.new()
	b.custom_minimum_size=Vector2(48,46)
	b.text=text
	b.add_theme_font_size_override("font_size",18)
	var tile:=skin(color)
	tile.set_corner_radius_all(4)
	tile.set_border_width_all(1)
	tile.content_margin_left=0
	tile.content_margin_right=0
	tile.shadow_size=0
	b.add_theme_stylebox_override("normal",tile)
	b.add_theme_stylebox_override("disabled",tile)
	b.add_theme_stylebox_override("hover",skin("966328"))
	b.pressed.connect(callback)
	grid.add_child(b)
	return b

func land_view(box:VBoxContainer, overview:bool):
	var f:Dictionary=host.state.farm
	var row:=HBoxContainer.new()
	box.add_child(row)
	var grid:=GridContainer.new()
	grid.columns=8
	grid.add_theme_constant_override("h_separation",1)
	grid.add_theme_constant_override("v_separation",1)
	row.add_child(grid)
	for local in range(64):
		if overview:
			var own:bool=local in f.lots
			var buy:bool=Rules.adjacent(f.lots,local) and host.state.level>=3
			var b:=grid_button(grid,str(local+1) if own else "+" if buy else "·","327442" if own else "af7323" if buy else "523729",open_sector.bind(local))
			b.disabled=not own and not buy
			continue
		var cell:=(current_lot>>3)*512+(current_lot%8)*8+(local>>3)*64+local%8
		var piece:=int(f.placed.get(str(cell),-1))
		var feature:=Rules.feature(f,cell)
		var reserved:=piece<0 and not feature and Rules.occupied(f,cell)
		var b:=grid_button(grid,"" if piece>=0 or feature else "·" if reserved else "+","bd7218" if cell==chosen else "68523a" if reserved else "62913a",choose_cell.bind(cell))
		b.disabled=reserved
		if feature or piece>=0:
			b.icon=woods[[0,0,8,9][feature]] if feature else decor(piece)
			b.expand_icon=true
	var side:=VBoxContainer.new()
	side.alignment=BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation",10)
	row.add_child(side)
	if overview:
		line(side,"Mapa 64 × 64\nCada sector tiene 8 × 8 casillas.\nVerde · Tu propiedad\nDorado · Ampliación")
		line(side,"Siguiente terreno · %d monedas"%((f.lots.size()-3)*100) if host.state.level>=3 else "Compra desde nivel 3")
		btn(side,"Volver",-1,dialog.bind("Construir"))
	else:
		line(side,"Terreno %d · %d cercas"%[current_lot+1,Rules.fences(f)])
		btn(side,Rules.OBJECTS[selection]+"  ›",-1,rotate_item)
		line(side,"Guardados %d · Precio %d"%[f.stash[selection],Rules.PRICES[selection]])
		if chosen>=0:
			var op:="place%d"%selection
			var title:String="Colocar "+Rules.OBJECTS[selection].to_lower()
			if str(chosen) in f.placed:
				op="recover"
				title="Guardar en baúl"
			elif Rules.feature(f,chosen):
				op="gather"
				title=["","Talar","Picar","Tronco · Hacha III"][Rules.feature(f,chosen)]
			var button:=btn(side,title,-1,do_build.bind(op,chosen,"Parcela"),"417b31")
			button.disabled=Rules.apply(host.state,op,chosen,int(Time.get_unix_time_from_system()),host.state.revision).is_empty()
			if button.disabled:
				line(side,"Revisa espacio y recursos")
		else:
			line(side,"Elige una casilla libre")
		btn(side,"Mapa",-1,dialog.bind("Terrenos"))
	btn(side,"Cerrar",-1,popup.hide)

func decor(piece:int)->Texture2D:
	var sheet:=AtlasTexture.new()
	sheet.atlas=preload("res://assets/decorations/garden.png")
	sheet.region=Rect2(piece*48,0,48,48)
	return sheet

func workshop_view(box:VBoxContainer):
	var s:Dictionary=host.state
	var f:Dictionary=s.farm
	line(box,"Casa C%d   ·   Madera %d   ·   Piedra %d   ·   Hacha %s"%[f.house,f.wood,f.stone,["","I","II","III"][f.axe]])
	if f.finish:
		line(box,"En obras · %d s restantes"%maxi(0,f.finish-int(Time.get_unix_time_from_system())))
	elif not f.coop_ready and not f.mill_ready and not f.oven_ready and f.house<5 and s.level>=2+2*f.house:
		var cost:Array=Rules.COSTS[f.house]
		var b:=btn(box,"Mejorar a C%d · %d oro, %d madera, %d piedra"%[f.house+1,cost[0],cost[1],cost[2]],11,do_build.bind("build",int(f.house),"Construir"),"417b31")
		b.icon=Art.building_icon(f.house+1)
		b.disabled=s.coins<cost[0] or f.wood<cost[1] or f.stone<cost[2]
		line(box,"Duración · %d min"%(cost[3]/60))
	if f.house>=2:
		var row:=HBoxContainer.new()
		box.add_child(row)
		btn(row,"Gallinero",11,dialog.bind("Gallinero")).icon=Art.building_icon(6)
		if f.house>=3:
			btn(row,"Molino",11,dialog.bind("Molino")).icon=Art.building_icon(7)
		if f.house>=4:
			btn(row,"Horno",11,dialog.bind("Horno")).icon=Art.building_icon(8)
			if f.house==5:
				btn(row,"Puesto",13,dialog.bind("Puesto")).icon=Art.building_icon(9)
			btn(box,"Feria de práctica",13,dialog.bind("Feria de práctica")).icon=Art.badge(5)
	if s.level>=7 and f.axe==2:
		var upgrade:=btn(box,"Hacha III · 160 oro y 10 piedras",3,do_build.bind("axe3",0,"Construir"))
		upgrade.disabled=s.coins<160 or f.stone<10
	if s.level>=5 and f.pickaxe==1:
		var pick:=btn(box,"Pico II · 80 oro y 8 maderas",4,do_build.bind("pickaxe",0,"Construir"))
		pick.disabled=s.coins<80 or f.wood<8
	if s.level>=3 and f.axe==1:
		var axe:=btn(box,"Hacha II · 40 oro y 4 piedras",3,do_build.bind("axe",0,"Construir"))
		axe.disabled=s.coins<40 or f.stone<4
	if f.house>=1:
		btn(box,"Terrenos y decoración",11,dialog.bind("Terrenos"))
	btn(box,"Pedidos",13,dialog.bind("Pedidos")).icon=Art.badge(11)

func orders_view(box:VBoxContainer):
	var f:Dictionary=host.state.farm
	for i in range(3):
		var recipe:=Rules.order(f,i)
		var parts:=PackedStringArray()
		var ready:=true
		for j in range(3):
			if recipe[j]>0:
				parts.append("%s %d/%d"%[Rules.CROPS[j],f.stock[j],recipe[j]])
				ready=ready and f.stock[j]>=recipe[j]
		var wait:=maxi(0,int(f.cooldown[i])-int(Time.get_unix_time_from_system()))
		line(box,"   ".join(parts))
		var offer:=btn(box,"Disponible en %d s"%wait if wait else "Entregar · %d monedas y 10 XP"%Rules.price(recipe),0,do_build.bind("deliver",i,"Pedidos"),"417b31")
		offer.disabled=wait>0 or not ready

func produce(kind:int)->Texture2D:
	if kind==3:
		return Art.badge(6)
	var sprite:=AtlasTexture.new()
	sprite.atlas=PLANTS
	sprite.region=Rect2(160,kind*32,32,32)
	return sprite



func coop_view(box:VBoxContainer):
	var s:Dictionary=host.state
	var f:Dictionary=s.farm
	var now:=int(Time.get_unix_time_from_system())
	line(box,"Maíz %d   ·   Huevos %d   ·   Madera %d   ·   Piedra %d"%[f.stock[3],f.eggs,f.wood,f.stone])
	if f.coop_ready:
		line(box,"Construcción · %d s restantes"%maxi(0,f.coop_ready-now))
	elif not f.coop:
		line(box,"Solar 4 × 4 al oeste · Una gallina · 3 min")
		var build:=btn(box,"Construir · 120 oro, 12 maderas y 4 piedras",11,do_build.bind("coop",0,"Gallinero"))
		build.disabled=f.finish!=0 or s.coins<120 or f.wood<12 or f.stone<4
	else:
		if not f.batch:
			var feed:=btn(box,"Alimentar · 1 maíz → 2 huevos en 30 min",10,do_build.bind("feed",0,"Gallinero"),"417b31")
			feed.disabled=f.stock[3]<1
		elif f.batch>now:
			line(box,"Produciendo · %d min %02d s"%[int(f.batch-now)/60,int(f.batch-now)%60])
		else:
			btn(box,"Recoger 2 huevos · 4 XP",0,do_build.bind("collect",0,"Gallinero"),"417b31")
		if f.eggs:
			btn(box,"Vender %d huevos por %d monedas"%[f.eggs,f.eggs*36],0,do_build.bind("sell_eggs",0,"Gallinero"))

func mill_view(box:VBoxContainer):
	var s:Dictionary=host.state
	var f:Dictionary=s.farm
	var now:=int(Time.get_unix_time_from_system())
	line(box,"Trigo %d · Harina %d · Madera %d · Piedra %d"%[f.stock[2],f.flour,f.wood,f.stone])
	if f.mill_ready:
		line(box,"Construcción · %d s restantes"%maxi(0,f.mill_ready-now))
	elif not f.mill:
		line(box,"Solar 5 × 5 al este · 10 min")
		for key in f.placed:
			if Rules.MILL.has_point(World.point(int(key))):
				line(box,"Guarda la decoración del solar en el baúl.")
				return
		var build:=btn(box,"Construir · 350 oro, 20 maderas y 12 piedras",11,do_build.bind("mill",0,"Molino"))
		build.disabled=f.finish!=0 or f.coop_ready!=0 or s.coins<350 or f.wood<20 or f.stone<12
	else:
		if not f.grind:
			var grind:=btn(box,"Moler 3 trigos · 1 harina en 10 min",10,do_build.bind("grind",0,"Molino"),"417b31")
			grind.disabled=f.stock[2]<3
		elif f.grind>now:
			line(box,"Moliendo · %d min %02d s"%[int(f.grind-now)/60,int(f.grind-now)%60])
		else:
			btn(box,"Recoger harina · 5 XP",0,do_build.bind("flour",0,"Molino"),"417b31")
		if f.flour:
			btn(box,"Vender harina por %d monedas"%(f.flour*80),0,do_build.bind("sell_flour",0,"Molino"))

func oven_view(box:VBoxContainer):
	var s:Dictionary=host.state
	var f:Dictionary=s.farm
	var now:=int(Time.get_unix_time_from_system())
	line(box,"Harina %d · Huevos %d · Pan %d · Producidos %d/4"%[f.flour,f.eggs,f.bread,f.baked])
	if f.oven_ready:
		line(box,"Construcción · %d s restantes"%maxi(0,f.oven_ready-now))
	elif not f.oven:
		for key in f.placed:
			if Rules.OVEN.has_point(World.point(int(key))):
				line(box,"Guarda la decoración del solar noroeste en el baúl.")
				return
		line(box,"Solar 4 × 4 al noroeste · 20 min")
		var build:=btn(box,"Construir · 650 oro, 25 maderas y 15 piedras",11,do_build.bind("oven",0,"Horno"))
		build.disabled=s.coins<650 or f.wood<25 or f.stone<15
	else:
		if not f.bake:
			var bake:=btn(box,"Hornear · 1 harina y 1 huevo en 20 min",10,do_build.bind("bake",0,"Horno"))
			bake.disabled=not f.flour or not f.eggs
		elif f.bake>now:
			line(box,"Horneando · %d s restantes"%(f.bake-now))
		else:
			btn(box,"Recoger pan · 8 XP",0,do_build.bind("bread",0,"Horno"))
		if f.bread:
			btn(box,"Vender pan por %d monedas"%(f.bread*155),0,do_build.bind("sell_bread",0,"Horno"))

func stall_view(box:VBoxContainer):
	var s:Dictionary=host.state
	var f:Dictionary=s.farm
	var now:=int(Time.get_unix_time_from_system())
	if f.stall_ready:
		line(box,"Construcción · %d s restantes"%maxi(0,f.stall_ready-now))
	elif not f.stall:
		line(box,"Solar 3 × 3 · 30 min · Madera %d · Piedra %d"%[f.wood,f.stone])
		var build:=btn(box,"Construir · 900 oro, 30 maderas y 20 piedras",11,do_build.bind("stall",0,"Puesto"))
		build.disabled=s.coins<900 or f.wood<30 or f.stone<20
	else:
		line(box,"Elige una venta adicional cada 15 minutos.")
		if f.offer_ready>now:
			line(box,"Siguiente oferta en %d s"%(f.offer_ready-now))
		else:
			for i in [3,4]:
				var sale:=btn(box,"%s ×2 · %d monedas y 10 XP"%[Rules.CROPS[i],ceili(Rules.SELL[i]*2*1.2)],13,do_build.bind("offer",i,"Puesto"))
				sale.icon=produce(i)
				sale.disabled=f.stock[i]<2
		var prize:=btn(box,"Ver trofeo" if f.trophy else "Preparar cesta",0,dialog.bind("Misiones"))
		prize.icon=Art.badge(5 if f.trophy else 11)
