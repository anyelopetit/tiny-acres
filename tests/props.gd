extends SceneTree
## Perspectiva y fichas: ningún edificio invade casillas ajenas, el orden es correcto, las cercas se unen
## y cada construcción abre su ficha. Con ventana guarda capturas en build/vista-*.png.
const Game=preload("res://core/game.gd")
const Props=preload("res://props.gd")
const Map=Game.Map
const Cat=Game.Cat
const V=Props.V
var main

func _initialize():
	run.call_deferred()

func shot(id:String):
	if DisplayServer.get_name()=="headless": return
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/vista-%s-%d.png"%[id,root.size.x])

func press(view,text:String):
	for b in view.workshop.stage.get_children():
		if b is Button and b.text.begins_with(text) and not b.disabled:
			b.pressed.emit()
			return
	assert(false,text)

func has(view,text:String)->bool:
	return view.workshop.stage.get_children().any(func(c): return (c is Button or c is Label) and c.text.contains(text))

## Parte de cada casilla ajena que tapa el dibujo de un edificio.
func covering():
	var sheet:Image=Props.HOUSES.get_image()
	if sheet.is_compressed(): sheet.decompress()
	for model in 10:
		var size:Vector2i=Cat.HOUSE[model].size if model<6 else Cat.BUILDINGS[Props.MODELS[model-6]].size
		var area:=Map.house_rect(size)
		var base:=Props.middle(area)+Props.seat(model,size)
		var frame:=Rect2i(V.region(model,224,5))
		var hidden:={}
		var top:=224
		for y in 224:
			for x in 224:
				if sheet.get_pixelv(frame.position+Vector2i(x,y)).a>0:
					top=mini(top,y)
					var c:=Map.from_screen(base+Vector2(x,y)-Vector2(V.BASE))
					if not area.has_point(c): hidden[c]=hidden.get(c,0)+1
		var worst:int=hidden.values().max() if not hidden.is_empty() else 0
		assert(worst<=1024*0.37,"modelo %d tapa %d de 1024"%[model,worst])
		assert(absi(V.BASE.y+1-top-V.HEIGHTS[model])<=2,"alto del modelo %d: %d"%[model,V.BASE.y+1-top])

## Una casilla está delante si queda pasado el borde sur o este del terreno.
func order():
	for size in [Vector2i(3,3),Vector2i(5,4),Vector2i(5,5),Vector2i(7,5),Vector2i(7,6),Vector2i(4,4),Vector2i(2,1),Vector2i(1,2)]:
		var r:=Rect2i(Vector2i(20,20),size)
		var y:=Props.middle(r).y-Props.BEHIND.y
		for c in Game._cells(r.grow(1)):
			if r.has_point(c): continue
			var front:bool=c.x>=r.end.x or c.y>=r.end.y
			var back:bool=c.x<r.position.x or c.y<r.position.y
			if front and not back: assert(Map.to_screen(c).y>=y,"delante %s %s"%[size,c])
			elif back and not front and size!=Vector2i(7,5): assert(Map.to_screen(c).y<=y+Props.BEHIND.y,"detrás %s %s"%[size,c])

func open(state:Dictionary):
	assert(main.campaign_save.write(state)==OK)
	main.open_campaign()
	await process_frame
	return main.get_child(-1)

func farm(stage:int)->Dictionary:
	var g=Game.create(5,int(Time.get_unix_time_from_system()))
	g.s.level=10
	g.s.house=stage
	g.s.coins=500
	for c in Game._cells(Rect2i(24,24,16,16)):
		if g.obstacle_at(c)!="" and not (c.x<26 or c.y<26): g._remove_obstacle(c)
	return g.s

