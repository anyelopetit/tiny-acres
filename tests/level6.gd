extends "res://tests/level4.gd"

func harvest(kind:int,count:int):
	for i in range(count):
		if not state.farm.water:
			op("refill")
		op("buy",[0,1,2,5,6][kind])
		op("sow%d"%kind,i)
		op("water",i)
	now+=R.TIME[kind]
	for i in range(count):
		op("pick",i)

func run():
	state=preload("res://game.gd").initial()
	state.seed=4242
	state.farm=R.fresh(now)
	R.upgrade(state.farm)
	state.level=4
	state.xp=155
	state.coins=328
	var f:Dictionary=state.farm
	f.house=1
	f.axe=2
	f.wood=4
	f.lots.append(19)
	f.orders=2
	f.cleared.fill(true)
	for i in range(24):
		f.beds[i]=[-1,0]
	for key in R.FINAL_STATE:
		f.erase(key)
	for key in R.MILL_STATE:
		f.erase(key)
	f.beds.resize(24)
	f.seeds.resize(4)
	f.stock.resize(4)
	for key in ["coop","coop_ready","eggs","batch","laid","new_orders","pickaxe"]:
		f.erase(key)
	assert(disk.save(state))
	state=disk.restore()
	assert(state.farm.beds.size()==80 and state.farm.new_orders==0)
	reject("coop")
	crop(20)
	for i in range(28):
		op("buy",3)
	for i in range(14):
		op("buy",4)
	op("build",1)
	now+=300
	op("finish")
	crop(8)
	crop(15)
	op("coop")
	reject("feed")
	now+=179
	reject("open_coop")
	now+=1
	op("open_coop")
	reject("feed")
	harvest(3,2)
	op("feed")
	reject("feed")
	now+=1799
	reject("collect")
	now+=1
	op("collect")
	reject("collect")
	assert(state.farm.eggs==2 and state.farm.laid==2)
	var balance:int=state.coins
	op("sell_eggs")
	assert(state.coins==balance+72)
	reject("claim",5)
	op("claim",4)
	assert(state.level==5 and state.farm.new_orders==0)
	for i in range(8):
		op("buy",3)
	crop(20)
	crop(24)
	op("pickaxe")
	reject("pickaxe")
	op("land",20)
	var power:int=state.energy
	op("gather",16*64+32+69)
	assert(state.energy==power-2)
	harvest(0,4)
	harvest(1,3)
	harvest(2,1)
	for i in range(3):
		reject("claim",5)
		op("deliver",i)
	assert(state.farm.orders==5 and state.farm.new_orders==3)
	crop(22)
	op("claim",5)
	assert(state.level==6)
	harvest(4,1)
	op("feed")
	reject("claim",6)
	for i in range(40):
		var crop_id:=i/8
		if not state.farm.water:
			op("refill")
		op("buy",[0,1,2,5,6][crop_id])
		op("sow%d"%crop_id,i)
		op("water",i)
	if DisplayServer.get_name()!="headless":
		var main=load("res://main.tscn").instantiate()
		main.disk=disk
		root.add_child(main)
		main.summary()
		await process_frame
		var view=main.get_child(-1)
		for y in range(34,38):
			for x in range(26,30):
				assert(view.world.grid.is_point_solid(Vector2i(x,y)))
		assert(view.world.route(Vector2i(30,35)))
		view.world.path.clear()
		view.world.zoom_at(view.center,0.78/view.world.zoom)
		main.state.reduced=true
		await process_frame
		await process_frame
		assert(view.hen.visible and view.hen.frame==0)
		main.state.reduced=false
		view.peck_time=0.55
		await process_frame
		await process_frame
		assert(view.hen.frame>0)
		await shot("nivel6")
		view.dialog("Gallinero")
		await shot("gallinero")
		view.dialog("Mercado")
		await shot("mercado6")
		view.dialog("Construir")
		await shot("construir6")
	print("PASS: migration 4-6, timed coop, eggs, no duplicate, pick, orders and tomato")
	quit()

