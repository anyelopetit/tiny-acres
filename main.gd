extends MarginContainer

const Game = preload("res://game.gd")
const Store = preload("res://store.gd")
var disk = Store.new()
const CoreGame = preload("res://core/game.gd")
const CoreSave = preload("res://core/save.gd")
var campaign_save
var net:=preload("res://net.gd").new()
const Notice=preload("res://notice.gd")
var state: Dictionary
var menu := VBoxContainer.new()
var notice: Label

const Logo = preload("res://assets/branding/logo.png")
const Kit = preload("res://ui/kit.gd")
const WOOD := "9c5024"
var tiles: HBoxContainer
const TitleFont = preload("res://assets/fonts/title.ttf")
func _ready():
	add_child(net)
	Notice.clear()
	theme = Theme.new()
	theme.default_font = TitleFont
	theme.default_font_size = 22
	resized.connect(queue_redraw)
	menu.draw.connect(paint_board)
	menu.visibility_changed.connect(queue_redraw)
	if campaign_save == null:
		campaign_save = CoreSave.new(disk.prefix+".json")
	state = disk.restore()
	var center := CenterContainer.new()
	add_child(center)
	center.add_child(menu)
	menu.custom_minimum_size.x = 370
	menu.add_theme_constant_override("separation", 10)
	get_viewport().size_changed.connect(fit_safe_area)
	fit_safe_area()
	if state.is_empty():
		title("Guardado dañado")
		label("Conservamos ambas copias para recuperación.")
		return
	apply_settings()
	home()
	if disk.recovered:
		notice.text = "Se recuperó la copia anterior."

func fit_safe_area():
	if not OS.has_feature("mobile"):
		return
	var area := DisplayServer.get_display_safe_area()
	var size := DisplayServer.screen_get_size()
	var scale_factor := get_viewport().get_final_transform().get_scale()
	var margins := {"left":area.position.x / scale_factor.x, "right":(size.x-area.end.x) / scale_factor.x,
			"top":area.position.y / scale_factor.y, "bottom":(size.y-area.end.y) / scale_factor.y}
	for side in margins:
		add_theme_constant_override("margin_" + side, ceili(margins[side]))

func label(text: String) -> Label:
	var item := Label.new()
	item.text = text
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_color_override("font_color", Color(Kit.Ink))
	menu.add_child(item)
	return item

func title(text: String):
	tiles = null
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	var heading := label(text)
	heading.add_theme_font_override("font", TitleFont)
	heading.add_theme_font_size_override("font_size", 44)
	notice = label("")
	notice.add_theme_font_size_override("font_size", 17)
	notice.add_theme_color_override("font_color", Color("b3361c"))

func button(text: String, action: Callable, bg := WOOD, px := 28) -> Button:
	var item := Button.new()
	item.text = text
	item.custom_minimum_size.y = 52
	Kit.dress(item, bg, px)
	item.pressed.connect(action)
	menu.add_child(item)
	return item

func tile(text: String, icon: int, action: Callable):
	var item := button(text, action, "235a43", 20)
	item.icon = Kit.Art.sprite(icon, true)
	item.add_theme_constant_override("icon_max_width", 38)
	item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	item.custom_minimum_size.y = 80
	item.size_flags_horizontal = SIZE_EXPAND_FILL
	item.reparent(tiles)

# Tablero de madera dibujado por el propio menú: siempre queda centrado con sus botones.
func paint_board():
	var top := 78.0 if tiles != null else 0.0
	var area := Rect2(0, top, menu.size.x, menu.size.y - top).grow(20)
	menu.draw_style_box(Kit.style("74391f", Kit.Ink, 24, 4), area.grow(8))
	menu.draw_style_box(Kit.style("cc7333", "ffcd61", 19, 3), area.grow(3))
	menu.draw_style_box(Kit.style(Kit.Paper, "8e4924", 13, 3), area.grow(-6))

func has_old() -> bool:
	return state.seed != 0

func home():
	title("")
	menu.get_child(0).hide()
	var logo := TextureRect.new()
	logo.texture = Logo
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size.y = 150 if has_old() else 176
	menu.add_child(logo)
	menu.move_child(logo, 0)
	if campaign_save.exists():
		var saved: Dictionary = campaign_save.read().state
		button("Continuar" + (" · Nivel %d" % saved.level if saved.has("level") else ""), open_campaign, Kit.Green, 34).custom_minimum_size.y = 64
		button("Nueva partida", new_campaign)
	else:
		button("Nueva partida", new_campaign, Kit.Green, 34).custom_minimum_size.y = 64
	if has_old():
		button("Partida de la versión 0.2", old_farm)
	tiles = HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	menu.add_child(tiles)
	tile("Ajustes", 14, settings)
	tile("Taller", 4, workshop)

