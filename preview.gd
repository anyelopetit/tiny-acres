extends Control

const Avatar = preload("res://avatar.gd")
const World = preload("res://world.gd")
const V = preload("res://catalogs/visual.gd")
const Ground = preload("res://assets/terrain/surcos.png")
const Plants = preload("res://assets/plants.png")
const Fence = preload("res://assets/decorations/fence.png")
const Hen = preload("res://assets/animals/gallina.png")
const Icons = preload("res://assets/ui/items.png")
const names := ["Piel","Cabello","Camisa","Pantalón","Botas","Iris","Corte","Sombrero","Boca","Ojos","Pañuelo","Cinturón"]
const limits = preload("res://catalogs/art.gd").LIMITS
var sound := AudioStreamPlayer.new()
const TAP = preload("res://assets/audio/tap.wav")
const WATER = preload("res://assets/audio/water.wav")
const HOE = preload("res://assets/audio/hoe.wav")

func play_clip(clip: AudioStream):
	sound.stream = clip
	sound.play()

var top := HBoxContainer.new()
var actor := Avatar.new()
var bust := preload("res://portrait.gd").new()
var world := Node2D.new()
var cell := Vector2.ZERO
var target := Vector2.ZERO
var elapsed := 0.0
var watered := false
var step := 0.0
var selected := 0
var house := 0
var crop := 0
var stage := 1
var active := "idle"
var panel := 0
var status := Label.new()
var bar := HBoxContainer.new()
var reduced := false
var base_look: Array
signal finished(values: Array)

func _ready():
	add_child(sound)
	add_child(world)
	world.draw.connect(paint)
	world.add_child(actor)
	base_look = actor.look.duplicate()
	bust.look = base_look.duplicate()
	bust.scale = Vector2(3,3)
	add_child(bust)
	top.add_theme_constant_override("separation",7)
	add_child(top)
	top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	top.offset_top = 8
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	for tab in ["Paseo","Vestuario","Granja","Iconos"]:
		control(top,tab,show_tab.bind(top.get_child_count()))
	control(top,"Guardar aspecto",func(): finished.emit(actor.look))
	control(top,"Salir",func(): finished.emit(base_look))
	add_child(bar)
	bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	bar.offset_bottom = -8
	bar.add_theme_constant_override("separation",7)
	bar.grow_vertical = GROW_DIRECTION_BEGIN
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(status)
	status.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	status.position.y = 67
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_outline_color",Color("422333"))
	status.add_theme_constant_override("outline_size",6)
	show_tab(0)
	resized.connect(layout)
	layout()

func control(parent: HBoxContainer, text: String, callback: Callable):
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(88,52)
	b.add_theme_font_override("font",preload("res://assets/fonts/title.ttf"))
	b.add_theme_font_size_override("font_size",23)
	b.add_theme_color_override("font_color",Color("fff2d5"))
	b.add_theme_color_override("font_outline_color",Color("542d1b"))
	b.add_theme_constant_override("outline_size",4)
	b.add_theme_stylebox_override("normal",button_skin("478726" if text=="Guardar aspecto" else "99552d"))
	b.add_theme_stylebox_override("hover",button_skin("bf7338"))
	b.add_theme_stylebox_override("pressed",button_skin("743d22"))
	b.pressed.connect(play_clip.bind(TAP))
	b.pressed.connect(callback)
	parent.add_child(b)

