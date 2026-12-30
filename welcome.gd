extends Control
const Art=preload("res://catalogs/art.gd")
const FontTitle=preload("res://assets/fonts/title.ttf")
const Valley=preload("res://assets/welcome/valley.png")
const Logo=preload("res://assets/branding/logo.png")
const DARK="542d1b"
signal selected(provider:String)
var page:="splash"
var slide:=0
var stage:=Control.new()
var seen:=false
var code:LineEdit

func _ready():
	add_child(stage)
	stage.size=Vector2(960,540)
	resized.connect(layout)
	layout()
	splash()

func layout():
	var k:=minf(size.x/960.0,size.y/540.0)
	stage.scale=Vector2.ONE*k
	stage.position=(size-stage.size*k)/2
	queue_redraw()

func _draw():
	var k:=maxf(size.x/960.0,size.y/540.0)
	var extent:=Vector2(960,540)*k
	if page!="tutorial":
		draw_texture_rect(Valley,Rect2((size-extent)/2,extent),false)

func clear(id:String):
	page=id
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	queue_redraw()

func box(rect:Rect2,bg:String,border:String=DARK,radius:=14,width:=3)->Panel:
	var p:=Panel.new()
	p.mouse_filter=MOUSE_FILTER_IGNORE
	var style:=skin(bg,border,radius,width)
	p.add_theme_stylebox_override("panel",style)
	stage.add_child(p)
	p.position=rect.position
	p.size=rect.size
	return p

func skin(bg:String,border:String,radius:int,width:int)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color(bg)
	s.border_color=Color(border)
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	return s

func picture(texture:Texture2D,rect:Rect2):
	var image:=TextureRect.new()
	image.texture=texture
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter=MOUSE_FILTER_IGNORE
	stage.add_child(image)
	image.position=rect.position
	image.size=rect.size

func text(value:String,rect:Rect2,px:=24,color:=DARK,title:=true)->Label:
	var l:=Label.new()
	l.size=rect.size
	l.text=value
	l.add_theme_font_override("font",FontTitle if title else ThemeDB.fallback_font)
	l.add_theme_color_override("font_color",Color(color))
	l.add_theme_font_size_override("font_size",px)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.clip_text=true
	l.max_lines_visible=3
	l.mouse_filter=MOUSE_FILTER_IGNORE
	stage.add_child(l)
	l.position=rect.position
	l.size=rect.size
	return l

func action(label:String,rect:Rect2,callback:Callable,bg:="ffedbc",px:=24)->Button:
	var b:=Button.new()
	var brand:=bg in ["ffffff","1764e9"]
	if brand:
		b.add_theme_constant_override("icon_max_width",24)
		b.add_theme_constant_override("h_separation",12)
		b.add_theme_font_override("font",ThemeDB.fallback_font)
	else: b.add_theme_font_override("font",FontTitle)
	b.text=label
	b.add_theme_font_size_override("font_size",px)
	var fg:=Color(DARK if bg in ["ffffff","ffedbc"] else "ffffff")
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,fg)
	for key in ["normal","hover","pressed"]:
		var s:=skin(bg,"999999" if brand else DARK,15,1 if brand else 3)
		if brand: s.content_margin_left=64
		if key=="hover": s.bg_color=s.bg_color.lightened(0.09)
		if key=="pressed": s.bg_color=s.bg_color.darkened(0.12)
		s.shadow_color=Color("592d1b77")
		s.shadow_offset=Vector2(0,3)
		s.shadow_size=2
		b.add_theme_stylebox_override(key,s)
	if bg=="62bd12":
		b.add_theme_constant_override("outline_size",4)
		b.add_theme_color_override("font_outline_color",Color("255319"))
	b.pressed.connect(callback)
	stage.add_child(b)
	b.position=rect.position
	b.size=rect.size
	if not brand: preload("res://ui/finish.gd").bevel(b)
	return b