func update_value(key: String, value: Variant) -> bool:
	var next := Game.change(state, str(state.revision + 1), key, value)
	if next.is_empty() or not disk.save(next):
		notice.text = "No se pudo guardar el cambio."
		return false
	state = next
	apply_settings()
	return true

func apply_settings():
	AudioServer.set_bus_volume_db(0, linear_to_db(state.volume / 100.0))
	AudioServer.set_bus_mute(0, state.volume == 0)

func start():
	if update_value("seed", randi_range(1, 2147483647)):
		if not disk.save(state):
			summary()
			notice.text = "Copia de respaldo pendiente."
		else:
			summary()

func summary():
	if not state.has("farm"):
		var next := preload("res://farming.gd").apply(state,"enter",0,Time.get_unix_time_from_system(),state.revision)
		if next.is_empty() or not disk.save(next):
			notice.text="No se pudo abrir la finca"
			return
		state=next
	var farm := preload("res://farm.gd").new()
	farm.host=self
	menu.hide()
	add_child(farm)

var pending_volume := -1

func flush_volume() -> bool:
	if pending_volume >= 0 and pending_volume != state.volume and not update_value("volume", pending_volume):
		return false
	pending_volume = -1
	return true

func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED:
		flush_volume()
		if campaign_save != null:
			Notice.schedule(campaign_save.read().state)
	if what == NOTIFICATION_APPLICATION_RESUMED:
		Notice.clear()

func toggle(key: String):
	if flush_volume() and update_value(key, not state[key]):
		if key == "vibration" and state.vibration and OS.has_feature("mobile"):
			Input.vibrate_handheld(40)
		settings()

func settings():
	title("Ajustes")
	var caption := label("Volumen %d%%" % state.volume)
	var slider := HSlider.new()
	slider.value = state.volume
	slider.custom_minimum_size.y = 48
	menu.add_child(slider)
	slider.value_changed.connect(func(v):
		caption.text = "Volumen %d%%" % v
		pending_volume = int(v)
	)
	button("Vibración · " + ("Sí" if state.vibration else "No"), toggle.bind("vibration"))
	button("Movimiento reducido · " + ("Sí" if state.reduced else "No"), toggle.bind("reduced"))
	button("Volver", func():
		if flush_volume():
			home()
	)


func workshop():
	var preview = preload("res://preview.gd").new()
	preview.reduced = state.reduced
	preview.actor.look = state.get("look",preview.actor.look).duplicate()
	menu.hide()
	add_child(preview)
	preview.finished.connect(func(values):
		if values != preview.base_look:
			update_value("look",values)
		preview.queue_free()
		menu.show()
	)

func new_campaign():
	if not campaign_save.exists():
		open_campaign()
		return
	title("Nueva partida")
	label("Se archivará la campaña actual.")
	button("Archivar y comenzar", restart_campaign)
	button("Cancelar", home)

func old_farm():
	title("Partida 0.2")
	label("Puedes pasarla a la campaña nueva. La original se conserva.")
	button("Pasar a la campaña", confirm_convert)
	button("Abrir versión 0.2", summary)
	button("Volver", home)

func confirm_convert():
	title("Pasar a la campaña")
	label("Conservas nivel, oro, objetos, terrenos y edificios.\nEl mapa cambia: los adornos quedan guardados.")
	if campaign_save.exists():
		label("Se archivará la campaña actual.")
	button("Convertir", convert_farm)
	button("Cancelar", old_farm)

func convert_farm():
	var game=preload("res://convert.gd").convert(state,int(Time.get_unix_time_from_system()))
	if game==null:
		notice.text="No se pudo convertir la partida."
		return
	if campaign_save.exists() and campaign_save.archive()!=OK:
		notice.text="No se pudo archivar la campaña."
		return
	if campaign_save.write(game.s)!=OK:
		notice.text="No se pudo guardar la finca."
		return
	open_campaign()

func restart_campaign():
	if campaign_save.archive()!=OK:
		notice.text="No se pudo archivar la partida."
		return
	open_campaign()

func open_campaign():
	var result:Dictionary=campaign_save.read()
	var game
	match result.status:
		"none":
			game=CoreGame.create(randi(),int(Time.get_unix_time_from_system()))
			if campaign_save.write(game.s)!=OK:
				notice.text="No se pudo guardar la finca."
				return
		"ok","recovered":
			game=CoreGame.from_state(result.state)
		"damaged":
			notice.text="Guardado dañado. Se conservan las copias."
			return
	if game==null:
		notice.text="Actualiza el juego para abrir esta finca."
		return
	var view=preload("res://campaign.gd").new()
	view.game=game
	view.save=campaign_save
	view.host=self
	menu.hide()
	add_child(view)
	if result.status=="recovered":
		view.message("Copia anterior recuperada")
