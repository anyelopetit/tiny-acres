extends Control

const Kit=preload("res://ui/kit.gd")
const Art=preload("res://catalogs/art.gd")
const Actions={
	"till":"Suelo preparado","sow":"Sembrado","water":"Regado","sow_many":"Siembra lista",
	"water_many":"Riego listo","refill":"Agua recargada","upgrade_house":"Ampliación iniciada",
	"tool":"Herramienta mejorada","build":"Construcción colocada","move":"Edificio movido",
	"store":"Adorno guardado","start_batch":"Producción iniciada","buy_sector":"Nuevo terreno",
	"swap_order":"Pedido cambiado","deliver_basket":"Cesta entregada","rescue":"Ayuda recibida",
	"rename":"Nombre guardado","claim":"¡Misión cumplida!","claim_task":"¡Tarea cumplida!","swap_task":"Tarea cambiada","helped":"Riego de un amigo"}
const DURATION:=2.0

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE

func outcome(farm,op:Dictionary,before:Dictionary,result:Dictionary):
	if result.get("repeated",false): return
	var s:Dictionary=farm.game.s
	var words:=PackedStringArray()
	var item: String=op.get("item","")
	var caption:String=Actions.get(op.op,"")
	var symbol:=14
	for e in result.events:
		if e.type=="got":
			item=e.item
			words.append("+%d %s"%[e.count,farm.Names[item]])
		if e.type=="chest": words.append("Cofre de racha en Construir")
		if e.type=="tasks_done": words.append("Cofre del día")
	if op.op=="buy":
		caption="+%d %s"%[op.count,farm.Names[item]]
		if op.kind=="seed": caption+=" (semilla)"
	if op.op=="sell": item=""
	if op.op in ["water","water_many","refill","helped"]: symbol=1
	if op.op in ["sow","sow_many","till"]: symbol=2
	if op.op in ["tool","build","upgrade_house"]: symbol=3
	var gold:int=s.coins-before.coins
	var xp:int=s.xp-before.xp
	if caption!="": words.append(caption)
	if gold!=0:
		words.append("%+d oro"%gold)
		if gold>0: symbol=0
	if xp>0: words.append("+%d XP"%xp)
	if op.op in ["water","water_many","refill"] and s.water!=before.water:
		words.append("%+d agua"%(s.water-before.water))
	if s.trophy and not before.trophy:
		words.insert(0,"¡Trofeo de la cosecha!")
		symbol=15
	elif s.level>before.level:
		words.insert(0,"¡Nivel %d!"%s.level)
		symbol=15
	if words.is_empty(): return
	var point:=Vector2(size.x/2,156)
	if op.has("x") and op.has("y") and farm.hud.visible:
		point=farm.board.to_global(farm.Map.to_screen(Vector2i(op.x,op.y)))-farm.global_position
		if op.op=="harvest":
			var gap:=108*clampf(float(farm.zoom),0.65,1.6)+42
			if point.y-gap<146:
				point.x+=195 if point.x<size.x/2 else -195
			point.y-=gap
		else: point.y-=89
	elif op.op=="sell" and farm.shop.visible:
		point=farm.shop.stage.get_global_transform()*Vector2(164,364)-farm.global_position
	pop(" · ".join(words),point,farm.host.state.reduced,symbol,item)

func pop(text:String,point:Vector2,reduced:bool,symbol:=14,item:=""):
	move_to_front()
	var width:=minf(size.x-28,Kit.FontTitle.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+78)
	var origin:=Vector2(clampf(point.x-width/2,14,size.x-width-14),clampf(point.y,146,size.y-158))
	for node in get_children():
		if absf(node.position.x-origin.x)<width and absf(node.position.y-origin.y)<54:
			origin.y=node.position.y+55
	if origin.y>size.y-115: origin.y=149
	if get_child_count()>=4:
		var oldest:=get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var toast:=Panel.new()
	toast.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(toast)
	toast.position=origin
	toast.size=Vector2(width,48)
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("245031" if symbol!=15 else "974312")
	skin.border_color=Color("ffcf55")
	skin.set_corner_radius_all(15)
	skin.set_border_width_all(3)
	skin.shadow_color=Color("46231198")
	skin.shadow_size=3
	skin.shadow_offset=Vector2(0,3)
	toast.add_theme_stylebox_override("panel",skin)
	var icon:=TextureRect.new()
	icon.mouse_filter=MOUSE_FILTER_IGNORE
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture=Kit.item_texture(item) if Kit.Icons.has(item) else Art.sprite(symbol,true)
	icon.position=Vector2(4,1)
	icon.size=Vector2(46,46)
	toast.add_child(icon)
	var title:=Label.new()
	title.mouse_filter=MOUSE_FILTER_IGNORE
	title.text=text
	title.add_theme_font_override("font",Kit.FontTitle)
	title.add_theme_font_size_override("font_size",21)
	title.add_theme_color_override("font_color",Color("fff5c9"))
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title.position=Vector2(53,0)
	title.size=Vector2(width-58,48)
	toast.add_child(title)
	if not reduced and (symbol in [15,0] or item!=""):
		Kit.Finish.sparkle(toast)
	var tween:=toast.create_tween().set_parallel()
	if not reduced:
		tween.tween_property(toast,"position:y",origin.y-66,DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(toast,"modulate:a",0.0,0.65).set_delay(DURATION-0.65)
	tween.chain().tween_callback(toast.queue_free)
