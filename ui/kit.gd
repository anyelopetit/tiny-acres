extends Control

const Finish=preload("res://ui/finish.gd")
const FontTitle=preload("res://assets/fonts/title.ttf")
const Art=preload("res://catalogs/art.gd")
const Ink="522915"
const Paper="fff0cc"
const Green="388921"
var stage:=Control.new()
var animation:Tween
var gold_icon:TextureRect

const Sheet=preload("res://assets/ui/shop.png")
const Icons=["radish","carrot","wheat","corn","tomato","wood","stone","egg","flour","bread","merchant","packet"]

static func item_texture(id:String)->AtlasTexture:
	var sprite:=AtlasTexture.new()
	sprite.atlas=Sheet
	var index:=Icons.find(id)
	assert(index>=0,id)
	var cell:=Sheet.get_size()/Vector2(4,3)
	sprite.region=Rect2(Vector2(index%4,index/4)*cell,cell)
	sprite.filter_clip=true
	return sprite

func icon(id:String,rect:Rect2,dim:=false):
	picture(item_texture(id),rect,dim)


func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade:=ColorRect.new()
	shade.color=Color("10281963")
	shade.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(shade)
	# Cubre también el margen reservado para la cámara del teléfono.
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,-400)
	add_child(stage)
	stage.size=Vector2(960,540)
	stage.pivot_offset=stage.size/2
	resized.connect(layout)
	layout()
	hide()

func layout():
	stage.position=(size-stage.size)/2
	stage.scale=Vector2.ONE*minf(size.x/960,size.y/540)

func present(reduced:bool):
	show()
	move_to_front()
	if animation: animation.kill()
	layout()
	modulate=Color.WHITE
	if reduced: return
	var final_scale:=stage.scale
	stage.scale*=0.94
	modulate.a=0
	animation=create_tween().set_parallel()
	animation.tween_property(stage,"scale",final_scale,0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	animation.tween_property(self,"modulate:a",1.0,0.15)

func clear():
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()

static func style(bg:String,edge:String=Ink,r:=13,border:=3)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.anti_aliasing=false
	s.bg_color=Color(bg)
	s.border_color=Color(edge)
	s.set_border_width_all(border)
	s.set_corner_radius_all(r)
	return s

func place(node:Control,rect:Rect2):
	stage.add_child(node)
	node.position=rect.position
	node.size=rect.size
	node.mouse_filter=MOUSE_FILTER_STOP if node is Button else MOUSE_FILTER_IGNORE

func panel(rect:Rect2,bg:String,edge:String=Ink,r:=13,border:=3):
	var p:=Panel.new()
	p.add_theme_stylebox_override("panel",style(bg,edge,r,border))
	place(p,rect)
	return p

func label(value:String,rect:Rect2,px:=23,color:=Ink):
	var l:=Label.new()
	l.text=value
	l.add_theme_font_override("font",FontTitle)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",Color(color))
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	place(l,rect)
	return l

func picture(tex:Texture2D,rect:Rect2,dim:=false):
	var t:=TextureRect.new()
	t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture=tex
	if dim: t.modulate=Color("a9a49cc9")
	place(t,rect)
	return t

func button(value:String,rect:Rect2,callable:Callable,bg:=Green,enabled:=true,px:=25)->Button:
	var b:=Button.new()
	b.text=value
	b.disabled=not enabled
	dress(b,bg,px)
	b.pressed.connect(callable)
	place(b,rect)
	return b

static func dress(b:Button,bg:String,px:int):
	b.add_theme_font_override("font",FontTitle)
	b.add_theme_font_size_override("font_size",px)
	var light:=bg!=Paper and bg!="ffdb84"
	var color:=Color.WHITE if light else Color(Ink)
	for k in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: b.add_theme_color_override(k,color)
	b.add_theme_color_override("font_disabled_color",Color("fff3d4"))
	for k in ["normal","hover","pressed","disabled"]:
		var s:=style(bg)
		if k=="hover": s.bg_color=s.bg_color.lightened(0.09)
		if k=="pressed": s.bg_color=s.bg_color.darkened(0.16)
		if k=="disabled": s.bg_color=Color("856b53")
		s.shadow_color=Color("51220ed6")
		s.border_color=Color("683515")
		s.border_width_top=2
		s.border_width_bottom=3 if k=="pressed" else 5
		s.shadow_size=1
		s.shadow_offset.y=1 if k=="pressed" else 3
		b.add_theme_stylebox_override(k,s)
	if bg==Green:
		b.add_theme_constant_override("outline_size",3)
		b.add_theme_color_override("font_outline_color",Color("21551a"))
	Finish.bevel(b)

func wood(rect:Rect2):
	panel(rect,"74391f",Ink,21,4)
	Finish.grain(panel(rect.grow(-5),"cc7333","ffcd61",16,3))
	for y in range(int(rect.position.y)+20,int(rect.end.y)-8,19):
		panel(Rect2(rect.position.x+10,y,rect.size.x-20,2),"9c5026",Ink,0,0)
		panel(Rect2(rect.position.x+10,y+2,rect.size.x-20,2),"db8541",Ink,0,0)

	for x in [rect.position.x+13,rect.end.x-22]:
		panel(Rect2(x,rect.position.y+rect.size.y/2-5,10,10),"ffca65","783918",5,2)

func header(title:String,gold:int):
	wood(Rect2(320,38,320,75))
	panel(Rect2(334,45,292,59),"205834","723410")
	label(title,Rect2(334,43,292,60),37,Paper)
	panel(Rect2(90,65,136,49),Ink,"ffc445",15)
	gold_icon=picture(Art.sprite(0,true),Rect2(99,69,39,39))
	label(str(gold),Rect2(135,65,85,48),25,Paper)
	button("×",Rect2(813,59,57,54),hide,"d64429",true,34)

func _gui_input(event):
	if event.is_action_pressed("ui_cancel"): hide()

func _unhandled_input(event):
	if visible and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()
