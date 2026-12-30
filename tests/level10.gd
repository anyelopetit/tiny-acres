extends "res://tests/level6.gd"

# Run the real economy from the first radishes. Only waiting uses a test clock.
func op(key:String,i:=0):
	var next:=R.apply(state,key,i,now,state.revision)
	assert(not next.is_empty(),"%s %d, level %d, cash %d, xp %d"%[key,i,state.level,state.coins,state.xp])
	state=next
	if key in ["claim","finish","special","stall","open_stall","offer"]:
		assert(disk.save(state))
		state=disk.restore()
		assert(state.revision==next.revision)

func materials(wood:int,stone:int):
	for i in range(wood):
		op("buy",3)
	for i in range(stone):
		op("buy",4)

func house():
	var level:int=state.farm.house
	var cost:Array=R.COSTS[level]
	materials(cost[1],cost[2])
	op("build",level)
	now+=cost[3]-1
	reject("finish")
	now+=1
	op("finish")

func eggs():
	op("feed")
	now+=1800
	op("collect")

func loaves(count:int):
	harvest(2,3*count)
	for i in range(count):
		op("grind")
		now+=600
		op("flour")
		op("bake")
		now+=1200
		op("bread")

func screen(id:String,page:=""):
	if DisplayServer.get_name()=="headless":
		return
	assert(disk.save(state))
	var main=load("res://main.tscn").instantiate()
	main.disk=disk
	root.add_child(main)
	main.summary()
	await process_frame
	var view=main.get_child(-1)
	var w=view.world
	if page!="":
		view.dialog(page)
	if id=="nivel10":
		for pos in view.BED:
			assert(not w.grid.is_point_solid(w.cell(pos)) and w.route(w.cell(pos),true),str(w.cell(pos)))
		w.path.clear()
		assert(w.grid.is_point_solid(R.STALL.get_center()))
	await shot(id)
	if id=="nivel10":
		view.tap_world(w.iso(R.STALL.get_center()))
		assert(view.current_page=="Puesto")
		await shot("puesto10")
	main.queue_free()
	await process_frame

func run():
	reach_four()
	for i in range(4):
		crop(20)
	house()
	materials(12,4)
	op("coop")
	now+=180
	op("open_coop")
	harvest(3,1)
	eggs()
	op("claim",4)
	for i in range(2):
		crop(26)
	materials(8,0)
	op("pickaxe")
	op("land",20)
	harvest(0,4)
	harvest(1,3)
	harvest(2,1)
	for i in range(3):
		op("deliver",i)
	op("claim",5)
	harvest(4,8)
	op("sell",4)
	harvest(4,24)
	op("sell",4)
	house()
	materials(20,12)
	op("mill")
	now+=600
	op("open_mill")
	harvest(2,9)
	for i in range(3):
		op("grind")
		now+=600
		op("flour")
	op("claim",6)
	materials(0,10)
	op("axe3")
	for id in R.LOGS:
		op("gather",id)
	op("land",26)
	harvest(4,32)
	op("sell",4)
	op("claim",7)
	var legacy:=state.duplicate(true)
	for k in R.FINAL_STATE:
		legacy.farm.erase(k)
	legacy.farm.beds.resize(56)
	legacy.farm.placed[str(38+34*64)]=3
	legacy.farm.placed[str(39+34*64)]=4
	assert(R.valid(legacy.farm))
	R.upgrade(legacy.farm)
	assert(legacy.farm.stash[3]==1 and legacy.farm.beds.size()==80 and R.valid(legacy.farm))
	reject("special")
	reject("claim",8)
	house()
	materials(25,15)
	op("oven")
	now+=1200
	op("open_oven")
	harvest(3,16)
	for i in range(9):
		eggs()
	loaves(4)
	harvest(4,30)
	op("sell",4)
	op("claim",8)
	assert(state.level==9)
	reject("stall")
	reject("special")
	harvest(4,13)
	loaves(2)
	await screen("entrega9","Misiones")
	for i in range(3):
		var before:int=state.coins
		op("special",i)
		assert(state.coins==before+795)
		reject("special",i)
	reject("special",3)
	reject("claim",9)
	op("land",34)
	harvest(4,42)
	op("claim",9)
	assert(state.level==10 and state.xp>=2050)
	reject("stall")
	await screen("obras10","Construir")
	op("sell",4)
	house()
	materials(30,20)
	op("stall")
	reject("stall")
	now+=1799
	reject("open_stall")
	now+=1
	op("open_stall")
	reject("claim",10)
	harvest(4,7)
	loaves(5)
	harvest(2,3)
	op("grind")
	op("feed")
	await screen("produccion10")
	await screen("cesta10","Misiones")
	var cash:int=state.coins
	op("claim",10)
	assert(state.coins==cash+500 and state.farm.trophy==1 and state.level==10)
	reject("claim",10)
	op("offer",4)
	reject("offer",3)
	assert(state.farm.stock[4]==0)
	for i in range(80):
		op("buy",[0,1,2,5,6][i%5])
		op("sow%d"%(i%5),i)
		if not state.farm.water:
			op("refill")
		op("water",i)
	await screen("nivel10")
	print("PASS: fresh farm to trophy, migration, special orders, C5, stall, 80 beds and continued play")
	quit()
