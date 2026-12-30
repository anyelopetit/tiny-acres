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
	net.conflict.connect(func(): view.message("Hay otra versión de tu finca en la nube. Abre Amigos"))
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
	if view.panel.visible and view.page == "Amigos":
		view.show_page("Amigos")


func field(hint: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = hint
	edit.max_length = 16
	edit.custom_minimum_size.y = 46
	view.choices.add_child(edit)
	return edit


func page() -> void:
	if said != "":
		view.line(said)
	if not net.available():
		view.line("El juego en línea todavía no está configurado en esta versión.")
		return
	if not net.on():
		view.line("Guarda tu finca en la nube y juega con tus amigos.\nEllos verán tu nombre, tu aspecto y tu finca. Tu oro y tu mochila son privados.")
		view.row("Activar", func(): act(activate.bind("")))
		var old := field("Código de otro teléfono")
		view.row("Abrir la finca de otro teléfono", func():
			if old.text.strip_edges() == "":
				old.grab_focus()
			else:
				act(activate.bind(old.text))
		)
		return
	if not net.cloud.is_empty():
		var c: Dictionary = net.cloud.state
		var s: Dictionary = view.game.s
		view.line("Tu finca se guardó también desde otro teléfono. ¿Con cuál sigues?\nLa otra se aparta, no se borra.")
		view.row("La de la nube · Nivel %d · %d XP · %d oro" % [c.level, c.xp, c.coins], use_cloud)
		view.row("La de este teléfono · Nivel %d · %d XP · %d oro" % [s.level, s.xp, s.coins], func(): act(func():
			said = "Guardada en la nube." if await net.keep_mine(view.game.s, look()) else net.why
		))
		return
	if net.social.is_empty():
		view.row("Volver a intentar", func(): act(func():
			await meet()
			said = net.why if net.social.is_empty() else ""
		))
		return
	view.row("Tu código · %s · Copiar" % net.social.code, func():
		DisplayServer.clipboard_set(net.social.code)
		said = "Código copiado."
		redraw()
	)
	var edit := field("Código de otra persona")
	view.row("Añadir", func():
		if edit.text.strip_edges() == "":
			edit.grab_focus()
		else:
			act(call_friend.bind("friend_ask", {"p_code": edit.text}))
	)
	for f in net.social.friends:
		match f.state:
			"received":
				view.row("Aceptar a %s · Nivel %d" % [f.name, f.level], func(): act(call_friend.bind("friend_answer", {"p_id": f.id, "p_accept": true})))
				view.row("Rechazar a " + f.name, func(): act(call_friend.bind("friend_answer", {"p_id": f.id, "p_accept": false})))
			"sent":
				view.line("Esperando a que %s acepte" % f.name)
			"friend":
				view.row("Visitar a %s · Nivel %d%s" % [f.name, f.level, " · Jugando ahora" if f.online else ""], func(): act(visit.bind(f)))
				if more == f.id:
					view.row("Quitar a %s de la lista" % f.name, func(): act(call_friend.bind("friend_answer", {"p_id": f.id, "p_accept": false})))
					view.row("Bloquear a " + f.name, func(): act(call_friend.bind("friend_block", {"p_id": f.id})))
				else:
					view.row("Más opciones de " + f.name, func():
						more = f.id
						redraw()
					)
	view.row("Usar mi finca en otro teléfono", func(): act(func():
		var code = await net.rpc_call("link_code")
		said = "Escribe %s en el otro teléfono. Sirve una vez y es secreto." % code if code is String else net.why
	))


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
		said = net.say(a.get("status")) if a is Dictionary and a.get("status") != "ok" else "No se pudo abrir su finca."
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
	view.panel.hide()
	view.hide()
	view.set_process(false)
	view.host.add_child(there)


func back() -> void:
	view.show()
	view.set_process(true)
	view.tick()
	meet()
