extends RefCounted
## Guía del jugador: qué hacer ahora, a dónde lleva cada objetivo y qué trae cada nivel.

const Cat=preload("res://core/catalog.gd")
const Map=preload("res://core/world_map.gd")
const Art=preload("res://catalogs/art.gd")
const V=preload("res://catalogs/visual.gd")
const Houses=preload("res://assets/houses.png")
const Garden=preload("res://assets/decorations/garden.png")
const Props=preload("res://props.gd")
const Works=["coop","mill","oven","stand"]
const Decor=["fence","path","flowers","bench"]
const Makers={"made_egg":"coop","made_flour":"mill","made_bread":"oven"}
## Novedades que no están en las tablas del catálogo: nivel, nombre e icono.
const Features={"orders":[Cat.ORDER_LEVEL,"Pedidos",14],"daily":[Cat.TASK_LEVEL,"Tareas diarias",10],
	"drag":[Cat.DRAG_LEVEL,"Regar en fila",1],"specials":[9,"Entregas especiales",15]}

## Duración corta: 45 s, 12 min, 3 h 20.
static func brief(seconds:int)->String:
	if seconds<60: return "%d s"%maxi(1,seconds)
	var minutes:=ceili(seconds/60.0)
	if minutes<60: return "%d min"%minutes
	return "%d h"%(minutes/60) if minutes%60==0 else "%d h %02d"%[minutes/60,minutes%60]

## Segundos hasta recuperar esa cantidad de energía.
static func energy_wait(game,amount:int)->int:
	return maxi(0,amount*Cat.ENERGY_SECONDS-(game.s.time-game.s.energy_at))

static func resource(game,index:int)->String:
	var s:Dictionary=game.s
	match index:
		0: return "Oro · Vende tu cosecha en Mercado o entrega Pedidos"
		1:
			var missing:int=game.energy_max()-s.energy
			return "Energía · Despeja el terreno con ella. "+("Está completa" if missing<=0 else "Completa en "+brief(energy_wait(game,missing)))
	return "Agua · Riega los cultivos. Recarga gratis en Acciones"

## Siguiente paso según lo que hay en la finca.
static func hint(farm)->String:
	var s:Dictionary=farm.game.s
	var found:={}
	for key in s.plots: found[farm.game.plot_state(farm.Game.cell_of(key))]=true
	var seeds:int=s.seeds.get(farm.selected,0)
	var crop:="%s ×%d"%[farm.Names[farm.selected],seeds]
	if found.has("ripe"): return "Toca los cultivos listos para cosecharlos"
	if found.has("dry"): return "Toca los cultivos con gota para regarlos" if s.water>0 else "Sin agua · Recárgala gratis en Acciones"
	if seeds==0: return "Sin semillas de %s · Compra más en Mercado"%farm.Names[farm.selected]
	if found.has("tilled"): return "%s · Toca un surco vacío para sembrar"%crop
	return "%s · Toca el suelo para labrar"%crop

static func missing(m:Dictionary)->Dictionary:
	for g in m.goals:
		if g.have<g.need: return g
	return {}

static func caption(farm,m:Dictionary)->String:
	if m.can_claim: return "¡Cobra tu misión!"
	if m.claimed: return "Faltan %d XP"%maxi(0,m.xp_needed-farm.game.s.xp) if m.xp_needed else ""
	var g:=missing(m)
	return "%s: %s %d/%d"%["Falta" if m.xp_needed and farm.game.s.xp>=m.xp_needed else "Meta",farm.Names[g.id],g.have,g.need]

## Lleva al lugar donde se cumple un objetivo o se prueba una novedad.
static func go(farm,id:String,need:=1):
	farm.rest()
	if farm.animation!="" or not farm.route.is_empty() or farm.frozen: return
	farm.journal.hide()
	farm.mode({})
	var kind:=id.get_slice("_",1)
	if Cat.CROPS.has(id): return market(farm,id,false)
	if id.begins_with("sold_"): return market(farm,kind,true) if farm.game.item(kind)>0 else grow(farm,kind)
	if id.begins_with("harvest_"): return grow(farm,kind)
	if id.begins_with("clear_"): return clear(farm,kind)
	match id:
		"water": grow(farm,farm.selected)
		"sectors": land(farm)
		"orders","orders_since_5": farm.show_page("Pedidos")
		"specials","basket":
			farm.show_page("Pedidos")
			farm.workshop.choose(farm.game.s.orders.size()+int(id=="basket"))
		"daily":
			farm.show_page("Misiones")
			farm.journal.today=true
			farm.journal.render()
		"drag": farm.show_page("Acciones")
		_:
			if Makers.has(id):
				for uid in farm.game.s.placed:
					if farm.game.s.placed[uid].kind==Makers[id]:
						farm.target=farm.Game.rect_of(farm.game.s.placed[uid]).position
						farm.show_page("Edificio")
						return
			farm.show_page("Construir")
			farm.workshop.find(Makers.get(id,"%s%d"%[id,need] if id in ["axe","pick"] else id.trim_prefix("has_").trim_prefix("built_")))

static func market(farm,crop:String,selling:bool):
	farm.show_page("Mercado")
	farm.shop.selling=selling
	farm.shop.select(crop)

