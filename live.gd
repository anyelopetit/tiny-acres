extends Node
## Canal en directo de una finca (Supabase Realtime, protocolo 1.0.0). Muestra a quien está dentro.
## Solo lleva posiciones y avisos cortos. Lo que cambia la finca pasa siempre por net.gd.

const Avatar := preload("res://avatar.gd")
const Net := preload("res://net.gd")
const Map := preload("res://core/world_map.gd")
const SPEED := 190.0
const MAX_PEERS := 8

signal news(kind: String)

var net
var view
var room := ""
var me := {}            # id, name y look de quien juega
var guest := false      # en una finca ajena se saluda siempre; en la propia, solo si hay alguien
var peers := {}
var joined := false
var socket := WebSocketPeer.new()
var opening := false
var asked := false
var retry := 0
var pause := 3000
var beat := 0
var spoke := 0
var said := ""
var count := 0


func _exit_tree() -> void:
	close()


func close() -> void:
	if joined:
		say("bye")
		socket.poll()
	joined = false
	asked = false
	socket.close()
	for id in peers.keys():
		_forget(id)


func _send(event: String, payload: Dictionary, topic := "") -> void:
	count += 1
	socket.send_text(JSON.stringify({"topic": topic if topic != "" else "realtime:" + room, "event": event,
		"payload": payload, "ref": str(count), "join_ref": "1"}))


## "at" lleva la posición; "bye", "help" y "farm" son avisos.
func say(kind: String) -> void:
	if not joined:
		return
	var a = view.actor
	_send("broadcast", {"type": "broadcast", "event": kind, "payload": {"i": me.id, "n": me.name, "l": me.look,
		"x": roundi(a.position.x), "y": roundi(a.position.y), "a": a.action, "d": a.direction}})
	spoke = Time.get_ticks_msec()


func _fail() -> void:
	close()
	retry = Time.get_ticks_msec() + pause
	pause = mini(pause * 2, 60000)


func _open() -> void:
	opening = true
	var token: String = await net.token()
	if not is_inside_tree():
		return
	opening = false
	if token == "":
		_fail()
		return
	socket = WebSocketPeer.new()
	if socket.connect_to_url(net.url.replace("http", "ws") + "/realtime/v1/websocket?vsn=1.0.0&apikey=" + net.key) != OK:
		_fail()
	set_meta("token", token)


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	socket.poll()
	match socket.get_ready_state():
		WebSocketPeer.STATE_CLOSED:
			if joined or asked:
				_fail()
			elif not opening and now >= retry:
				retry = now + pause
				_open()
		WebSocketPeer.STATE_OPEN:
			if not asked:
				asked = true
				beat = now
				_send("phx_join", {"config": {"broadcast": {"ack": false, "self": false}, "presence": {"enabled": false}, "private": true},
					"access_token": get_meta("token")})
			while socket.get_available_packet_count() > 0:
				_hear(socket.get_packet().get_string_from_utf8())
			if now - beat > 20000:
				beat = now
				_send("heartbeat", {}, "phoenix")
			if joined and (guest or not peers.is_empty()):
				var a = view.actor
				var state := "%s %s %s" % [a.position.round(), a.action, a.direction]
				if now - spoke > (200 if state != said else 4000):
					said = state
					say("at")
	for id in peers.keys():
		_move(peers[id], delta)
		if now - peers[id].heard > 13000:
			_forget(id)


func _hear(text: String) -> void:
	var m = preload("res://core/save.gd")._parse(text)
	if not m is Dictionary or m.get("topic") != "realtime:" + room or not m.get("payload") is Dictionary:
		return
	match m.get("event"):
		"phx_reply":
			if m.payload.get("status") != "ok":
				_fail()
			elif not joined:
				joined = true
				pause = 3000
				say("at")
		"phx_error", "phx_close":
			_fail()
		"system":
			if m.payload.get("status") == "error":
				_fail()
		"broadcast":
			var kind = m.payload.get("event")
			var p = m.payload.get("payload")
			if p is Dictionary and p.get("i") is String and p.i.length() == 36 and p.i != me.id:
				if kind == "bye":
					_forget(p.i)
				elif kind in ["at", "help", "farm"]:
					_place(p)
					if kind != "at":
						news.emit(kind)


func _place(p: Dictionary) -> void:
	if not p.get("x") is int or not p.get("y") is int or not p.get("d") is int or not Avatar.FRAMES.has(p.get("a")) \
			or not p.get("n") is String or not Net.look_ok(p.get("l")):
		return
	var goal := Vector2(clampi(p.x, -32 * Map.SIZE, 32 * Map.SIZE), clampi(p.y, 0, 32 * Map.SIZE))
	if not peers.has(p.i):
		if peers.size() >= MAX_PEERS:
			return
		var body := Avatar.new()
		body.look = p.l.duplicate()
		view.props.add_child(body)
		body.position = goal
		var tag := Label.new()
		tag.text = p.n.left(16)
		tag.size = Vector2(140, 20)
		tag.position = Vector2(-70, -86)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 14)
		tag.add_theme_constant_override("outline_size", 5)
		tag.add_theme_color_override("font_outline_color", Color("422112"))
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(tag)
		peers[p.i] = {"body": body, "name": tag.text, "action": "idle", "since": 0, "stride": 0.0}
		view.message("%s está en la finca" % tag.text)
	var peer: Dictionary = peers[p.i]
	if peer.body.look != p.l:
		peer.body.dress(p.l)
	if p.a != peer.action:
		peer.action = p.a
		peer.since = Time.get_ticks_msec()
	peer.goal = goal
	peer.facing = posmod(p.d, 8)
	peer.heard = Time.get_ticks_msec()


func _move(peer: Dictionary, delta: float) -> void:
	var body = peer.body
	var way: Vector2 = peer.goal - body.position
	if way.length() > 500:
		body.position = peer.goal
	elif way.length() > 1:
		body.position = body.position.move_toward(peer.goal, delta * SPEED)
		peer.stride += delta
		body.pose("walk", roundi(way.angle() / (PI / 4)), peer.stride * 1.6)
		return
	var t: int = Time.get_ticks_msec() - peer.since
	if peer.action in ["idle", "walk"] or (t > 700 and peer.action != "chop"):
		body.pose("idle", peer.facing, 0.0 if view.host.state.reduced else Time.get_ticks_msec() / 2000.0)
	else:
		body.pose(peer.action, peer.facing, t / 700.0)


func _forget(id: String) -> void:
	if peers.has(id):
		peers[id].body.queue_free()
		peers.erase(id)
