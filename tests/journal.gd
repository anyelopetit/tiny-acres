extends SceneTree

func _initialize():
	run.call_deferred()

func shot(id:String):
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/journal-"+id+".png")

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://journal_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	main.state.reduced=true
	var view=main.get_child(-1)
	var journal=view.journal
	var s=view.game.s
	for level in range(view.Cat.MAX_LEVEL+1):
		s.level=level
		view.show_page("Misiones")
		assert(journal.visible and not view.hud.visible)
		await process_frame
	s.level=0
	s.stats.water=2
	view.show_page("Misiones")
	await shot("start")
	var coins=s.coins
	journal.claim()
	assert(view.game.s.coins==coins and not view.game.s.claimed)
	for g in view.game.mission().goals: s.stats[g.id]=g.need
	var reward=view.game.mission().coins
	journal.render()
	await shot("ready")
	for b in journal.stage.get_children():
		if b is Button and b.text=="Reclamar": b.pressed.emit()
	assert(view.game.s.claimed and view.game.s.coins==coins+reward)
	journal.claim()
	assert(main.campaign_save.read().state.coins==coins+reward)
	s=view.game.s
	s.level=view.Cat.TROPHY_LEVEL
	s.claimed=false
	s.house=5
	s.stats.basket=1
	s.placed["demo"]={"kind":"stand","x":30,"y":30,"rot":0}
	journal.render()
	journal.claim()
	assert(view.game.s.trophy)
	await shot("final")
	journal.hide()
	assert(view.hud.visible)
	print("PASS journal, claim once, final trophy")
	quit()
