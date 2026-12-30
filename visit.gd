extends "res://campaign.gd"
## Visita a la finca de un amigo. Se pasea y se riega; todo lo demás es solo del dueño.

var friend := {}
var left := 0
var owner_look := []
var live
var title := Label.new()
var fetching := false
var owner_body := preload("res://avatar.gd").new()


func _ready():
	super()
	hud.hide()
	var top := HBoxContainer.new()
	add_child(top)
	top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = MOUSE_FILTER_IGNORE
	button(top, "Volver a mi finca", leave)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_stylebox_override("normal", skin("204539"))
	top.add_child(title)
	button(top, "−", zoom_by.bind(0.8))
	button(top, "+", zoom_by.bind(1.25))
	button(top, "Centrar", center)
	info.reparent(self)
	info.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	info.grow_vertical = GROW_DIRECTION_BEGIN
	# Mientras el dueño no está conectado, su granjero saluda junto a la casa.
	owner_body.look = owner_look.duplicate()
	board.add_child(owner_body)
	owner_body.position = Map.to_screen(Map.EXIT + Vector2i(-1, 1))
	live = online.join_room(self, friend.id, true)
	live.news.connect(func(kind):
		if kind == "farm":
			fetch()
	)
	message("Pasea y toca un cultivo seco para ayudar con el riego")


func refresh():
	title.text = "Finca de %s · Nivel %d" % [friend.name, game.s.level]
	if Time.get_ticks_msec() >= until:
		info.text = "Puedes regar %d cultivos más hoy" % left if left > 0 else "Ya hiciste tus riegos de hoy. ¡Gracias por la visita!"
	redraw()


func tick():
	last = now()
	game.tick(last)
	refresh()


func _process(delta):
	super(delta)
	owner_body.visible = not live.peers.has(friend.id)
	owner_body.pose("idle" if host.state.reduced else "wave", 2, Time.get_ticks_msec() / 1400.0)


func leave():
	if not route.is_empty() or animation != "":
		return
	online.back()
	queue_free()


func tap(c: Vector2i):
	target = c
	if left > 0 and game.plot_state(c) == "dry":
		travel(c, {"op": "water", "x": c.x, "y": c.y}, "water")
	elif game.walkable(c):
		travel(c, {}, "")


## Único gesto que llega al dueño. El servidor decide si vale.
func send(op: Dictionary) -> bool:
	if op.get("op") != "water" or game.plot_state(Vector2i(op.x, op.y)) != "dry":
		return false
	help(Game.key(Vector2i(op.x, op.y)))
	return true


func help(key: String):
	var plot: Dictionary = game.s.plots[key]
	plot.watered_at = game.s.time
	cached_phase = {}
	redraw()
	var a = await online.net.rpc_call("farm_help", {"p_id": friend.id, "p_cell": key})
	if not is_inside_tree():
		return
	var answer: String = a.get("status", "") if a is Dictionary else ""
	if a is Dictionary:
		left = a.get("left", left)
	if answer != "gracias":
		plot.watered_at = -1
		cached_phase = {}
	message(online.net.why if answer == "" else "¡Riego hecho! %s lo verá en su finca." % friend.name if answer == "gracias" else online.net.say(answer))
	refresh()
	if answer == "gracias":
		live.say("help")


## El dueño cambió algo: se vuelve a pedir su finca, sin mover a nadie.
func fetch():
	if fetching:
		return
	fetching = true
	var a = await online.net.rpc_call("farm_visit", {"p_id": friend.id})
	fetching = false
	if not is_inside_tree() or not a is Dictionary:
		return
	var next = online.net.guest(a, now()) if a.get("status") == "ok" else null
	if next == null or next.s.seed != game.s.seed:
		leave()
		return
	game = next
	left = a.left
	cached_phase = {}
	board.set_meta("revision", -1)
	if route.is_empty() and not game.walkable(player):
		player = Map.EXIT
		actor.position = Map.to_screen(player)
	refresh()
