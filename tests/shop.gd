extends SceneTree

func _initialize():
	run.call_deferred()

func press(shop,caption:String):
	for child in shop.stage.get_children():
		if child is Button and child.text==caption and not child.disabled:
			child.pressed.emit()
			return
	assert(false,caption)

func capture(id:String):
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/shop-"+id+".png")

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://shop_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	var view=main.get_child(-1)
	main.state.reduced=true
	var shop=view.shop
	view.game.s.level=1
	view.game.s.coins=130
	view.show_page("Semillas")
	shop.select("carrot")
	assert(shop.visible and not view.hud.visible)
	await capture("seeds")
	press(shop,"Ir al mercado")
	assert(shop.crop=="carrot" and not shop.seeds)
	press(shop,"+")
	press(shop,"+")
	await capture("market")
	var total=3*shop.unit_price()
	press(shop,"Comprar · %d oro"%total)
	assert(view.game.s.coins==130-total and shop.stock("carrot")==3)
	assert(main.campaign_save.read().state.seeds.carrot==3)
	press(shop,"Usar semillas")
	assert(not shop.visible and view.hud.visible and view.selected=="carrot")
	view.show_page("Mercado")
	shop.select("wood")
	var before=shop.stock("wood")
	press(shop,"Comprar · %d oro"%shop.unit_price())
	assert(shop.stock("wood")==before+1)
	view.game.s.items.radish=3
	press(shop,"Vender")
	shop.select("radish")
	press(shop,"+")
	press(shop,"Vender · %d oro"%(shop.unit_price()*2))
	assert(shop.stock("radish")==1)
	assert(main.campaign_save.read().state.coins==view.game.s.coins)
	print("PASS: shop, quantities, inventory, persistence and seed selection")
	quit()