func run():
	covering()
	order()
	main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://test_props_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.state.reduced=true
	# La partida de las capturas: C1, tierra detrás de la casa y cercas sueltas.
	var s:=farm(1)
	s.plots["29,30"]={"crop":"","watered_at":-1}
	s.plots["34,33"]={"crop":"corn","watered_at":1}
	var spots:=[Vector2i(33,28),Vector2i(34,28),Vector2i(35,28),Vector2i(35,29),Vector2i(35,30),Vector2i(38,33)]
	for c in spots:
		s.placed[str(s.next_uid)]={"kind":"fence","x":c.x,"y":c.y,"rot":0}
		s.next_uid+=1
	s.placed["b"]={"kind":"bench","x":36,"y":33,"rot":1}
	var before:=s.duplicate(true)
	var view=await open(s)
	for k in ["plots","placed","house"]: assert(view.game.s[k]==before[k],"la partida no cambia: "+k)
	assert(Props.links(view.game,spots[0])==1 and Props.links(view.game,spots[2])==6 and Props.links(view.game,spots[5])==0)
	# Detrás de la casa se aclara; delante, no.
	view.player=Vector2i(30,29)
	view.actor.position=Map.to_screen(view.player)
	await process_frame
	await process_frame
	var house=view.props.pieces["house"]
	assert(house.position.y>view.actor.position.y)
	await shot("detras")
	view.actor.position=Map.to_screen(Map.EXIT)
	await process_frame
	await process_frame
	assert(house.modulate.a==1.0 and house.position.y<view.actor.position.y)
	# Ficha de la cerca unida, de la suelta y del banco.
	view.tap(spots[1])
	assert(has(view,"Unida con 2 cercas") and not has(view,"Girar") and has(view,"Poner otra"))
	await shot("cerca")
	view.tap(spots[5])
	press(view,"Girar")
	assert(view.game.s.placed[view.game.placed_at(spots[5])].rot==1 and view.workshop.visible)
	press(view,"Poner otra")
	assert(view.workshop.page=="Colocar" and view.workshop.valid)
	var at:Vector2i=view.target
	await shot("colocar")
	press(view,"Poner ·")
	press(view,"Poner ·")
	assert(view.game.s.coins==496 and view.game.placed_at(at)!="" and view.workshop.page=="Colocar")
	press(view,"Terminar")
	assert(Props.links(view.game,at)>0)
	view.tap(at)
	press(view,"Mover")
	view.tap(Vector2i(37,29))
	press(view,"Mover aquí")
	assert(view.game.placed_at(Vector2i(37,29))!="" and not view.workshop.visible and view.hud.visible)
	view.tap(Vector2i(37,29))
	press(view,"Guardar en baúl")
	assert(view.game.s.stored.fence==1 and not view.workshop.visible)
	view.tap(Vector2i(36,34))
	press(view,"Girar")
	assert(has(view,"Banco"))
	# Tocar fuera cierra la ficha sin mandar trabajar al granjero.
	view.tap(Vector2i(30,36))
	assert(not view.workshop.visible and view.route.is_empty() and view.animation=="")
	# Toque real a través de la ficha.
	view.tap(spots[1])
	for pressed in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.pressed=pressed
		event.position=view.board.to_global(Map.to_screen(spots[4]))
		root.push_input(event,true)
	assert(view.target==spots[4] and view.workshop.visible,"el mapa se puede tocar con la ficha abierta")
	view.workshop.hide()
	view.target=Vector2i(23,30)
	view.show_page("Terreno")
	await shot("terreno")
	press(view,"Comprar")
	assert(view.game.s.sectors.size()==5)
	view.leave()
	await process_frame
	# Etapas y edificios.
	for stage in [0,2,3,4,5]:
		s=farm(stage)
		var x:=24
		for kind in ["coop","oven"] if stage<4 else ["stand","mill"]:
			s.placed[kind]={"kind":kind,"x":x,"y":35 if kind!="mill" else 34,"rot":0}
			x=35
		if stage<4: s.placed.coop.batch_at=s.time-600
		else: s.items={"wheat":2}
		view=await open(s)
		view.zoom_by(1.25)
		await shot("casa%d"%stage)
		if stage==4:
			view.actor.position=Map.to_screen(Vector2i(30,27))
			await process_frame
			await process_frame
			assert(view.props.pieces["house"].modulate.a==0.5,"el tejado se aclara")
			await shot("tapado")
		view.tap(Vector2i(25,36))
		assert(has(view,"faltan") if stage<4 else has(view,"Ver pedidos"))
		await shot("ficha%d"%stage)
		if stage>=4:
			view.tap(Vector2i(36,36))
			assert(has(view,"Trigo 2/3"))
			await shot("molino%d"%stage)
		view.leave()
		await process_frame
	print("PASS: casillas libres, orden, cercas, bancos, fichas y partida intacta")
	quit()
