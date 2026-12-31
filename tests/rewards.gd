extends SceneTree

func _initialize():
	run.call_deferred()

func shot(id:String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/reward-"+id+".png")

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://reward_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	var farm=main.get_child(-1)
	main.state.reduced=false
	var c:Vector2i=farm.Map.SPROUTS[0]
	var op:={"op":"harvest","x":c.x,"y":c.y}
	assert(not farm.send(op))
	assert(farm.rewards.get_child(0).get_child(1).text==farm.problem("not_ripe"))
	await create_timer(2.1).timeout
	var gold:int=farm.game.s.coins
	farm.game.s.plots[farm.Game.key(c)].watered_at=farm.game.s.time
	farm.tap(c)
	assert("00:01:00" in farm.info.text)
	farm.game.s.plots[farm.Game.key(c)].watered_at-=1
	farm.refresh()
	assert("00:00:59" in farm.info.text)
	farm.game.s.plots[farm.Game.key(c)].watered_at=farm.now()-farm.Cat.CROPS.radish.time
	assert(farm.send(op))
	assert(farm.game.s.coins==gold)
	var toast=farm.rewards.get_child(0)
	assert(toast.get_child(1).text=="+1 Rábano · +1 XP")
	var start:float=toast.position.y
	assert(farm.send(op))
	assert(farm.rewards.get_child_count()==1)
	await create_timer(0.23).timeout
	assert(toast.position.y<start and farm.hud.progress.size.x>0 and farm.hud.progress.size.x<11.4)
	await shot("harvest")
	await create_timer(1.42).timeout
	assert(toast.modulate.a<1.0)
	await create_timer(0.5).timeout
	assert(farm.rewards.get_child_count()==0)
	assert(farm.send({"op":"sell","item":"radish","count":1}))
	assert(farm.rewards.get_child(0).get_child(1).text=="+%d oro"%farm.Cat.SELL.radish)
	await create_timer(0.25).timeout
	await shot("gold")
	farm.game.s.xp=farm.Cat.XP_TO_LEAVE[0]-1
	for g in farm.game.mission().goals: farm.game.s.stats[g.id]=g.need
	farm.refresh()
	await create_timer(0.6).timeout
	assert(farm.send({"op":"claim"}))
	await create_timer(0.39).timeout
	assert(farm.game.s.level==1 and farm.hud.progress.size.x<100)
	await shot("level")
	await create_timer(0.6).timeout
	assert(is_equal_approx(farm.hud.progress.size.x,114.0*farm.game.s.xp/farm.Cat.XP_TO_LEAVE[1]))
	main.state.reduced=true
	farm.game.s.xp+=1
	farm.refresh()
	assert(not farm.hud.growth.is_running())
	farm.show_page("Misiones")
	await shot("journal")
	print("PASS harvest, sale, duplicate, failure, duration, XP transition and reduced motion")
	quit()