static func grow(farm,crop:String):
	var near:={}
	for key in farm.game.s.plots:
		var c:Vector2i=farm.Game.cell_of(key)
		var state:String=farm.game.plot_state(c)
		if state=="tilled" or farm.game.s.plots[key].crop==crop: near[state]=c
	var name:String=farm.Names[crop]
	if near.has("ripe"): farm.point_at(near.ripe,"%s · Toca para cosechar"%name)
	elif near.has("dry"): farm.point_at(near.dry,"%s · Toca para regar"%name)
	elif near.has("growing"): farm.point_at(near.growing,"%s · Está creciendo"%name)
	elif farm.game.s.seeds.get(crop,0)==0: market(farm,crop,false)
	elif farm.game.active_crops()>=Cat.CROP_LIMIT[farm.game.s.level]: farm.message("Límite de cultivos · Cosecha para sembrar más")
	else:
		farm.choose(crop)
		if near.has("tilled"): return farm.point_at(near.tilled,"%s · Toca el surco para sembrar"%name)
		var free:=nearest(farm,func(c): return farm.game.walkable(c) and farm.game.obstacle_at(c)=="" and farm.game.placed_at(c)=="" and not farm.game.s.plots.has(farm.Game.key(c)) and c!=Map.EXIT)
		if free.x<0: clear(farm,"weed")
		else: farm.point_at(free,"%s · Toca aquí para labrar y sembrar"%name)

## Casilla propia más cercana que cumple la condición y a la que se puede llegar.
static func nearest(farm,test:Callable)->Vector2i:
	var spots:=[]
	for key in farm.game.s.sectors:
		var start:Vector2i=farm.Game.cell_of(key)*Map.SECTOR
		for i in Map.SECTOR*Map.SECTOR:
			var c:=start+Vector2i(i%Map.SECTOR,i/Map.SECTOR)
			if test.call(c): spots.append(c)
	spots.sort_custom(func(a,b): return farm.player.distance_squared_to(a)<farm.player.distance_squared_to(b))
	for c in spots.slice(0,12):
		if not farm.game.path(farm.player,c).is_empty(): return c
	return Vector2i(-1,-1)

static func clear(farm,kind:String):
	var c:=nearest(farm,func(at): return farm.game.obstacle_at(at)==kind)
	if c.x<0: farm.message("No queda ninguno cerca · Compra otro terreno")
	else: farm.point_at(c,"Toca aquí para despejar · %d de energía"%farm.game.clear_cost(c))

static func land(farm):
	var best:=Vector2i(-1,-1)
	for x in range(1,7):
		for y in range(1,7):
			var sector:=Vector2i(x,y)
			if farm.game.can_buy_sector(sector) in ["","no_coins"] and (best.x<0 or sector.distance_squared_to(Vector2i(4,4))<best.distance_squared_to(Vector2i(4,4))): best=sector
	if best.x<0: farm.message("Los terrenos se compran desde el nivel 3")
	else: farm.point_at(best*Map.SECTOR+Vector2i.ONE*4,"Toca este terreno para comprarlo · %d oro"%farm.game.sector_price())

## Lo que se abre justo en ese nivel.
static func unlocks(level:int)->Array:
	var list:=[]
	for table in [Cat.CROPS,Cat.TOOLS,Cat.BUILDINGS]:
		for id in table:
			if table[id].level==level: list.append(id)
	for i in range(1,Cat.HOUSE.size()):
		if Cat.HOUSE[i].level==level: list.push_front("house")
	for id in Features:
		if Features[id][0]==level: list.append(id)
	return list

static func title(farm,id:String)->String:
	return Features[id][1] if Features.has(id) else "Casa" if id=="house" else farm.Names[id]

static func open(farm,id:String):
	if Cat.TOOLS.has(id):
		farm.show_page("Construir")
		farm.workshop.find(id)
	else: go(farm,id)

## Dibuja una novedad en cualquier pantalla de ui/kit.gd. stage_id es la etapa de la casa.
static func thumbnail(book,id:String,r:Rect2,stage_id:=0):
	if Cat.CROPS.has(id): return book.icon(id,r)
	if Features.has(id): return book.picture(Art.sprite(Features[id][2],true),r)
	if Cat.TOOLS.has(id): return book.picture(Art.sprite(3 if Cat.TOOLS[id].tool=="axe" else 4,true),r)
	if id=="fountain":
		var c:=r.get_center()
		book.panel(Rect2(c-Vector2(34,5),Vector2(68,34)),"66bee6","9b8360",16,5)
		book.panel(Rect2(c-Vector2(6,20),Vector2(12,30)),"eedab5","987853",5)
		book.panel(Rect2(c-Vector2(12,27),Vector2(24,16)),"90ddfc","567984",8)
		return
	var tex:=AtlasTexture.new()
	if id=="house" or id in Works:
		tex.atlas=Houses
		tex.region=V.region(stage_id if id=="house" else 6+Works.find(id),224,5)
	elif id in ["fence","bench"]:
		var f:=Props.frame(id,0)
		tex.atlas=Props.ISOMETRIC
		tex.region=Rect2(f%6*64+8,f/6*48+4,48,44)
	else:
		tex.atlas=Garden
		tex.region=Rect2(Decor.find(id)*48,0,48,48)
	tex.filter_clip=true
	book.picture(tex,r)

static func house_stage(level:int)->int:
	for i in range(Cat.HOUSE.size()-1,0,-1):
		if Cat.HOUSE[i].level<=level: return i
	return 0
