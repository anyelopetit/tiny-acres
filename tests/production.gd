extends SceneTree
## Issues #11 y #12: gallinero y molino con los botones reales, cerrando y reabriendo la partida.
const Game=preload("res://core/game.gd")
const Map=Game.Map
const Cat=Game.Cat
var main

func _initialize():
	run.call_deferred()

func open(state:Dictionary):
	assert(main.campaign_save.write(state)==OK)
	main.open_campaign()
	await process_frame
	return main.get_child(-1)

func close(view)->Dictionary:
	view.leave()
	await process_frame
	return main.campaign_save.read().state

func press(view,text:String)->bool:
	for b in view.workshop.stage.get_children():
		if b is Button and b.text.begins_with(text) and not b.disabled:
			b.pressed.emit()
			return true
	return false

func says(view,text:String)->bool:
	return view.workshop.stage.get_children().any(func(c): return c is Label and c.text.contains(text))

func cycle(kind:String,uid:String,level:int,input:Dictionary,out:Dictionary,xp:int):
	var g=Game.create(5,int(Time.get_unix_time_from_system()))
	g.s.level=level
	g.s.items=input.duplicate()
	g.s.placed={uid:{"kind":kind,"x":36,"y":34,"rot":0}}
	for c in Game._cells(Game.rect_of(g.s.placed[uid])):
		if g.obstacle_at(c)!="": g._remove_obstacle(c)
	var view=await open(g.s)
	view.tap(Vector2i(37,35))
	assert(press(view,"Producir"))
	assert(view.game.s.items.is_empty(),"reserva los ingredientes")
	var state:Dictionary=await close(view)
	# Reabrir con el lote a medias.
	view=await open(state)
	view.tap(Vector2i(37,35))
	assert(says(view,"faltan ") and not press(view,"Recoger") and not press(view,"Producir"))
	state=await close(view)
	state.placed[uid].batch_at-=int(Cat.RECIPES[kind].time)
	view=await open(state)
	view.tap(Vector2i(37,35))
	assert(not press(view,"Producir"),"hay que retirar antes del siguiente")
	assert(press(view,"Recoger"))
	state=await close(view)
	assert(state.items==out and state.xp==xp,"%s %s"%[state.items,state.xp])
	# Recogido una sola vez, y sin ingredientes no empieza otro.
	view=await open(state)
	view.tap(Vector2i(37,35))
	assert(not press(view,"Recoger"))
	assert(not press(view,"Producir") and says(view," 0/"))
	assert(view.game.batch_state(uid)=="idle")
	view.workshop.hide()
	await close(view)

func rules():
	# #12: harina frente a trigo. #11 y #12: energía por herramienta. Troncos sin comprar terreno.
	assert(3*Cat.SELL.wheat==66 and Cat.SELL.flour==80)
	for map_seed in range(200):
		var g=Game.create(map_seed,0)
		var rock:Vector2i=g._owned_cells().filter(func(c): return g.obstacle_at(c)=="rock")[0]
		assert(g.clear_cost(rock)==3)
		g.s.pick=2
		assert(g.clear_cost(rock)==2)
		var solid:Dictionary=g._solid_cells()
		var reach:=Map.flood(Map.EXIT,func(c:Vector2i)->bool: return g.owns(c) and not solid.has(c))
		var logs:=0
		for c in g._owned_cells():
			if g.obstacle_at(c)=="log" and Map.DIRS.any(func(d): return reach.has(c+d)):
				logs+=1
				var op:={"op":"clear","x":c.x,"y":c.y}
				assert(g.clear_cost(c)==6 and g.apply(op,0).error=="tool")
				g.s.axe=3
				g.s.energy=6
				assert(g.apply(op,0).ok and g.s.energy==0)
				g.s.axe=1
		assert(logs==2 and g.item("wood")==20 and g.stat("clear_log")==2)

func run():
	rules()
	main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://test_production_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	await cycle("coop","1",4,{"corn":1},{"egg":2},4)
	await cycle("mill","1",6,{"wheat":3},{"flour":1},5)
	print("PASS: gallinero, molino, herramientas y troncos, con la partida reabierta en cada paso")
	quit()
