extends SceneTree
const R = preload("res://farming.gd")
var state:Dictionary
var now:=10000
var disk=preload("res://store.gd").new("user://land_%s_"%Time.get_ticks_usec())

func op(key:String,i:=0):
	var revision:int=state.revision
	var next:=R.apply(state,key,i,now,revision)
	assert(not next.is_empty(),key+str(i))
	assert(disk.save(next))
	state=disk.restore()
	assert(state.revision==revision+1)
	assert(R.apply(state,key,i,now,revision).is_empty())

func reject(key:String,i:=0):
	assert(R.apply(state,key,i,now,state.revision).is_empty(),key)

func crop(count:int):
	for i in range(count):
		if state.farm.water==0:
			op("refill")
		op("buy",1)
		op("sow1",i)
		op("water",i)
	now+=300
	for i in range(count):
		op("pick",i)
	op("sell",1)

func _initialize():
	run.call_deferred()

func reach_four():
	state=preload("res://game.gd").initial()
	state.seed=1234
	state.farm=R.fresh(now)
	assert(disk.save(state))
	state=disk.restore()
	assert(state.farm.beds.size()==80 and state.farm.beds[0][0]==0)
	for i in range(3):
		op("water",i)
	now+=60
	for i in range(3):
		op("pick",i)
	op("sell")
	op("claim")
	for i in range(4):
		op("clear",i)
	crop(5)
	op("claim",1)
	assert(state.coins==200)
	op("build")
	assert(state.coins==120 and state.farm.stone==2)
	reject("build")
	reject("finish")
	reject("land",19)
	op("refill")
	now+=60
	op("finish")
	reject("finish")
	for i in range(3):
		op("sow0",i)
		op("water",i)
	now+=60
	for i in range(3):
		op("pick",i)
	op("deliver")
	reject("deliver")
	reject("claim",2)
	crop(6)
	op("claim",2)
	assert(state.level==3 and state.xp==80)
	reject("land",18)
	op("land",19)
	reject("land",19)
	op("refill")
	reject("axe")
	op("buy",4)
	op("buy",4)
	op("axe")
	reject("axe")
	reject("place0",31*64+31)
	var base:=16*64+24
	op("gather",base+66)
	reject("gather",base+66)
	for cell in [129,130,131]:
		op("place0",base+cell)
	reject("place0",base+129)
	op("recover",base+129)
	assert(R.fences(state.farm)==2)
	op("place0",base+132)
	crop(10)
	crop(15)
	op("claim",3)
	assert(state.level==4 and state.xp==155)

func run():
	reach_four()
	reject("claim",4)
	op("buy",5)
	op("sow3",23)
	if DisplayServer.get_name()!="headless":
		var main=load("res://main.tscn").instantiate()
		main.disk=disk
		root.add_child(main)
		main.summary()
		await process_frame
		var view=main.get_child(-1)
		await shot("nivel4")
		view.dialog("Construir")
		await shot("construir")
		view.dialog("Pedidos")
		await shot("pedidos")
		view.dialog("Mercado")
		await shot("mercado4")
		view.dialog("Terrenos")
		await shot("terrenos")
		view.open_sector(19)
		await shot("sector")
	while state.farm.wood<20:
		op("buy",3)
	while state.farm.stone<10:
		op("buy",4)
	crop(15)
	op("build",1)
	now+=299
	reject("finish")
	now+=1
	op("finish")
	assert(disk.restore().farm.house==2)
	crop(10)
	for i in range(24):
		if i!=23:
			var kind:int=(i/6)%3
			op("buy",kind)
			op("sow%d"%kind,i)
		if not state.farm.water:
			op("refill")
		op("water",i)
	now+=3600
	if DisplayServer.get_name()!="headless":
		var loaded=load("res://main.tscn").instantiate()
		loaded.disk=disk
		root.get_child(-1).queue_free()
		await process_frame
		root.add_child(loaded)
		loaded.summary()
		await shot("cosecha4")
	print("PASS: legacy save, campaign 0-4, orders, construction, land, axe, fences, corn")
	quit()

func shot(id:String):
	await process_frame
	await RenderingServer.frame_post_draw
	for b in root.find_children("*","Button",true,false):
		if b.is_visible_in_tree():
			assert(root.get_visible_rect().encloses(b.get_global_rect()),id+" "+b.text+str(b.get_global_rect()))
	root.get_texture().get_image().save_png("res://docs/qa-assets/"+id+".png")

