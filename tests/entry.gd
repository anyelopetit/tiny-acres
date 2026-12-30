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
	var auth=main.auth
	auth.origin=""
	press(w,"Continuar con Google")
	assert(w.page=="login" and auth.verifier.is_empty())
	auth.origin="https://example.invalid"
	var opened:=[]
	auth.browser=func(url):
		opened.append(url)
		return OK
	for provider in ["Facebook","Google"]:
		press(w,"Continuar con "+provider)
		assert(w.page=="pairing")
		assert(opened.back()==auth.origin+"/start/"+provider.to_lower()+"?challenge="+auth.verifier.sha256_text())
		press(w,"Confirmar")
		assert(w.warning.text.contains("ocho"))
		await shot("code")
		press(w,"Cancelar")
		assert(w.page=="login" and auth.verifier.is_empty())
	press(w,"Jugar como invitado")
	await process_frame
	assert(main.campaign_save.exists())
	var farm=main.get_child(-1)
	var guide=farm.get_child(-1)
	await shot("water")
	assert(guide.phase=="water")
	for c in farm.Map.SPROUTS:
		await touch_plot(guide,c)
	await shot("wait")
	assert(guide.phase=="wait")
	farm.leave()
	await process_frame
	main.open_campaign()
	farm=main.get_child(-1)
	guide=farm.get_child(-1)
	await process_frame
	assert(guide.phase=="wait")
	farm.game.tick(farm.now()+farm.Cat.CROPS.radish.time)
	farm.refresh()
	guide.stamp=""
	await shot("pick")
	assert(guide.phase=="pick")
	for c in farm.Map.SPROUTS:
		await touch_plot(guide,c)
	press(guide,"Mercado")
	await shot("market")
	press(guide,"Vender por %d monedas"%(farm.game.item("radish")*farm.Cat.SELL.radish))
	await shot("claim")
	press(guide,"Reclamar premio")
	await shot("reward")
	assert(main.campaign_save.read().state.level==1)
	press(guide,"Ir a mi granja")
	await process_frame
	assert(farm.hud.visible)
	farm.leave()
	await shot("menu")
	main.restart_campaign()
	await process_frame
	await process_frame
	farm=main.get_child(-1)
	press(farm.get_child(-1),"Saltar tutorial")
	await process_frame
	assert(farm.hud.visible and farm.game.s.level==0)
	farm.leave()
	await process_frame
	main.show_entry()
	w=main.entry
	press(w,"Jugar")
	assert(w.page=="login")
	press(w,"Continuar con Google")
	# Inject the transport result without opening a provider or contacting a live service.
	auth.request=HTTPRequest.new()
	auth.add_child(auth.request)
	var id:="a".repeat(64)
	auth.complete(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),JSON.stringify({"account":id}).to_utf8_buffer(),auth.request)
	await process_frame
	assert(main.profile==id and main.campaign_save.path!=main.guest_save.path)
	assert(main.guest_save.exists() and main.campaign_save.exists())
	print("PASS entry, resume, harvest, sell, reward, skip")
	quit()

func touch_plot(guide,c):
	var xy=guide.stage.get_global_transform()*guide.spot(c)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=xy
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)
	assert(guide.active(),str(xy))
	while guide.active():
		guide.farm._process(0.1)
	await process_frame
	await process_frame
