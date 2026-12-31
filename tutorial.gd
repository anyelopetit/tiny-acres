extends "res://welcome.gd"
const Map=preload("res://core/world_map.gd")
const Cat=preload("res://core/catalog.gd")
var farm
var marker:String
var phase:=""
var stamp:=""
var market:=false
var old_zoom:float
var old_focus:Vector2
var arrows:Array[Label]=[]

func _ready():
	add_child(stage)
	stage.size=Vector2(960,540)
	mouse_filter=MOUSE_FILTER_STOP
	old_zoom=farm.zoom
	old_focus=farm.focus
	farm.hud.hide()
	resized.connect(position_tour)
	position_tour()
	update_guide()

func position_tour():
	layout()
	farm.zoom=2.15*stage.scale.x
	farm.focus=Map.to_screen(Map.EXIT)+(size/2-stage.position-Vector2(508,305)*stage.scale)/farm.zoom
	farm.align_board()
	stamp=""

func active()->bool:
	return farm.animation!="" or not farm.route.is_empty()

func _process(_delta):
	if farm.frozen:
		finish()
		return
	var key:="%s/%s/%s/%s"%[farm.game.s.rev,farm.last if phase=="wait" else 0,market,active()]
	if stamp!=key:
		stamp=key
		update_guide()
	if not farm.host.state.reduced:
		for arrow in arrows:
			arrow.position.y=arrow.get_meta("base")+sin(Time.get_ticks_msec()/180.0)*4

