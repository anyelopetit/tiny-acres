extends Node
## Une la finca abierta con su cuenta: copia en la nube, riegos recibidos, panel de amigos y visitas.

const POLL := 30000

var net
var view
var live
var said := ""
var more := ""          # amigo con las opciones abiertas
var asking := 0
var working := false
var friends_known := -1


func _ready() -> void:
	net = view.host.net
	net.open(view.save.path)
	net.conflict.connect(func():
		view.message("Hay otra versión de tu finca en la nube. Abre Amigos")
		said = ""
		redraw()
	)
	net.synced.connect(func():
		if live and not live.peers.is_empty():
			live.say("farm")
	)
	if net.on():
		start()


func look() -> Array:
	return view.actor.look


func start() -> void:
	if not net.cloud.is_empty():
		return
	var found: Dictionary = await net.pull(view.game)
	if not is_inside_tree():
		return
	if not found.is_empty():
		use_cloud()
		return
	changed(0.0)
	await meet()


## La finca se guardó en el teléfono: súbela cuando haya un momento. Con visita, enseguida.
func changed(wait := 3.0) -> void:
	net.touch(view.game.s, look(), minf(wait, 0.5) if live and not live.peers.is_empty() else wait)


func _process(_delta) -> void:
	if net.on() and Time.get_ticks_msec() >= asking and view.save.exists():
		asking = Time.get_ticks_msec() + POLL
		meet()


func _notification(what) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and net and net.on() and view.visible:
		start()


## Trae amigos y riegos pendientes, y entra en el canal de la propia finca.
func meet() -> void:
	asking = Time.get_ticks_msec() + POLL
	if not await net.load_social() or not is_inside_tree():
		return
	var asked: Array = net.social.friends.filter(func(f): return f.state == "received")
	if asked.size() > maxi(friends_known, 0):
		view.message("%s quiere que sean amigos. Abre Amigos" % asked.back().name)
	friends_known = asked.size()
	if view.social.visible and not working and not view.social.editing():
		redraw()
	take_helps()
	if live == null and view.visible and net.social.friends.any(func(f): return f.state == "friend"):
		live = join_room(view, net.social.id, false)
		live.news.connect(func(kind):
			if kind == "help":
				meet()
		)


func join_room(where, id: String, guest: bool):
	var node := preload("res://live.gd").new()
	node.net = net
	node.view = where
	node.room = "farm:" + id
	node.guest = guest
	node.me = {"id": net.social.id, "name": view.game.s.name if view.game.s.name != "" else "Granjero", "look": look()}
	where.add_child(node)
	return node


## Cada riego se aplica una vez: su número queda guardado con la finca antes de darlo por visto.
func take_helps() -> void:
	var done := []
	var names := {}
	for h in net.social.helps:
		var c: Vector2i = view.Game.cell_of(str(h.cell)) if str(h.cell).count(",") == 1 else -Vector2i.ONE
		var r: String = view.quiet({"op": "helped", "x": c.x, "y": c.y, "at": h.at, "id": "help-%d" % h.id})
		if r == "save":
			break
		done.append(h.id)
		if r == "":
			names[h.name] = names.get(h.name, 0) + 1
	if done.is_empty():
		return
	net.social.helps = []
	for n in names:
		view.message("%s regó %d de tus cultivos" % [n, names[n]] if names[n] > 1 else "%s regó uno de tus cultivos" % n)
	changed(0.0)
	await net.rpc_call("helps_seen", {"p_ids": done})


# --- Panel ---------------------------------------------------------------------

## Ejecuta algo que espera a la red y vuelve a dibujar el panel si sigue abierto.
func act(job: Callable) -> void:
	if working:
		return
	working = true
	said = "Conectando…"
	redraw()
	await job.call()
	working = false
	if said == "Conectando…":
		said = ""
	if is_inside_tree():
		redraw()


func redraw() -> void:
	if view.social.visible:
		view.social.render()


func activate(code: String) -> void:
	if not await net.join(code):
		said = net.why
		return
	said = ""
	await start()


func call_friend(what: String, args: Dictionary) -> void:
	var answer = await net.rpc_call(what, args)
	said = net.why if answer == null else net.say(answer)
	more = ""
	if answer != null and is_inside_tree():
		await meet()


## Cambia a la finca de la nube. La de este teléfono queda en un archivo aparte.
func use_cloud() -> void:
	var state: Dictionary = net.cloud.state
	if view.Game.from_state(state) == null:
		said = "La finca de la nube es de otra versión del juego. Actualiza la aplicación."
		redraw()
		return
	if net.tag(view.game.s) != net.session.get("tag", ""):
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(view.save.path), ProjectSettings.globalize_path(view.save.path + ".antes-nube")) != OK:
			said = "No se pudo apartar la finca de este teléfono."
			redraw()
			return
	if view.save.write(state) != OK:
		said = "No se pudo guardar la finca."
		redraw()
		return
	if net.look_ok(net.cloud.get("look")) and net.cloud.look != look():
		view.host.update_value("look", net.cloud.look)
	net.adopted()
	view.reopen()


# --- Visitas -------------------------------------------------------------------

func visit(f: Dictionary) -> void:
	var a = await net.rpc_call("farm_visit", {"p_id": f.id})
	if a == null:
		said = net.why
		return
	var game = net.guest(a, view.now()) if a is Dictionary and a.get("status") == "ok" else null
	if game == null:
		said = net.say(a.get("status")) if a is Dictionary and a.get("status") != "ok" else "No se pudo abrir su finca. Comprueben que ambos tienen el juego actualizado."
		return
	if not is_inside_tree() or view.animation != "" or not view.route.is_empty():
		return
	if live:
		live.queue_free()
		live = null
	said = ""
	var there := preload("res://visit.gd").new()
	there.host = view.host
	there.game = game
	there.online = self
	there.friend = f
	there.left = a.left
	there.owner_look = a.look
	view.social.hide()
	view.workshop.hide()
	view.hide()
	view.set_process(false)
	view.host.add_child(there)


func back() -> void:
	view.show()
	view.set_process(true)
	view.tick()
	meet()
