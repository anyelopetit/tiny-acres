extends "res://tests/level6.gd"

func run():
	state=preload("res://game.gd").initial()
	state.seed=4242
	state.level=6
	state.xp=440
	state.coins=3000
	state.farm=R.fresh(now)
	var f:Dictionary=state.farm
	R.upgrade(f)
	f.house=2
	f.coop=1
	f.axe=2
	f.pickaxe=2
	f.wood=110
	f.stone=77
	f.lots.append_array([19,20])
	f.cleared.fill(true)
	f.beds.resize(40)
	for key in R.FINAL_STATE:
		f.erase(key)
	for key in R.MILL_STATE:
		f.erase(key)
	assert(disk.save(state))
	state=disk.restore()
	assert(state.farm.beds.size()==80 and state.farm.beds[2][0]==0)
	for i in range(3):
		op("water",i)
	now+=60
	for i in range(3):
		op("pick",i)
	reject("mill")
	op("build",2)
	now+=900
	op("finish")
	op("mill")
	reject("mill")
	now+=599
	reject("open_mill")
	now+=1
	op("open_mill")
	reject("grind")
	harvest(2,9)
	for i in range(3):
		op("grind")
		reject("grind")
		now+=599
		reject("flour")
		now+=1
		op("flour")
		reject("flour")
	var cash:int=state.coins
	op("sell_flour")
	assert(state.coins==cash+240 and state.farm.milled==3)
	reject("sell_flour")
	reject("claim",6)
	reject("axe3")
	harvest(4,17)
	op("sell",4)
	op("claim",6)
	reject("gather",R.LOGS[0])
	op("axe3")
	reject("axe3")
	var energy:int=state.energy
	for id in R.LOGS:
		op("gather",id)
		reject("gather",id)
	assert(state.energy==energy-12)
	harvest(4,32)
	op("sell",4)
	reject("claim",7)
	op("land",26)
	op("claim",7)
	assert(state.level==8 and state.xp>=1010)
	reject("claim",8)
	op("build",3)
	now+=2700
	op("finish")
	assert(state.farm.house==4)
	reject("oven")
	for i in range(5):
		op("buy",3)
	for i in range(15):
		op("buy",4)
	op("oven")
	now+=1199
	reject("open_oven")
	now+=1
	op("open_oven")
	reject("bake")
	harvest(3,2)
	harvest(2,12)
	for i in range(4):
		if i%2==0:
			op("feed")
			now+=1800
			op("collect")
		op("grind")
		now+=600
		op("flour")
		op("bake")
		reject("bake")
		now+=1199
		reject("bread")
		now+=1
		op("bread")
		reject("bread")
	assert(state.farm.baked==4)
	cash=state.coins
	op("sell_bread")
	assert(state.coins==cash+620)
	harvest(4,11)
	for i in range(10):
		op("fair",i)
		reject("fair",i)
	reject("fair",10)
	now+=604800
	op("fair",0)
	assert(state.farm.fair==1)
	for i in range(56):
		op("buy",[0,1,2,5,6][i%5])
		op("sow%d"%(i%5),i)
		if not state.farm.water:
			op("refill")
		op("water",i)
	if DisplayServer.get_name()!="headless":
		var main=load("res://main.tscn").instantiate()
		main.disk=disk
		root.add_child(main)
		main.summary()
		await process_frame
		var view=main.get_child(-1)
		var w=view.world
		for pos in view.BED:
			assert(not w.grid.is_point_solid(w.cell(pos)) and w.route(w.cell(pos),true),str(w.cell(pos)))
		w.path.clear()
		await shot("nivel8")
		view.tap_world(w.iso(R.MILL.get_center()))
		assert(view.current_page=="Molino")
		await shot("molino")
		view.dialog("Construir")
		await shot("construir8")
		for page in ["Horno","Feria de práctica","Misiones"]:
			view.dialog(page)
			await shot(page.split(" ")[0].to_lower()+"8")
	print("PASS: migration 6-8, mill, flour, axe III, sectors, C4 and 56 reachable beds")
	quit()
