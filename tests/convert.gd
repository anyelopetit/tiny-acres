extends "res://tests/level10.gd"
## Recorre una campaña 0.2 entera y convierte la partida tras cada orden.
const Convert=preload("res://convert.gd")
const Game=preload("res://core/game.gd")
const Save=preload("res://core/save.gd")
const Bot=preload("res://core_tests/bot.gd")
const ROUTE=[Vector2i(2,3),Vector2i(2,4),Vector2i(1,3),Vector2i(1,4)]
var count:=0
var steps:=0
var finished:=[]
var file:=Save.new("user://test_convert.json")

# "nivel10" es el último paso del recorrido, antes de que la prueba base termine.
func screen(id:String,_page:=""):
	if id=="nivel10":
		await menu()

func op(key:String,i:=0):
	super(key,i)
	if key in ["buy","refill","sell"]:
		return
	# Sembrar, regar y cosechar se repiten miles de veces: se comprueba una de cada cinco.
	steps+=1
	if (key.begins_with("sow") or key in ["water","pick"]) and steps%5!=0:
		return
	check(key)

func check(key:String):
	var before:=JSON.stringify(state)
	var g=Convert.convert(state,now)
	assert(g!=null,key)
	assert(JSON.stringify(state)==before,"la original no cambia")
	count+=1
	var f:Dictionary=state.farm
	assert([g.s.level,g.s.xp,g.s.coins,g.s.water,g.s.axe,g.s.pick]==[int(state.level),int(state.xp),int(state.coins),int(f.water),int(f.axe),int(f.pickaxe)],key)
	for pair in [["wood",f.wood],["stone",f.stone],["egg",f.eggs],["flour",f.flour],["bread",f.bread]]:
		assert(g.item(pair[0])==int(pair[1]),"%s %s"%[key,pair])
	assert(g.s.sectors.size()==f.lots.size() and g.active_crops()==f.beds.filter(func(b): return b[0]>=0).size())
	var ripe:=0
	for k in g.s.plots:
		if g.plot_state(Game.cell_of(k))=="ripe": ripe+=1
	assert(ripe==f.beds.filter(func(b): return b[0]>=0 and b[1]>0 and b[1]<=now).size(),"mismos cultivos listos")
	for kind in Convert.SITES:
		var keys:Array=Convert.SITES[kind]
		var there:bool=g.s.placed.values().any(func(b): return b.kind==kind)
		assert(there==(f[keys[0]]>0 or f[keys[1]]>0),"%s %s"%[key,kind])
	# Todo se puede pisar o alcanzar desde la casa, y nada se solapa.
	var used:={}
	var solid:Dictionary=g._solid_cells()
	var reach:=Game.Map.flood(Game.Map.EXIT,func(c:Vector2i)->bool: return g.owns(c) and not solid.has(c))
	for uid in g.s.placed:
		var b:Dictionary=g.s.placed[uid]
		assert(reach.has(Game.front_of(b)),"%s sin acceso"%b.kind)
		for c in Game._cells(Game.rect_of(b)):
			assert(not used.has(c) and g.obstacle_at(c)=="" and not g.house_rect().has_point(c),str(c))
			used[c]=true
	for k in g.s.plots:
		assert(not used.has(Game.cell_of(k)) and g.obstacle_at(Game.cell_of(k))=="" and reach.has(Game.cell_of(k)),k)
	assert(file.write(g.s)==OK and Game.from_state(file.read().state).s==g.s,"se guarda y se recupera")
	if key=="claim" and int(state.level) in [1,2,9,10] and not int(state.level) in finished:
		finished.append(int(state.level))
		finish(g)

## La partida convertida se puede terminar con las reglas nuevas.
func finish(g):
	var b=Bot.new(g,now,ROUTE)
	match int(g.s.level):
		1:
			b.clear_kind("tree",2)
			b.clear_kind("rock",2)
			b.grow("carrot",5)
			b.do({"op":"sell","item":"carrot","count":5})
			b.finish_level()
			assert(g.s.level==2)
			return
		2:
			b.play_2_to_10()
		_:
			var uids:={}
			for uid in g.s.placed: uids[g.s.placed[uid].kind]=uid
			if g.s.level==9:
				b.earn(g.sector_price())
				for id in range(64):
					var c:=Vector2i(id%8,id/8)
					if g.goal_value("sectors")<4 and g.can_buy_sector(c)=="":
						b.do({"op":"buy_sector","sx":c.x,"sy":c.y})
				for i in 3-g.stat("specials"):
					b.need_bread(uids.coop,uids.mill,uids.oven,2,2)
					while g.item("tomato")<2: b.grow("tomato",2)
					b.do({"op":"deliver_special"})
				b.finish_level()
			if g.s.house<5: b.house()
			if not uids.has("stand"): b.build("stand")
			b.need_bread(uids.coop,uids.mill,uids.oven,5,0)
			for i in ["tomato","corn"]:
				if g.item(i)<5: b.grow(i,5-g.item(i))
			b.do({"op":"deliver_basket"})
			b.finish_level()
	assert(b.rejected.is_empty(),str(b.rejected))
	assert(g.s.trophy,"termina desde el nivel %d"%finished.back())

func menu():
	assert(Convert.convert({},now)==null and Convert.convert({"seed":3},now)==null)
	assert(finished==[1,2,9,10],str(finished))
	# Con adornos colocados y guardados.
	var model:=state.duplicate(true)
	model.farm.placed={"1553":0,"1554":2,"1555":3,"1556":4}
	model.farm.stash=[2,0,1,0]
	var g=Convert.convert(model,now)
	assert(g.s.stored=={"fence":3,"flowers":2,"bench":1},str(g.s.stored))
	# Desde el menú, con una campaña ya empezada.
	var main=load("res://main.tscn").instantiate()
	main.disk=disk
	var original:Dictionary=disk.restore().farm
	root.add_child(main)
	await process_frame
	main.new_campaign()
	main.get_child(-1).leave()
	await process_frame
	main.old_farm()
	main.confirm_convert()
	main.convert_farm()
	var view=main.get_child(-1)
	assert(view.game.s.level==10 and view.game.s.trophy)
	assert(FileAccess.file_exists(main.campaign_save.path+".old"),"la campaña anterior se archiva")
	assert(disk.restore().farm==original,"la 0.2 sigue intacta")
	if DisplayServer.get_name()!="headless":
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/convert.png")
	print("PASS: %d conversiones, partidas 0.2 terminadas desde los niveles %s"%[count,finished])
