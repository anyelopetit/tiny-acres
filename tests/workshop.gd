extends SceneTree

func _initialize():
	run.call_deferred()

func press(w,title:String):
	for b in w.stage.get_children():
		if b is Button and b.text==title and not b.disabled:
			b.pressed.emit()
			return
	assert(false,title)

func capture(id:String):
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/work-"+id+".png")

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://work_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	main.state.reduced=true
	var view=main.get_child(-1)
	var w=view.workshop
	view.show_page("Pedidos")
	assert(w.visible and not view.hud.visible)
	view.game.s.level=4
	view.game.s.house=2
	view.game.s.coins=500
	view.game.s.items.wood=14
	view.game.s.items.stone=10
	assert(view.send({"op":"rename","name":"Ana"}))
	view.show_page("Construir")
	w.choose(1)
	await capture("plans")
	press(w,"Taller")
	press(w,"Mejorar")
	assert(view.game.s.axe==2)
	view.show_page("Casa")
	press(w,"Jardín")
	press(w,"Colocar")
	assert(view.placement.item=="path")
	view.tap(view.Map.DOOR)
	assert(not w.valid)
	view.tap(view.Map.EXIT)
	assert(w.valid)
	await capture("place")
	press(w,"Poner · 1 oro")
	assert(view.game.placed_at(view.Map.EXIT)!="")
	assert(w.visible and w.page=="Colocar" and view.placement.item=="path","sigue colocando caminos")
	press(w,"Terminar")
	assert(view.placement.is_empty() and view.hud.visible)
	view.show_page("Pedidos")
	press(w,"Cambiar")
	var order=view.game.s.orders[0]
	for id in order.goods: view.game.s.items[id]=order.goods[id]
	w.choose(0)
	await capture("orders")
	press(w,"Entregar")
	assert(main.campaign_save.read().state.orders[0].n!=order.n)
	view.show_page("Acciones")
	await capture("actions")
	w.stage.get_children().filter(func(n): return n is Button)[1].pressed.emit()
	assert(view.walking and view.hud.visible)
	view.show_page("Acciones")
	press(w,"Editar nombre")
	for child in w.stage.get_children():
		if child is LineEdit: child.text="Luna"
	press(w,"Guardar nombre")
	assert(main.campaign_save.read().state.name=="Luna")
	view.game.s.house=0
	view.show_page("Casa")
	press(w,"Ampliar")
	press(w,"Confirmar")
	assert(view.game.s.work.kind=="house")
	view.show_page("Construir")
	w.update_time()
	assert(w.countdown.text.begins_with("Obra"))
	print("PASS workshop, tools, placement, orders, actions")
	quit()
