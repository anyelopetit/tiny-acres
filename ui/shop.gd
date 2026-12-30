extends "res://ui/kit.gd"

const Cat=preload("res://core/catalog.gd")
var farm
var crop:String
var quantity:=1
var selling:=false
var seeds:=false
var notice:=""
var product:TextureRect

func open(view,title:String):
	farm=view
	seeds=title=="Semillas"
	selling=false
	select(farm.selected)
	present(farm.host.state.reduced)

func select(id:String):
	crop=id
	quantity=1
	notice=""
	render()

func render():
	clear()
	if seeds: seed_box()
	else: market()
	header("Semillas" if seeds else "Mercado",farm.game.s.coins)

func locked(id:String)->bool:
	return Cat.CROPS.has(id) and farm.game.s.level<Cat.CROPS[id].level

func stock(id:String)->int:
	if not selling and Cat.CROPS.has(id): return farm.game.s.seeds.get(id,0)
	return farm.game.item(id)

func seed_box():
	wood(Rect2(72,84,816,381))
	panel(Rect2(91,127,778,207),"733913")
	var i:=0
	for id in Cat.CROPS:
		var x:=103+i*152
		var y:=135 if id!=crop else 119
		var rect:=Rect2(x,y,145,196)
		var b:=button("",rect,select.bind(id),"ffdb84" if id==crop else "ac602c")
		b.tooltip_text=farm.Names[id]
		icon("packet",Rect2(x+4,y+16,137,155),locked(id))
		icon(id,Rect2(x+38,y+72,69,66),locked(id))
		if id==crop and not farm.host.state.reduced: Finish.pulse(stage.get_child(-1))
		label(farm.Names[id],Rect2(x,y+1,145,31),22,Ink if id==crop else Paper)
		var caption:="Nv. %d"%Cat.CROPS[id].level if locked(id) else "× %d"%stock(id)
		panel(Rect2(x+25,y+154,95,35),Green if id==crop else Ink,"ffbe53",11,2)
		label(caption,Rect2(x+25,y+153,95,35),21,Paper)
		i+=1
	wood(Rect2(82,335,796,28))
	panel(Rect2(91,360,778,88),Paper)
	var data:Dictionary=Cat.CROPS[crop]
	icon(crop,Rect2(108,372,60,60))
	label(farm.Names[crop],Rect2(166,371,165,35),27)
	label("Tienes %d"%stock(crop),Rect2(165,405,165,28),20)
	picture(Art.badge(1),Rect2(343,383,36,40))
	label("%d min"%(data.time/60) if data.time%60==0 else "%d s"%data.time,Rect2(378,377,91,50),23)
	label("+%d XP"%data.xp,Rect2(491,377,104,50),24)
	if locked(crop): button("Nivel %d"%data.level,Rect2(607,376,246,54),hide,Green,false)
	elif stock(crop)>0: button("Sembrar",Rect2(607,376,246,54),use_seed)
	else: button("Ir al mercado",Rect2(607,376,246,54),to_market)

func to_market():
	seeds=false
	farm.page="Mercado"
	select(crop)

func use_seed():
	farm.choose(crop)
	hide()

func change_tab(sell:bool):
	selling=sell
	select(crop if Cat.CROPS.has(crop) else farm.selected)

func unit_price()->int:
	if selling: return Cat.SELL[crop]
	if Cat.CROPS.has(crop): return Cat.CROPS[crop].cost
	return Cat.MATERIAL_COST[crop]

func limit()->int:
	return stock(crop) if selling else int(farm.game.s.coins/unit_price())

func adjust(delta:int):
	quantity=clampi(quantity+delta,1,maxi(1,limit()))
	notice=""
	render()

func transact():
	var op:={"op":"sell" if selling else "buy","item":crop,"count":quantity}
	if not selling: op.kind="seed" if Cat.CROPS.has(crop) else "material"
	if farm.send(op):
		notice=("Vendiste " if selling else "Compraste ")+str(quantity)+" · "+farm.Names[crop]
		quantity=1
	else: notice=farm.info.text
	if farm.frozen: hide()
	else: render()

func rescue():
	if farm.send({"op":"rescue"}): select(Cat.START_SEEDS.keys()[0])
	else: hide()

func market():
	wood(Rect2(70,91,820,377))
	panel(Rect2(87,129,483,247),"ffdb91")
	for i in 10:
		panel(Rect2(87+i*48,125,49,49),"dd482c" if i%2==0 else Paper,Ink,12,2)
	icon("merchant",Rect2(76,188,202,202))
	wood(Rect2(80,363,492,92))
	var ids:Array=Cat.SELL.keys() if selling else Cat.CROPS.keys()+Cat.MATERIAL_COST.keys()
	for i in ids.size():
		var id:String=ids[i]
		var x:=267+74*(i%4)
		var y:=184+89*(i/4)
		var b:=button("",Rect2(x,y,72,81),select.bind(id),"ffdb84" if id==crop else Paper)
		b.tooltip_text=farm.Names[id]
		icon(id,Rect2(x+10,y+4,53,49),locked(id))
		label("Nv. %d"%Cat.CROPS[id].level if locked(id) else "×%d"%stock(id),Rect2(x,y+52,72,24),19)
	panel(Rect2(105,382,444,53),"713516","f7b553")
	label(notice if notice!="" else ("Elige qué vender" if selling else "Elige semillas o materiales"),Rect2(110,383,435,48),22,Paper)
	panel(Rect2(580,123,290,328),Paper)
	button("Comprar",Rect2(585,120,140,49),change_tab.bind(false),Paper if selling else Green)
	button("Vender",Rect2(725,120,140,49),change_tab.bind(true),Green if selling else Paper)
	product=picture(item_texture(crop),Rect2(594,182,88,88))
	if not farm.host.state.reduced: Finish.pulse(stage.get_child(-1))
	label(farm.Names[crop],Rect2(680,182,175,35),26)
	picture(Art.sprite(0,true),Rect2(691,222,32,32))
	label("%d c/u"%unit_price(),Rect2(720,219,122,38))
	label(("Semillas" if not selling and Cat.CROPS.has(crop) else "En mochila")+" · %d"%stock(crop),Rect2(585,272,280,31),21)
	button("−",Rect2(601,309,60,49),adjust.bind(-1),Green,quantity>1)
	label(str(quantity),Rect2(662,309,124,49),28)
	button("+",Rect2(788,309,60,49),adjust.bind(1),Green,quantity<limit() and not locked(crop))
	var caption:=("Vender" if selling else "Comprar")+" · %d oro"%(unit_price()*quantity)
	if limit()==0: caption="Sin existencias" if selling else "Falta oro"
	if locked(crop): caption="Nivel %d"%Cat.CROPS[crop].level
	button(caption,Rect2(596,375,257,57),transact,Green,not locked(crop) and quantity<=limit())
	if farm.game.can_rescue(): button("Pedir ayuda",Rect2(282,470,191,51),rescue)
	elif not selling and Cat.CROPS.has(crop) and stock(crop)>0:
		button("Usar semillas",Rect2(281,470,193,51),use_seed)
