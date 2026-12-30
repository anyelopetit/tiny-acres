extends "res://ui/kit.gd"

const Goods={"harvest_radish":"radish","harvest_carrot":"carrot","harvest_corn":"corn","harvest_tomato":"tomato","clear_rock":"stone",
	"clear_tree":"wood","clear_log":"wood","made_egg":"egg","made_flour":"flour","made_bread":"bread"}
const Symbols={"water":1,"sold_radish":0,"axe":3,"pick":4,"sectors":2,"has_stand":13,
	"basket":6,"built_fence":11,"specials":15,"orders":14,"daily":10,"orders_since_5":14}
const Daily=preload("res://ui/daily.gd")
var farm
var today:=false

func meter(rect:Rect2,current:int,goal:int):
	panel(rect,"d5ae76","a07348",7,2)
	if current>0:
		var fill:=rect.grow(-2)
		fill.size.x=maxf(4,fill.size.x*minf(1,float(current)/goal))
		var bar:Panel=panel(fill,"62a442","467e32",5,0)
		if not farm.host.state.reduced:
			bar.scale.x=0
			bar.create_tween().tween_property(bar,"scale:x",1.0,0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func open(view):
	farm=view
	today=farm.game.tasks_ready() and not farm.game.mission().can_claim
	render()
	present(farm.host.state.reduced)

func flip():
	today=not today
	render()

func claim():
	if not visible or not farm.game.mission().can_claim: return
	if farm.send({"op":"claim"}): render()
	else: hide()

func render():
	clear()
	var m:Dictionary=farm.game.mission()
	var s:Dictionary=farm.game.s
	panel(Rect2(65,85,830,395),"944923",Ink,27,5)
	for x in [79,481]:
		panel(Rect2(x,96,400,372),"e7bb78","8e4924",20)
		panel(Rect2(x,94,400,363),Paper,"d69a50",18)
	for y in [149,222,295,368]:
		panel(Rect2(459,y,42,15),"ffca55",Ink,7)
	header("Misiones",s.coins)
	button("Mi nivel" if today else "Hoy",Rect2(655,54,140,48),flip,"ffdb84",true,22)
	if not today and farm.game.tasks_ready(): panel(Rect2(783,48,20,20),"f33d21","ffda60",10,3)
	if today:
		Daily.render(self)
		return
	label("Nivel %d"%s.level,Rect2(110,121,330,42),32,"285a32")
	var y:=174
	for g in m.goals:
		var rect:=Rect2(100,y,60,60)
		if Goods.has(g.id): icon(Goods[g.id],rect)
		elif Symbols.has(g.id): picture(Art.sprite(Symbols[g.id],true),rect)
		else:
			var building:=AtlasTexture.new()
			building.atlas=farm.Houses
			var index:int=g.need if g.id=="house" else 6+["has_coop","has_mill","has_oven"].find(g.id)
			building.region=farm.V.region(index,224,5)
			picture(building,rect)
		label(farm.Names[g.id],Rect2(158,y,287,32),22)
		meter(Rect2(170,y+39,190,15),g.have,g.need)
		label("%d/%d"%[g.have,g.need],Rect2(362,y+30,82,31),21,"357631" if g.have>=g.need else Ink)
		y+=83
	label("Nivel %d"%(s.level+1) if m.xp_needed else "Último nivel",Rect2(505,119,344,44),30,"285a32")
	if m.xp_needed:
		meter(Rect2(538,172,283,20),s.xp,m.xp_needed)
		label("%d / %d XP"%[s.xp,m.xp_needed],Rect2(510,196,340,32))
	else:
		picture(Art.sprite(15,true),Rect2(638,157,84,78))
	panel(Rect2(520,240,320,89),"ffdf94","cc883e")
	label("Premio recibido" if m.claimed else "Recompensa",Rect2(523,244,314,34),23)
	picture(Art.sprite(0,true),Rect2(557,280,37,37))
	label("+%d"%m.coins,Rect2(595,279,91,37),25)
	label("+%d XP"%m.xp if m.xp else "Trofeo",Rect2(686,279,140,37),25)
	if m.can_claim:
		button("Reclamar",Rect2(547,355,265,61),claim)
	else:
		var hint:="Completa los objetivos"
		if m.claimed: hint="Faltan %d XP"%maxi(0,m.xp_needed-s.xp) if m.xp_needed else "Pronto habrá más niveles"
		label(hint,Rect2(506,338,346,37),22)
		button("Volver a la granja",Rect2(548,379,263,53),hide)
