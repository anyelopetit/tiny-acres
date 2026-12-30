extends SceneTree
## Bordes del mapa, menú centrado con margen para la cámara del teléfono y barra de XP completa.
const Terrain=preload("res://terrain.gd")
const Map=Terrain.Map

func _initialize():
	run.call_deferred()

func shot(id:String):
	for i in 3: await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/borders-"+id+".png")

func run():
	var main=load("res://boot.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://borders_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	main.add_theme_constant_override("margin_left",86)
	main.enter("guest")
	await process_frame
	var view=main.get_child(-1)
	view.get_child(-1).finish()
	await process_frame
	# Con el mapa alejado al máximo, ninguna esquina de la pantalla sale del relleno.
	view.zoom_by(0.01)
	for c in [Map.INNER.position,Map.INNER.end,Vector2i(56,8),Vector2i(8,56)]:
		view.focus=view.hold(Map.to_screen(c)*3-Terrain.CENTER*2)
		view.align_board()
		assert(view.hold(view.focus).is_equal_approx(view.focus))
		for corner in [Vector2.ZERO,Vector2(root.size.x,0),Vector2(0,root.size.y),Vector2(root.size)]:
			var at:Vector2i=Map.sector_of(Map.from_screen(view.board.to_local(corner)))
			assert(view.ground.chunks.has(view.Game.key(at)),str(c,corner,at))
		await shot("%d-%d"%[c.x,c.y])
	view.zoom_by(1.7)
	view.center()
	var s:Dictionary=view.game.s
	s.level=1
	s.xp=34
	view.refresh()
	assert(not view.hud.pending.visible and view.hud.counters[1].text=="34/35 XP")
	s.xp=48
	view.refresh()
	assert(view.hud.pending.visible and view.hud.pending.text.begins_with("Falta: "))
	assert(view.hud.counters[1].text=="XP completa")
	await create_timer(0.8).timeout
	await shot("xp")
	view.show_page("Misiones")
	await create_timer(0.3).timeout
	await shot("modal")
	view.journal.hide()
	view.save.write(s)
	view.leave()
	await shot("menu")
	assert(main.menu.visible)
	for b in main.menu.find_children("*","Button",true,false):
		assert(main.menu.get_global_rect().grow(1).encloses(b.get_global_rect()),str(b.text,b.get_global_rect(),main.menu.get_global_rect()))
	assert(main.menu.get_global_rect().position.y>=0 and main.menu.get_global_rect().end.y<=root.size.y-20)
	main.settings()
	await shot("ajustes")
	main.new_campaign()
	await shot("nueva")
	main.state.seed=5
	main.home()
	await shot("menu02")
	main.show_entry()
	await shot("bienvenida")
	print("PASS: bordes, cámara, XP completa y menú centrado")
	quit()
