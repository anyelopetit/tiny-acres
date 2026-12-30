extends SceneTree
## Tareas de hoy, racha y espera de pedidos en pantalla.

func _initialize():
	run.call_deferred()

func shot(id:String):
	if DisplayServer.get_name()=="headless": return
	for i in 45: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/daily-"+id+".png")

func press(book,text:String):
	for b in book.stage.get_children():
		if b is Button and b.text==text:
			b.pressed.emit()
			return
	assert(false,"falta el botón "+text)

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://daily_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	main.state.reduced=true
	var view=main.get_child(-1)
	var book=view.journal
	view.show_page("Misiones")
	press(book,"Hoy")
	await shot("nivel0")
	book.hide()
	view.game.s.level=11
	view.game.s.version=2
	view.game.s.today={}
	view.tick()
	assert(view.game.s.today.tasks.size()==3)
	view.show_page("Misiones")
	assert(not book.today)
	press(book,"Hoy")
	await shot("nuevas")
	# «Hoy» queda abierta al pasar la medianoche: el botón viejo solo muestra las tareas nuevas.
	view.game.s.today.day-=1
	book.render()
	press(book,"Cambiar")
	assert(book.visible and not view.game.s.today.swapped)
	# Volver al juego en otro huso horario actualiza el día.
	view.Game.zone=-3600*99
	view.notification(NOTIFICATION_APPLICATION_RESUMED)
	assert(view.Game.zone==view.Game.phone_zone())
	var first:String=view.game.s.today.tasks[0].id
	press(book,"Cambiar")
	assert(view.game.s.today.tasks[0].id!=first and view.game.s.today.swapped)
	book.hide()
	view.game.s.streak={"count":6,"last":view.game.s.today.day-1,"jokers":0,"chests":[3]}
	var t:Dictionary=view.game.s.today.tasks[0]
	view.game.s.stats[t.id]=view.game.stat(t.id)+t.need
	view.tick()
	assert(view.hud.badge.visible)
	view.show_page("Misiones")
	assert(book.today,"abre en la tarea lista")
	await shot("lista")
	var coins:int=view.game.s.coins
	press(book,"Cobrar")
	assert(view.game.s.coins==coins+250 and view.game.s.streak.count==7 and view.game.s.stored.bench==1)
	assert(main.campaign_save.read().state.streak.count==7,"queda guardada")
	await shot("racha")
	press(book,"Volver a la granja")
	assert(view.hud.visible and not view.hud.badge.visible)
	# Todos los textos posibles existen.
	for crop in view.Cat.CROPS:
		for verb in ["harvest_","sold_"]: assert(book.Daily.title(verb+crop,view.Names)!="")
	for id in ["water","orders","made_egg","made_flour","made_bread"]: assert(book.Daily.title(id,view.Names)!="")
	# Pedido en espera.
	view.game.s.orders[0]={"n":1,"goods":{"tomato":4},"ready_at":view.game.s.time+600}
	view.show_page("Pedidos")
	assert(view.workshop.waiting.text.begins_with("Nuevo pedido en"),view.workshop.waiting.text)
	await shot("espera")
	view.game.s.orders[0].ready_at=view.game.s.time
	view.workshop.update_time()
	assert(not is_instance_valid(view.workshop.waiting))
	print("PASS: tareas de hoy, cambio, cobro, racha, cofre y espera de pedidos")
	quit()
