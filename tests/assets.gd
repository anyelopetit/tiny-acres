extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var main = load("res://main.tscn").instantiate()
	main.disk = preload("res://store.gd").new("user://art_%d_" % Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	await capture("menu")
	main.workshop()
	var demo = main.get_child(-1)
	await process_frame
	var art = preload("res://catalogs/art.gd")
	for sheet in art.SHEETS.values():
		assert(art.fits(sheet))
	assert(not art.fits([null,0,0,0,0]))
	assert(demo.actor.look.size()==art.LIMITS.size())
	var count := 0
	for key in demo.actor.FRAMES:
		var n: int = demo.actor.FRAMES[key]
		assert(demo.actor.textures[key].get_size()==Vector2(96*n,1536))
		count += n*8
	assert(count==432)
	for d in range(8):
		for key in demo.actor.FRAMES:
			demo.actor.pose(key,d,0.5)
			assert(demo.actor.action==key and demo.actor.direction==d)
	demo.actor.pose("missing",2,0)
	assert(demo.actor.action=="idle")
	demo.perform(7)
	demo._process(0.31)
	assert(demo.watered)
	demo._process(1.0)
	demo.target = Vector2(-3,-3)
	for tick in range(30):
		demo._process(0.1)
	assert(not Rect2(-4.5,-4.5,3,3).has_point(demo.cell))
	for i in range(4):
		demo.show_tab(i)
		if i==1:
			assert(demo.actor.direction==2)
			demo.perform(0)
			assert(demo.actor.direction==3)
			demo.show_tab(1)
			assert(demo.actor.direction==2)
			for j in range(12):
				demo.vary(1)
				demo.select(1)
		if i==2:
			for j in range(5):
				demo.advance(0)
				demo.advance(2)
		await process_frame
		await capture("phase%d" % i)
	var look = demo.actor.look.duplicate()
	demo.finished.emit(look)
	await process_frame
	assert(main.disk.restore().look==look)
	main.workshop()
	demo = main.get_child(-1)
	demo.vary(1)
	demo.finished.emit(demo.base_look)
	assert(main.disk.restore().look==look)
	print("PASS: 432 frames, previews, appearance persistence and cancel")
	quit()

func capture(id: String):
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/qa-assets/"+id+".png")

