extends SceneTree
## Tala en la finca real: duración por especie, energía al final, pausa y reanudación.

func _initialize():
	run.call_deferred()

func shot(id:String):
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/tala-"+id+".png")

## Avanza la finca sin esperar el tiempo real.
func pass_time(view,seconds:float):
	for i in ceili(seconds/0.05): view._process(0.05)

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://test_felling_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	var view=main.get_child(-1)
	view.set_process(false)
	var tried:={}
	for c in view.game._owned_cells():
		if view.game.obstacle_at(c)!="tree" or view.game.path(view.player,c).is_empty(): continue
		var tree:Dictionary=view.Cat.TREES[view.Map.species(c,view.game.s.seed)]
		if tried.has(tree.name): continue
		view.game.s.energy=tree.energy-1
		view.tap(c)
		assert(view.route.is_empty() and view.animation=="" and view.info.text.begins_with("Sin energía"),view.info.text)
		view.game.s.energy=tree.energy
		view.tap(c)
		while not view.route.is_empty(): view._process(0.05)
		pass_time(view,8)
		assert(view.felling() and view.game.s.energy==tree.energy and view.game.obstacle_at(c)=="tree")
		view.focus=view.Map.to_screen(c)
		view.zoom=1.6
		view.align_board()
		await shot(tree.name)
		# Abrir un menú pausa; volver a tocar el árbol sigue donde iba.
		view.show_page("Mercado")
		assert(view.shop.visible and view.animation=="" and is_equal_approx(view.felled[view.Game.key(c)],view.elapsed))
		view.shop.hide()
		view.tap(c)
		while not view.route.is_empty(): view._process(0.05)
		var left:float=tree.time-view.elapsed
		assert(left<tree.time-7)
		pass_time(view,left-1)
		assert(view.game.obstacle_at(c)=="tree")
		pass_time(view,1.1)
		assert(view.game.obstacle_at(c)=="" and view.game.s.energy==0 and view.animation=="" and view.felled.is_empty())
		tried[tree.name]=true
	assert(tried.size()>1,str(tried))
	print("PASS: tala por especie, energía al caer, pausa y reanudación · ",tried.keys())
	quit()
