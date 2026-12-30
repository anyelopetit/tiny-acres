extends SceneTree
const Game=preload("res://core/game.gd")
const Map=Game.Map
const Cat=Game.Cat

func _initialize():
	run.call_deferred()

func shot(name:String):
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/core-"+name+".png")

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://test_core_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	var view=main.get_child(-1)
	var save=main.campaign_save
	var seed_value=view.game.s.seed
	await shot("farm")
	if DisplayServer.get_name()!="headless":
		# Con el mapa alejado. Antes de dividir el terreno eran unas 12.900.
		view.zoom_by(0.1)
		for i in 3: await process_frame
		var calls:=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		assert(calls<400,"%d llamadas de dibujo"%calls)
		print("Llamadas de dibujo con el mapa alejado: %d"%calls)
		view.zoom_by(1.7)
	var water=view.game.s.water
	var c:=Map.SPROUTS[0]
	for pressed in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.pressed=pressed
		event.position=view.board.to_global(Map.to_screen(c))
		root.push_input(event,true)
	assert(view.animation=="water",str(view.animation))
	assert(view.game.s.water==water)
	view._process(0.36)
	assert(view.game.s.water==water-1)
	assert(view.pending.from_x==Map.EXIT.x and view.pending.from_y==Map.EXIT.y)
	view._process(0.4)
	var buy={"op":"buy","kind":"seed","item":"radish","count":1}
	var coins=view.game.s.coins
	view.send(buy)
	view.send(buy)
	assert(view.game.s.coins==coins-Cat.CROPS.radish.cost)
	assert(save.read().state.coins==view.game.s.coins)
	for page in ["Mercado","Misiones","Construir","Casa","Pedidos","Semillas","Acciones"]:
		view.show_page(page)
		await process_frame
		if page=="Mercado": await shot("market")
		view.workshop.hide()
	view.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	view.leave()
	await process_frame
	main.open_campaign()
	view=main.get_child(-1)
	assert(view.game.s.seed==seed_value and view.game.s.water==water-1)
	view.leave()
	await process_frame
	main.new_campaign()
	assert(save.read().state.seed==seed_value)
	main.restart_campaign()
	assert(FileAccess.file_exists(save.path+".old"))
	main.get_child(-1).leave()
	await process_frame
	var game=Game.create(11,int(Time.get_unix_time_from_system()))
	var bot=preload("res://core_tests/bot.gd").new(game,game.s.time,[Vector2i(2,3),Vector2i(2,4),Vector2i(1,3),Vector2i(1,4)])
	bot.play_0_to_2()
	bot.play_2_to_10()
	assert(bot.rejected.is_empty(),str(bot.rejected))
	assert(game.s.trophy and save.write(game.s)==OK)
	main.open_campaign()
	view=main.get_child(-1)
	await process_frame
	assert(view.game.s.trophy)
	await shot("complete")
	for uid in game.s.placed:
		view.target=Game.rect_of(game.s.placed[uid]).position
		view.show_page("Edificio")
		await process_frame
		view.workshop.hide()
	view.show_page("Pedidos")
	await process_frame
	view.leave()
	await process_frame
	var bad:=FileAccess.open(save.path,FileAccess.WRITE)
	bad.store_string("broken")
	bad.close()
	main.open_campaign()
	assert(main.get_child(-1).info.text.contains("recuperada"))
	main.get_child(-1).leave()
	await process_frame
	for path in [save.path,save.backup_path()]:
		var broken:=FileAccess.open(path,FileAccess.WRITE)
		broken.store_string("broken")
		broken.close()
	main.open_campaign()
	assert(main.menu.visible and save.read().status=="damaged")
	print("PASS: core touch, impact, idempotency, panels, resume, archive and damaged save")
	quit()
