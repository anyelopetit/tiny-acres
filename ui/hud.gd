extends "res://ui/kit.gd"

var counters: Array[Label]=[]
var progress:Panel
var badge:Panel
var goal:Button
const Goals=preload("res://ui/goals.gd")
var face:=preload("res://portrait.gd").new()
var last_level:=-1
var last_xp:=-1
var growth:Tween
var reaction:Tween

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.mouse_filter=MOUSE_FILTER_IGNORE
	stage.size=Vector2(960,540)
	stage.pivot_offset=stage.size/2
	resized.connect(layout)
	layout()

func _unhandled_input(_event):
	pass

func setup(farm):
	button("",Rect2(16,14,202,64),farm.show_page.bind("Misiones"),"225438")
	face.look=farm.actor.look.duplicate()
	face.mood="felicidad"
	stage.add_child(face)
	face.crop=face.CLOSE
	face.position=Vector2(17,8)
	counters.append(label("",Rect2(79,17,132,28),20,Paper))
	panel(Rect2(85,46,118,20),"392516","f8be54",8,2)
	progress=Panel.new()
	progress.add_theme_stylebox_override("panel",style("258aba",Ink,6,0))
	place(progress,Rect2(87,48,114,16))
	counters.append(label("",Rect2(83,43,122,26),16,"ffffff"))
	goal=button(" ",Rect2(16,84,236,36),aim.bind(farm),"225438",true,16)
	goal.clip_text=true
	for i in 3:
		var x:=262+i*144
		var chip:=button("",Rect2(x,19,134,49),farm.explain.bind(i),"224834")
		chip.tooltip_text=["Oro","Energía","Agua"][i]
		for k in ["normal","hover","pressed"]: chip.add_theme_stylebox_override(k,style("224834" if k=="normal" else "2f6047","ffbf52",15,3))
		chip.get_child(0).hide()
		var resource_icon:TextureRect=picture(Art.sprite([0,7,1][i],true),Rect2(x-7,21,44,43))
		if i==0: gold_icon=resource_icon
		counters.append(label("",Rect2(x+33,22,96,42),21,Paper))
	button("Menú",Rect2(836,18,106,51),farm.leave,"a45626")
	button("+",Rect2(888,178,54,50),farm.zoom_by.bind(1.25),Paper)
	button("−",Rect2(888,234,54,50),farm.zoom_by.bind(0.8),Paper)
	button("Centrar",Rect2(855,290,87,46),farm.center,Paper,true,18)
	var info:Label=farm.info
	info.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	info.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size",17)
	info.add_theme_stylebox_override("normal",style("183d30ec","f6b951",13,2))
	info.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	place(info,Rect2(167,403,626,36))
	var names:=["Semillas","Mercado","Misiones","Construir","Pedidos","Acciones","Amigos","Competiciones"]
	for i in names.size():
		var x:=17+i*116
		var b:=button("",Rect2(x,449,111,79),farm.show_page.bind(names[i]),"9c5024" if i<6 else "235a43")
		b.tooltip_text=names[i]
		picture(Art.sprite([10,13,14,4,11,1,12,15][i],true),Rect2(x+33,452,45,43))
		label(names[i],Rect2(x,494,111,26),15 if i==7 else 18,Paper)
	badge=Panel.new()
	badge.add_theme_stylebox_override("panel",style("f33d21","ffda60",10,3))
	place(badge,Rect2(340,443,20,20))

## Lleva a lo que falta. Con la misión lista o cobrada, a Misiones.
func aim(farm):
	var m:Dictionary=farm.game.mission()
	var left:=Goals.missing(m)
	if left.is_empty() or m.claimed: farm.show_page("Misiones")
	else: Goals.go(farm,left.id,left.need)

func update_values(farm):
	var s:Dictionary=farm.game.s
	var m:Dictionary=farm.game.mission()
	var reduced:bool=farm.host.state.reduced
	var first:=last_level<0
	if first or s.xp!=last_xp or s.level!=last_level or (reduced and growth and growth.is_running()):
		var target:=114.0*clampf(float(s.xp)/m.xp_needed,0,1) if m.xp_needed else 114.0
		if growth: growth.kill()
		if first or reduced:
			progress.size.x=target
		else:
			growth=create_tween()
			if s.level>last_level:
				growth.tween_property(progress,"size:x",114.0,0.25)
				growth.tween_callback(func(): progress.size.x=0)
				Finish.pulse(counters[0])
			growth.tween_property(progress,"size:x",target,0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			face.feel("orgullo" if s.level>last_level else "risa")
			if reaction: reaction.kill()
			reaction=create_tween()
			reaction.tween_interval(1.15)
			reaction.tween_callback(face.feel.bind("felicidad"))
		last_xp=s.xp
		last_level=s.level
		counters[0].text="Nivel %d"%s.level
		counters[1].text="Máximo" if not m.xp_needed else "XP completa" if s.xp>=m.xp_needed else "%d/%d XP"%[s.xp,m.xp_needed]
	goal.text=Goals.caption(farm,m)
	goal.visible=goal.text!=""
	var values:=[str(s.coins),"%d/%d"%[s.energy,farm.game.energy_max()],"%d/%d"%[s.water,farm.Cat.WATER_MAX]]
	for i in values.size():
		var counter:=counters[i+2]
		if not first and not reduced and counter.text!=values[i]: Finish.pulse(counter)
		counter.text=values[i]
	var ready:bool=m.can_claim or farm.game.tasks_ready()
	if not badge.visible and ready and not reduced: Finish.pulse(badge)
	badge.visible=ready