func card(heading:String,y:int,h:int):
	box(Rect2(251,y,452,h),"ffbb54",DARK,23,5)
	box(Rect2(259,y+8,436,h-16),"fff0cb","984818",17,2)
	box(Rect2(272,y-12,410,68),"ffbb54","924619",17,4)
	box(Rect2(279,y-5,396,54),"18522b",DARK,13)
	text(heading,Rect2(283,y-6,388,54),32,"fff6d2")

func splash():
	clear("splash")
	picture(Logo,Rect2(286,-5,381,381))
	action("Jugar",Rect2(348,374,260,60),begin,"62bd12",36)

func begin():
	if seen: login()
	else: intro(0)

func intro(i:int):
	slide=i
	clear("intro")
	card(["Tu primera parcela","De cabaña a pueblo","Mejor en compañía"][i],70,390)
	box(Rect2(278,140,398,144),"68d5fa",DARK,13)
	box(Rect2(281,226,392,55),"8dcc37","8dcc37",9,0)
	if i==0:
		for j in 3:
			picture(Art.sprite([1,10,0][j],true),Rect2(336+j*100,167,88,88))
	elif i==1:
		var house:=AtlasTexture.new()
		house.atlas=preload("res://assets/houses.png")
		house.region=Rect2(3*224,66,224,140)
		picture(house,Rect2(370,145,214,133))
	else: picture(Art.sprite(12,true),Rect2(409,143,137,137))
	text(["Cuida tus primeros brotes y vende la cosecha para comprar semillas.","Despeja el bosque, mejora tu casa y decide qué construir primero.","Visita a tus amigos, intercambia productos y prepara una cesta en pareja."][i],Rect2(289,288,376,58),17,DARK,false)
	for n in 3:
		box(Rect2(447+24*n,352,14,14),"71c620" if n==i else "dfbd7a","915126",7,2)
	action("Empezar" if i==2 else "Siguiente",Rect2(278,384,398,57),login if i==2 else intro.bind(i+1),"62bd12",29)
	action("Omitir",Rect2(842,15,100,49),login,"a35629")
	action("← Atrás",Rect2(16,15,110,49),splash if i==0 else intro.bind(i-1))

func login(note:="La partida se guarda en este dispositivo."):
	clear("login")
	card("Tu granja te espera",77,388)
	text("Elige cómo entrar en tu granja.",Rect2(284,139,386,60),18,DARK,false)
	var g:=action("Continuar con Google",Rect2(278,205,398,56),selected.emit.bind("google"),"ffffff",18)
	g.icon=preload("res://assets/welcome/google.svg")
	var f:=action("Continuar con Facebook",Rect2(278,273,398,56),selected.emit.bind("facebook"),"1764e9",18)
	f.icon=preload("res://assets/welcome/facebook.svg")
	action("Jugar como invitado",Rect2(278,349,398,57),selected.emit.bind("guest"),"62bd12",29)
	text(note,Rect2(283,410,388,44),15,DARK,false)
	action("← Atrás",Rect2(16,15,110,49),splash if seen else intro.bind(2))

signal verify(value:String)
signal cancelled
var warning:Label

func pairing():
	clear("pairing")
	card("Confirma tu acceso",90,374)
	text("Termina el acceso en el navegador y escribe el código de ocho números.",Rect2(284,157,386,66),17,DARK,false)
	code=LineEdit.new()
	code.max_length=8
	code.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER
	code.alignment=HORIZONTAL_ALIGNMENT_CENTER
	code.placeholder_text="00000000"
	code.add_theme_font_override("font",ThemeDB.fallback_font)
	code.add_theme_font_size_override("font_size",25)
	stage.add_child(code)
	code.position=Vector2(320,224)
	code.size=Vector2(313,54)
	code.text_submitted.connect(verify.emit)
	warning=text("No compartas el código.",Rect2(280,279,393,42),15,DARK,false)
	action("Confirmar",Rect2(278,329,398,55),func(): verify.emit(code.text),"62bd12",29)
	action("Cancelar",Rect2(384,393,186,48),cancelled.emit)