func update_guide():
	arrows.clear()
	clear("tutorial")
	var game=farm.game
	var s:Dictionary=game.s
	var m:Dictionary=game.mission()
	var dry:=[]
	var ripe:=[]
	var waiting:=[]
	for c in Map.SPROUTS:
		match game.plot_state(c):
			"dry": dry.append(c)
			"ripe": ripe.append(c)
			"growing": waiting.append(c)
	if s.level>0:
		phase="reward"
		clear("reward")
		card("¡Nivel %d!"%s.level,108,337)
		picture(Art.badge(11),Rect2(432,170,90,90))
		text("Desbloqueaste la zanahoria",Rect2(283,264,388,43),26)
		text("%d XP · %d monedas"%[s.xp,s.coins],Rect2(283,310,388,38),18,DARK,false)
		action("Ir a mi granja",Rect2(278,366,398,56),finish,"62bd12",29)
		return
	var count:int=game.item("radish")
	var price:int=count*Cat.SELL.radish
	if market and count>0:
		phase="market"
		clear("market")
		card("Mercado",103,345)
		picture(Art.sprite(13,true),Rect2(432,165,90,90))
		text("%d rábanos × %d monedas"%[count,Cat.SELL.radish],Rect2(288,257,380,50))
		farm.fx.tutorial_sale=action("Vender por %d monedas"%price,Rect2(278,312,398,55),sell,"62bd12",28)
		action("Volver",Rect2(390,375,174,49),show_market.bind(false))
		return
	phase="water" if dry else ("pick" if ripe else ("wait" if waiting else ("claim" if m.can_claim else "sell")))
	if phase=="sell" and count==0:
		finish()
		return
	var data:Dictionary={
		"water":[1,"Riega los brotes","Toca los brotes marcados para regarlos.","%d / %d regados"%[Map.SPROUTS.size()-dry.size(),Map.SPROUTS.size()]],
		"wait":[2,"Ya están creciendo","Puedes cerrar el juego. Tus rábanos seguirán creciendo.","El tiempo sigue corriendo"],
		"pick":[3,"Tu primera cosecha","Toca cada rábano maduro para recogerlo.","%d / %d recogidos"%[count,Map.SPROUTS.size()]],
		"sell":[4,"Abre el mercado","Vende la cosecha para completar tu primera misión.","%d rábanos · %d monedas"%[count,price]],
		"claim":[5,"¡Misión cumplida!","Regaste, recogiste y vendiste tus primeros rábanos.","+%d XP · +%d monedas"%[m.xp,m.coins]]
	}
	var d:Array=data[phase]
	box(Rect2(16,14,247,74),"ffebbd")
	var portrait=preload("res://portrait.gd").new()
	portrait.look=farm.actor.look.duplicate()
	stage.add_child(portrait)
	portrait.crop=portrait.CLOSE
	portrait.position=Vector2(18,16)
	text("Nv. %d · %d / %d XP"%[s.level,s.xp,m.xp_needed],Rect2(85,18,170,43),22)
	box(Rect2(88,60,151,14),"70412b",DARK,7,2)
	if s.xp>0: box(Rect2(90,62,147*minf(1.0,float(s.xp)/m.xp_needed),10),"4bbfea","4bbfea",5,0)
	for i in 2:
		var x:=553+i*116
		box(Rect2(x,14,111,53),"ffebbd")
		picture(Art.sprite(i,true),Rect2(x+7,21,36,36))
		if i==0: farm.fx.tutorial_coin=stage.get_child(-1)
		text(str(s.coins) if i==0 else "%d/%d"%[s.water,Cat.WATER_MAX],Rect2(x+42,16,64,45),22)
	action("Saltar tutorial",Rect2(787,14,158,53),finish,"a35629")
	box(Rect2(24,111,317,231),"ffedbf","723414",19,5)
	box(Rect2(43,99,279,68),"ffbd4e","824109",15,4)
	box(Rect2(50,106,265,54),"18522b",DARK)
	text(d[1],Rect2(53,106,259,52),28,"fff6d2")
	text("Paso %d de 5"%d[0],Rect2(37,171,290,36))
	text(d[2],Rect2(43,204,278,78),17,DARK,false)
	box(Rect2(46,284,274,42),"efcc89","efcc89",10,0)
	text(d[3],Rect2(46,284,274,42),16,DARK,false)
	for c in (dry if dry else ripe):
		var center:=spot(c)
		var b:=action("",Rect2(center-Vector2(32,32),Vector2(64,64)),interact.bind(c),"ffdf361c")
		for state_name in ["normal","hover","pressed"]:
			b.add_theme_stylebox_override(state_name,skin("ffdf361c","fff68c",32,4))
		var arrow:=text("▼",Rect2(center-Vector2(20,75),Vector2(40,40)),28,"ffda19",false)
		arrow.add_theme_color_override("font_outline_color",Color(DARK))
		arrow.add_theme_constant_override("outline_size",5)
		arrow.set_meta("base",arrow.position.y)
		arrows.append(arrow)
	if phase!="water":
		for c in waiting:
			var plot:Dictionary=s.plots[farm.Game.key(c)]
			var seconds:int=maxi(0,plot.watered_at+Cat.CROPS[plot.crop].time-s.time)
			var rect:=Rect2(spot(c)-Vector2(30,78),Vector2(60,34))
			box(rect,"176188")
			text("%d:%02d"%[seconds/60,seconds%60],rect,20,"ffffff")
	if phase=="sell": action("Mercado",Rect2(678,434,240,62),show_market.bind(true),"62bd12",30)
	if phase=="claim": action("Reclamar premio",Rect2(678,434,240,62),claim,"62bd12",28)

func spot(c:Vector2i)->Vector2:
	return (farm.board.transform*Map.to_screen(c)-stage.position)/stage.scale-Vector2(0,19)

func interact(c:Vector2i):
	if not active(): farm.tap(c)

func show_market(value:bool):
	market=value
	stamp=""

func sell():
	if active() or not market: return
	market=false
	farm.send({"op":"sell","item":"radish","count":farm.game.item("radish")})

func claim():
	if not active() and farm.game.mission().can_claim: farm.send({"op":"claim"})

func finish():
	if active(): return
	var flag:=FileAccess.open(marker,FileAccess.WRITE)
	if flag: flag.store_string(str(farm.game.s.seed))
	farm.zoom=old_zoom
	farm.focus=old_focus
	farm.align_board()
	farm.hud.show()
	hide()
	queue_free()