func button_skin(code:String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(code)
	style.border_color = Color("ffbb55")
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.shadow_color = Color("542d1b")
	style.shadow_size = 3
	style.shadow_offset.y = 2
	style.content_margin_left = 9
	style.content_margin_right = 9
	return style

func layout():
	world.position = size * 0.5 + Vector2(0,28)
	world.scale = Vector2.ONE * (4 if panel == 1 else 1)
	actor.visible = panel != 3
	bust.visible = panel == 1
	bust.position = size*0.5+Vector2(28,-142)
	if panel == 1:
		world.position += Vector2(-172,90)
	world.queue_redraw()

func show_tab(i: int):
	panel = i
	for tab in range(4):
		top.get_child(tab).add_theme_stylebox_override("normal",button_skin("176188" if tab==i else "99552d"))
	actor.direction = 2
	actor.position = Vector2.ZERO
	for item in bar.get_children():
		bar.remove_child(item)
		item.queue_free()
	cell = Vector2.ZERO
	target = cell
	active = "idle"
	if i == 0:
		for name in ["Girar","Andar","Talar","Picar","Cavar","Sembrar","Recoger","Regar","Saludar"]:
			control(bar,name,perform.bind(bar.get_child_count()))
	elif i == 1:
		control(bar,"Rasgo anterior",select.bind(-1))
		control(bar,"−",vary.bind(-1))
		control(bar,"+",vary.bind(1))
		control(bar,"Rasgo siguiente",select.bind(1))
		control(bar,"Girar",perform.bind(0))
		control(bar,"Caminar",perform.bind(1))
	elif i == 2:
		control(bar,"Casa +",advance.bind(0))
		control(bar,"Cultivo +",advance.bind(1))
		control(bar,"Regar",advance.bind(2))
		control(bar,"Cosechar",advance.bind(3))
	else:
		for label in ["Amigos","Mercado","Misiones","Competiciones"]:
			control(bar,label,icon_group.bind(label))
	layout()
	refresh()

func icon_group(label: String):
	status.text = "Muestra visual · " + label
	world.queue_redraw()

func select(delta: int):
	selected = posmod(selected+delta,limits.size())
	refresh()

func vary(delta: int):
	var values := actor.look.duplicate()
	values[selected] = posmod(values[selected]+delta,limits[selected])
	actor.dress(values)
	bust.dress(values)
	refresh()

func advance(i: int):
	match i:
		0: house = (house+1)%6
		1: crop = (crop+1)%5
		2:
			stage = mini(4,stage+1)
			perform(7)
		3:
			if stage == 4:
				stage = 0
				perform(6)
	refresh()

func perform(i: int):
	target = cell
	if i==7:
		play_clip(WATER)
	elif i in [2,3,4]:
		play_clip(HOE)
	if i == 0:
		actor.direction = (actor.direction+1)%8
	else:
		active = Avatar.FRAMES.keys()[i]
		elapsed = 0
	refresh()

func refresh():
	status.text = [
		"Toca el suelo para caminar · Toca el brote para regarlo" if not watered else "Rábano regado · Toca el suelo para caminar",
		"%s  %d / %d" % [names[selected],actor.look[selected]+1,limits[selected]],
		"Vista previa · C%d · %s · Etapa %d/5" % [house,["Rábano","Zanahoria","Trigo","Maíz","Tomate"][crop],stage+1],
		"Muestrario de objetos e interfaz"
	][panel]
	world.queue_redraw()

func _gui_input(event):
	if panel != 0 or not event is InputEventMouseButton or not event.pressed:
		return
	var p: Vector2 = (event.position-world.position)
	var dest := Vector2(p.x/64+p.y/32,p.y/32-p.x/64).round()
	if dest == Vector2(1,0) and cell.length() <= 1:
		perform(7)
		return
	if dest.abs().x <= 4 and dest.abs().y <= 4:
		target = dest
		active = "idle"

func iso(p: Vector2) -> Vector2:
	return Vector2((p.x-p.y)*32,(p.x+p.y)*16)

func _process(delta):
	elapsed += delta
	var distance := cell.distance_to(target)
	if distance > 0:
		var diff := iso(target-cell)
		actor.direction = posmod(roundi(diff.angle()/(PI/4)),8)
		step += minf(delta*2,distance)/1.6
		var next := cell.move_toward(target,delta*2)
		if panel==0 and (Rect2(-4.5,-4.5,3,3).has_point(next) or next.distance_to(Vector2(-3,2)) < 0.5):
			target = cell
		else:
			cell = next
		actor.pose("walk",actor.direction,step)
	else:
		if panel==0 and active=="water" and elapsed>=0.3 and not watered and cell.length()<=1:
			watered = true
			refresh()
		var progress: float = elapsed * 10 / Avatar.FRAMES[active]
		if progress >= 1 and active not in ["idle","walk"]:
			active = "idle"
		actor.pose(active,actor.direction,0 if reduced and active=="idle" else elapsed*(2 if active=="idle" else 10)/Avatar.FRAMES[active])
	actor.position = iso(cell).round()
	if panel == 2 and not reduced:
		world.queue_redraw()

func tile(tex: Texture2D, pos: Vector2, frame: Vector2, x: int, y:=0, factor:=1.0):
	world.draw_texture_rect_region(tex,Rect2(pos,frame*factor),Rect2(Vector2(x,y)*frame,frame))

const Art = preload("res://catalogs/art.gd")
var sprites := {}
func wild(id:int,base:Vector2,variant:int):
	var column:=id if id<4 else id-4
	world.draw_texture_rect_region(World.WILD,Rect2(base-Vector2(V.TREE),Vector2(96,96)),V.region(column+variant*8,96,8))

func building(id:int,base:Vector2):
	world.draw_texture_rect_region(World.HOUSES,Rect2(base-Vector2(V.BASE),Vector2(224,224)),V.region(id,224,5))

func paint():
	if panel == 3:
		world.draw_rect(Rect2(-size,2*size),Color("163f36"))
		for i in range(16):
			var p := Vector2(i%8*100-392,floori(i/8.0)*112-115)
			world.draw_rect(Rect2(p-Vector2(4,4),Vector2(88,88)),Color("542d1b"))
			world.draw_rect(Rect2(p,Vector2(80,80)),Color("fff2d5"))
			if not sprites.has(i):
				sprites[i] = Art.sprite(i,true)
			world.draw_texture_rect(sprites[i],Rect2(p+Vector2(2,2),Vector2(76,76)),false)
		if status.text.begins_with("Muestra visual"):
			var ix := ["Amigos","Mercado","Misiones","Competiciones"].find(status.text.get_slice(" · ",1))
			world.draw_rect(Rect2(Vector2([12,13,14,15][ix]%8*100-395,-6),Vector2(86,86)),Color.GOLD,false,5)
		return
	world.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	world.draw_texture_rect(World.GRASS,Rect2(-size,2*size),true)
	if panel == 1:
		for x in [0,86]:
			var frame := button_skin("fff2d5")
			frame.anti_aliasing=false
			frame.set_border_width_all(1)
			frame.set_corner_radius_all(5)
			frame.shadow_size=1
			frame.shadow_offset.y=1
			world.draw_style_box(frame,Rect2(x-35,-66,70,74))
		return
	for row in range(-9,10):
		for col in range(-8,9):
			var p := Vector2(col*64+posmod(row,2)*32,row*32)
			if absf(p.x)>335 or (p.y < -130 and absf(p.x)>120) or p.y>160:
				var n := hash(Vector2i(col,row)) & 65535
				var id: int = [0,1,2,3,0,1,8,9,10,11,11][n%11]
				wild(id,p+Vector2(n%31-15,n%17+10),n%3)
	if panel == 0:
		for i in range(4):
			world.draw_line(iso(Vector2(4.5,4.5).rotated(i*PI/2)),iso(Vector2(4.5,4.5).rotated((i+1)*PI/2)),Color("fff2d5"),2)
		building(0,Vector2(0,-50))
		wild(0,Vector2(-160,-8),2)
		tile(Ground,Vector2(0,0),Vector2(64,32),0,1 if watered else 0)
		tile(Plants,Vector2(16,-12),Vector2(32,32),2 if watered else 1,0)
		return
	if active=="water" and not reduced:
		for i in range(6):
			var t := fposmod(elapsed*2+i/6.0,1.0)
			world.draw_circle(Vector2(19+40*t, -14+82*t*t),2,Color("8aeaff"))
	building(house,Vector2(0,-42))
	if house>0:
		wild(11,Vector2(-108,-43),1)
	for i in range(2,house+1):
		building(4+i,[Vector2.ZERO,Vector2.ZERO,Vector2(174,-52),Vector2(-211,-32),Vector2(-155,71),Vector2(215,72)][i])
	for i in range(6):
		tile(Fence,Vector2(-260+i*32,40+i*16),Vector2(32,32),9)
	for i in range(5):
		var pos := Vector2(-64+i*32,64+abs(i-2)*16)
		tile(Ground,pos-Vector2(32,16),Vector2(64,32),0,1 if stage>1 else 0)
		tile(Plants,pos-Vector2(16,28),Vector2(32,32),stage,(crop+i)%5)
	if house>=2:
		tile(Hen,Vector2(135,-39),Vector2(32,32),0 if reduced else int(elapsed*5)%6)

