extends SceneTree

func _initialize():
	run.call_deferred()

func shot(id:String):
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/social-"+id+".png")

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://social_ui_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	main.state.reduced=true
	var farm=main.get_child(-1)
	var net=main.net
	net.set_process(false)
	farm.online.set_process(false)
	farm.game.s.level=3
	farm.game.s.xp=98
	farm.refresh()
	assert(farm.hud.counters[0].text=="Nivel 3")
	await shot("hud")
	net.url="http://127.0.0.1"
	net.key="test"
	net.session={"joined":true}
	net.social={"code":"DEMO1234","friends":[]}
	var names:=["Ana","Leo","Sofía","Inés","Mario","Luz"]
	for i in names.size():
		var look:Array=farm.actor.look.duplicate()
		look[0]=i
		look[1]=i
		look[2]=i
		net.social.friends.append({"id":str(i),"name":names[i],"state":"friend" if i<4 else "sent","level":[5,3,3,1,9,10][i],"look":look,"online":i!=1})
	farm.show_page("Amigos")
	var page=farm.social
	assert(page.visible and not farm.hud.visible)
	await shot("album")
	page.turn(3)
	assert(page.offset==3)
	farm.show_page("Competiciones")
	var rows=page.ranking()
	assert(rows.size()==5 and rows[0].name=="Ana")
	assert(rows[1].rank==2 and rows[3].rank==2 and rows[4].rank==5)
	await shot("league")
	page.turn(4)
	assert(page.offset==4)
	page.hide()
	assert(farm.hud.visible)
	net.session={}
	print("PASS HUD, album, pagination, ties, pending requests excluded")
	quit()
