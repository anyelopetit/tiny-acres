extends SceneTree
var main
var prefix:="user://entry_%d_"%Time.get_ticks_usec()
func _initialize():
	run.call_deferred()

func shot(id:String):
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://build/entry-"+id+".png")==OK)

func press(screen,caption:String):
	for b in screen.stage.get_children():
		if b is Button and b.text==caption:
			b.pressed.emit()
			return
	assert(false,caption)

func run():
	main=load("res://boot.tscn").instantiate()
	main.disk=preload("res://store.gd").new(prefix)
	root.add_child(main)
	await shot("splash")
	var w=main.entry
	press(w,"Jugar")
	assert(w.page=="intro")
	await shot("intro")
	press(w,"Siguiente")
	press(w,"← Atrás")
	assert(w.slide==0)
	press(w,"Siguiente")
	press(w,"Siguiente")
	press(w,"Empezar")
	await shot("login")
	press(w,"← Atrás")
	press(w,"Omitir")
	assert(w.page=="login")
	press(w,"Jugar como invitado")
	await process_frame
	assert(main.campaign_save.exists())
	print("PASS entry")
	quit()
