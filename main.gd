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
const TitleFont = preload("res://assets/fonts/title.ttf")
const TextFont = preload("res://assets/fonts/text.ttf")
func _draw():
	var unit := size.y / 135.0
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
	var width := ceili(size.x / unit)
	draw_rect(Rect2(0, 0, width, 135), Color("#ffcc86"))
	for x in range(0, width, 2):
		var ridge := roundi(48 + 8 * sin(x * 0.08) + 4 * cos(x * 0.15))
		draw_rect(Rect2(x, ridge, 2, 135 - ridge), Color("#8ab588"))
	for layer in range(2):
		var color := Color("#427c63") if layer == 0 else Color("#194d40")
		for x in range(-5, width + 12, 12):
			var base := 84 + 31 * layer + roundi(6 * sin(x * 0.07))
			var top := base - 40 - roundi(13 * cos(x + layer))
			for row in range(0, base - top, 2):
				var radius := 1 + floori(row / 4.0) - floori(row / 10.0) * 2
				draw_rect(Rect2(x - radius, top + row, radius * 2, 2), color)
			draw_rect(Rect2(x - 6, base, 12, 136 - base), color)
	draw_rect(Rect2(width * 0.5 - 54, 3, 108, 129), Color("#522e23"))
	draw_rect(Rect2(width * 0.5 - 53, 4, 106, 127), Color("#f6bd66"))
	draw_rect(Rect2(width * 0.5 - 52, 5, 104, 125), Color("#103b32"))

func _ready():
	add_child(net)
	Notice.clear()
	theme = Theme.new()
	theme.default_font = TextFont
	theme.default_font_size = 22
	resized.connect(queue_redraw)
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
	menu.add_child(item)
	return item

func title(text: String):
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	var heading := label(text)
	heading.add_theme_font_override("font", TitleFont)
	heading.add_theme_font_size_override("font_size", 44)
	heading.modulate = Color("#ffe49c")
	notice = label("")
	notice.custom_minimum_size.y = 0
	notice.modulate = Color("#ffcf87")

func button(text: String, action: Callable) -> Button:
	var item := Button.new()
	item.text = text
	item.custom_minimum_size.y = 54
	item.add_theme_font_override("font", TitleFont)
	item.add_theme_font_size_override("font_size", 34)
	item.add_theme_color_override("font_color", Color("#fff2d5"))
	for kind in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal":"#287853","hover":"#36895f","pressed":"#185639","disabled":"#25473e"}[kind]
		style.set_corner_radius_all(7)
		style.set_border_width_all(3)
		style.border_color = Color("#dfa65b") if kind != "disabled" else Color("#64786b")
		style.shadow_color = Color("#542d1b")
		style.shadow_size = 2
		style.shadow_offset.y = 2
		item.add_theme_stylebox_override(kind, style)
	item.pressed.connect(action)
	menu.add_child(item)
	preload("res://ui/finish.gd").bevel(item)
	return item

func home():
	title("")
	var logo := TextureRect.new()
	logo.texture = Logo
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size.y = 184
	var old := menu.get_child(0)
	old.replace_by(logo)
	old.queue_free()
	button("Nueva partida", new_campaign)
	button("Continuar", open_campaign).disabled = not campaign_save.exists()
	if state.seed != 0:
		button("Partida de la versión 0.2", old_farm)
	button("Ajustes", settings)
	button("Taller de arte", workshop)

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
