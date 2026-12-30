extends SceneTree
const R = preload("res://farming.gd")
var state: Dictionary
var now := 5000
var disk = preload("res://store.gd").new("user://farm_test_%d_"%Time.get_ticks_usec())

func _initialize():
	run.call_deferred()

func do_op(op:String,i:int):
	var before := int(state.revision)
	state=R.apply(state,op,i,now,before)
	assert(not state.is_empty())
	assert(R.apply(state,op,i,now,before).is_empty())
	assert(disk.save(state))
	state=disk.restore()

func run():
	state=preload("res://game.gd").initial()
	state.seed=10
	do_op("enter",0)
	assert(R.apply(state,"buy",1,now,state.revision).is_empty())
	for i in range(3):
		do_op("water",i)
	assert(R.apply(state,"pick",0,now+59,state.revision).is_empty())
	now+=60
	for i in range(3):
		do_op("pick",i)
	do_op("sell",0)
	do_op("claim",0)
	assert(state.level==1 and state.coins==130 and state.xp==10)
	assert(R.apply(state,"claim",0,now,state.revision).is_empty())
	for i in range(5):
		do_op("buy",1)
		do_op("sow1",i)
		do_op("water",i)
	for i in range(4):
		do_op("clear",i)
	assert(state.energy==18)
	now+=300
	for i in range(5):
		do_op("pick",i)
	do_op("sell",1)
	do_op("claim",1)
	assert(state.level==2 and state.coins==200 and state.xp==35 and state.farm.wood==8 and state.farm.stone==6 and state.energy==19)
	var scene = load("res://main.tscn").instantiate()
	scene.disk = preload("res://store.gd").new("user://ui_test_%d_"%Time.get_ticks_usec())
	root.add_child(scene)
	scene.start()
	await process_frame
	var farm=scene.get_child(-1)
	await shot("dia1")
	farm.dialog("Mercado")
	await shot("tienda")
	farm.popup.hide()
	await tap(farm.world.to_global(farm.BED[0]))
	await tap(farm.world.to_global(farm.BED[1]))
	await tap(farm.world.to_global(farm.BED[2]))
	assert(scene.disk.restore().farm.water==7,str(scene.state.farm.beds.slice(0,3)))
	await tap(farm.world.to_global(farm.OBSTACLE[0]-Vector2(0,24)))
	assert(scene.state.farm.wood==4)
	farm.dialog("Misiones")
	await shot("misiones")
	farm.popup.hide()
	farm.refill()
	farm.commit("sow0",3)
	farm.commit("water",3)
	assert(scene.disk.restore().farm.water==9)
	farm.leave()
	await process_frame
	scene.summary()
	await process_frame
	assert(scene.state.farm.beds[0][1]>0)
	farm=scene.get_child(-1)
	for rate in [10,100]:
		farm.find_children("*","Button",true,false).filter(func(b): return b.text=="%dx"%farm.speed)[0].pressed.emit()
		assert(farm.speed==rate)
		var ready_at := int(scene.state.farm.beds[0][1])
		var tick := int(scene.state.farm.tick)
		farm._process(1.0)
		assert(ready_at-int(scene.state.farm.beds[0][1])==rate-1 and tick-int(scene.state.farm.tick)==rate-1)
	await shot("velocidad")
	assert(scene.state.farm.beds[0][1]<=Time.get_unix_time_from_system())
	farm.commit("pick",0)
	assert(scene.disk.restore().farm.stock[0]==1 and scene.disk.restore().farm.last<=Time.get_unix_time_from_system())
	farm.speed=1
	farm.audio.stop()
	await create_timer(0.2).timeout
	print("PASS: farm 0-2, offline, replay, HUD and resume")
	quit()

func shot(id:String):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/qa-assets/"+id+".png")


func tap(pos: Vector2):
	var mouse:=OS.get_cmdline_user_args().has("--mouse")
	for pressed in [true,false]:
		var event:InputEvent
		if mouse:
			event=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
		else:
			event=InputEventScreenTouch.new()
			event.index=1
		event.position=pos
		event.pressed=pressed
		root.push_input(event,true)
		await process_frame
