extends SceneTree

func _initialize():
	run.call_deferred()

func shot(id:String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/fx-"+id+".png")

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://fx_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	main.state.reduced=false
	var farm=main.get_child(-1)
	var fx=farm.fx
	var c:Vector2i=farm.Map.SPROUTS[0]
	var harvest:={"op":"harvest","x":c.x,"y":c.y}
	assert(not farm.send(harvest) and fx.plots.is_empty())
	await create_timer(2.1).timeout
	farm.game.s.level=farm.Cat.DRAG_LEVEL
	var cells:Array=[]
	for cell in farm.Map.SPROUTS: cells.append(farm.Game.key(cell))
	cells.append(cells[0])
	farm.game.s.water=2
	assert(farm.send({"op":"water_many","cells":cells}))
	assert(fx.plots.size()==2 and fx.sprouts.size()==2)
	await create_timer(0.19).timeout
	await shot("water")
	await create_timer(1.9).timeout
	assert(not fx.is_processing())
	farm.game.s.plots[cells[0]].watered_at=farm.now()-farm.Cat.CROPS.radish.time
	var gold:int=farm.game.s.coins
	assert(farm.send(harvest) and farm.send(harvest))
	assert(fx.plots.size()==1 and fx.plots[0].crop!=null and farm.game.s.coins==gold)
	await create_timer(0.31).timeout
	await shot("harvest")
	farm.zoom_by(1.5)
	await create_timer(1.8).timeout
	assert(fx.plots.is_empty())
	assert(farm.send({"op":"sow_many","cells":cells,"crop":"radish"}))
	assert(fx.plots.size()==1 and fx.plots[0].kind=="sow")
	await create_timer(0.22).timeout
	await shot("sow")
	await create_timer(1.9).timeout
	farm.show_page("Mercado")
	farm.shop.change_tab(true)
	farm.shop.select("radish")
	await create_timer(0.35).timeout
	farm.shop.transact()
	assert(fx.flights.size()==1 and fx.destination()==farm.shop.gold_icon)
	assert(main.campaign_save.read().state.coins==gold+farm.Cat.SELL.radish)
	await create_timer(0.36).timeout
	await shot("sale")
	farm.shop.hide()
	assert(fx.destination()==farm.hud.gold_icon)
	await create_timer(0.16).timeout
	await shot("flight")
	await create_timer(0.7).timeout
	assert(fx.flights.is_empty() and not fx.is_processing())
	assert(not farm.send({"op":"sell","item":"radish","count":1}) and fx.flights.is_empty())
	assert(farm.send({"op":"till","x":29,"y":33}))
	await create_timer(0.15).timeout
	assert(fx.plots[0].kind=="till")
	await shot("till")
	main.state.reduced=true
	await process_frame
	await process_frame
	assert(not fx.is_processing())
	farm.game.s.items.radish=1
	assert(farm.send({"op":"sell","item":"radish","count":1}) and fx.flights.is_empty())
	assert(farm.send({"op":"sow","x":29,"y":33,"crop":"radish"}) and fx.plots.is_empty())
	print("PASS crop particles, partial watering, harvest, sale, retargeting, persistence, reduced motion")
	quit()
