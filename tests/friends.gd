extends SceneTree
## Dos jugadores y un segundo teléfono contra el doble local de Supabase:
## supabase/run_tests.sh "$G" --script tests/friends.gd
const Main = preload("res://main.tscn")
const Net = preload("res://net.gd")
var failed := 0
var frame := {}

func _initialize():
	run.call_deferred()

func check(ok: bool, what: String):
	if not ok:
		failed += 1
		print("FALLA: ", what)

## Espera a que se cumpla algo, como mucho `seconds`.
func until(what: String, test: Callable, seconds := 12.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await process_frame
	check(false, "no llega: " + what)
	return false

func shot(who: String, name: String):
	if DisplayServer.get_name() == "headless":
		return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	frame[who].get_texture().get_image().save_png("res://build/amigos-%s.png" % name)

## Cada jugador es el juego completo en su propia pantalla y con sus propios archivos.
func player(who: String):
	var screen := SubViewport.new()
	screen.size = Vector2i(960, 540)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(screen)
	frame[who] = screen
	var main = Main.instantiate()
	main.disk = preload("res://store.gd").new("user://friends_%s_%d_" % [who, Time.get_ticks_usec()])
	screen.add_child(main)
	await process_frame
	main.new_campaign()
	main.state.reduced = true
	await process_frame
	return main

func farm(main):
	return main.get_children().filter(func(c): return c.get("online") != null and c.get("friend") == null and not c.is_queued_for_deletion()).back()

func visit(main):
	var found = main.get_children().filter(func(c): return c.get("friend") != null and not c.is_queued_for_deletion())
	return found.back() if found else null

func press(view, start: String, type := ""):
	if not view.social.visible or view.page != "Amigos":
		view.show_page("Amigos")
	if type != "":
		view.social.stage.get_children().filter(func(c): return c is LineEdit)[0].text = type
	for b in view.social.stage.get_children():
		if b is Button and (b.text.begins_with(start) or b.tooltip_text.begins_with(start)):
			b.pressed.emit()
			await until("respuesta de " + start, func(): return not is_instance_valid(view) or not view.online.working)
			return
	check(false, "falta el botón " + start)

func run():
	var a = await player("ana")
	var b = await player("beto")
	var fa = farm(a)
	var fb = farm(b)
	check(a.net.available() and not a.net.on(), "apagado al empezar")
	fa.send({"op": "rename", "name": "Ana"})
	fb.send({"op": "rename", "name": "Beto"})
	a.state.look = [2,3,3,1,0,2,4,1,1,0,1,1]
	fa.actor.dress(a.state.look)
	fa.show_page("Amigos")
	await shot("ana", "activar")
	await press(fa, "Activar")
	await press(fb, "Activar")
	check(a.net.on() and b.net.on(), "cuentas activas: " + a.net.why)
	await until("copia en la nube", func(): return a.net.session.has("tag") and b.net.session.has("tag"))

	# Amistad por código
	await press(fa, "Añadir", "ZZZZZZZZ")
	check(fa.online.said == Net.SAYS.no_existe, "código desconocido")
	await press(fa, "Añadir", b.net.social.code.to_lower())
	check(fa.online.said == Net.SAYS.enviada, "solicitud: " + fa.online.said)
	await fb.online.meet()
	check("Ana quiere que sean amigos" in fb.info.text, "aviso de solicitud: " + fb.info.text)
	fb.show_page("Amigos")
	await shot("beto", "solicitud")
	await press(fb, "Aceptar a Ana")
	await fa.online.meet()
	await until("canales propios", func(): return fa.online.live and fa.online.live.joined and fb.online.live and fb.online.live.joined)
	check(fa.online.live.peers.is_empty(), "nadie de visita todavía")

	# Beto entra en la finca de Ana y los dos se ven
	fb.show_page("Amigos")
	check(b.net.social.friends[0].look == a.state.look, "retrato de Ana")
	await shot("beto", "lista")
	fb.show_page("Competiciones")
	check(fb.social.ranking().size()==2, "clasificación entre amigos")
	await shot("beto", "liga")
	fb.show_page("Amigos")
	await press(fb, "Visitar a Ana")
	var v = visit(b)
	check(v != null and not fb.visible, "visita abierta: " + fb.online.said)
	check(v.game.s.seed == fa.game.s.seed and v.game.s.coins != -1, "es la finca de Ana")
	await until("Ana ve a Beto", func(): return fa.online.live.peers.size() == 1)
	await until("Beto ve a Ana", func(): return v.live.peers.size() == 1)
	check(fa.online.live.peers.values()[0].name == "Beto" and v.live.peers.values()[0].body.look == a.state.look, "nombre y aspecto")
	await process_frame
	check(not v.owner_body.visible, "sin doble de la dueña cuando está dentro")
	var c: Vector2i = v.Map.EXIT + Vector2i(-2, -3)
	v.tap(c)
	fa.travel(fa.Map.EXIT + Vector2i(2, -4), {}, "")
	await until("Ana ve caminar a Beto", func(): return fa.online.live.peers.values()[0].body.position.distance_to(v.Map.to_screen(c)) < 2)
	await until("Beto ve caminar a Ana", func(): return v.live.peers.values()[0].body.position.distance_to(fa.actor.position) < 2 and fa.route.is_empty())

	# Beto riega y Ana lo recibe jugando
	var dry: Vector2i = v.Map.SPROUTS[0]
	fa.show_page("Mercado")
	v.tap(dry)
	await until("riego en la finca de Ana", func(): return fa.game.plot_state(dry) == "growing")
	check(fa.shop.visible, "no interrumpe lo que Ana tiene abierto")
	check("Beto regó" in fa.info.text and fa.game.s.water == fa.Cat.WATER_MAX, "aviso del riego: " + fa.info.text)
	fa.shop.hide()
	await shot("ana", "directo-ana")
	await shot("beto", "directo-beto")
	await until("aviso visto", func(): return a.net.social.helps.is_empty() and not a.net.busy)
	v.send({"op": "harvest", "x": dry.x, "y": dry.y})
	check(v.game.plot_state(dry) == "growing", "la visita no cosecha")

	# Ana cambia su finca y Beto lo ve sin salir
	fa.send({"op": "water", "x": fa.Map.SPROUTS[1].x, "y": fa.Map.SPROUTS[1].y})
	await until("Beto ve el cambio", func(): return v.game.plot_state(v.Map.SPROUTS[1]) == "growing")
	check(v.game.plot_state(dry) == "growing", "el riego sigue ahí")
	v.leave()
	await until("Beto se despide", func(): return fa.online.live.peers.is_empty())
	await until("Beto vuelve", func(): return fb.visible and visit(b) == null)

	# Sin conexión se sigue jugando y luego se pone al día
	var real: String = a.net.url
	a.net.url = "http://127.0.0.1:9"
	check(fa.send({"op": "water", "x": fa.Map.SPROUTS[2].x, "y": fa.Map.SPROUTS[2].y}), "jugar sin conexión")
	await create_timer(1.5).timeout
	check(not await a.net.load_social() and a.net.why == Net.OFFLINE, "corte avisado")
	a.net.url = real
	a.net.due = 0
	await until("puesta al día", func(): return a.net.session.tag == Net.tag(fa.game.s))

	# Sesión caducada
	a.net.session.until = 0
	check(await a.net.load_social() and a.net.session.until > 0, "sesión renovada: " + a.net.why)

	# Otro teléfono de Ana
	await press(fa, "Usar mi finca en otro teléfono")
	var code: String = fa.online.said.get_slice(" ", 1)
	check(code.length() == 12, "código para otro teléfono")
	var d = await player("ana2")
	var fd = farm(d)
	var first: int = fd.game.s.seed
	fd.show_page("Amigos")
	fd.social.stage.get_children().filter(func(n): return n is LineEdit)[0].text = code
	await press(fd, "Abrir la finca de otro")
	check(not d.net.cloud.is_empty(), "pregunta antes de cambiar: " + fd.online.said)
	fd.show_page("Amigos")
	await shot("ana2", "elegir")
	fd.online.use_cloud()
	await process_frame
	await process_frame
	fd = farm(d)
	check(fd.game.s.seed == fa.game.s.seed and fd.game.s.name == "Ana", "finca recuperada")
	check(d.state.look == a.state.look, "aspecto recuperado")
	check(FileAccess.get_file_as_string(d.campaign_save.path + ".antes-nube").contains(str(first)), "la otra se aparta")
	await until("amigos en el otro teléfono", func(): return d.net.social.get("friends", []).size() == 1)
	fd.send({"op": "buy", "kind": "seed", "item": "radish", "count": 1})
	d.net.due = 0
	await until("sube desde el otro teléfono", func(): return d.net.session.get("tag") == Net.tag(fd.game.s))
	fa.send({"op": "buy", "kind": "seed", "item": "radish", "count": 2})
	a.net.due = 0
	await until("choque detectado", func(): return not a.net.cloud.is_empty())
	await press(fa, "La de este teléfono")
	check(a.net.cloud.is_empty() and a.net.session.tag == Net.tag(fa.game.s), "seguir con la de este teléfono")

	# La cuenta vuelve al abrir el juego
	fa.leave()
	await process_frame
	a.net.session = {}
	a.open_campaign()
	await process_frame
	check(a.net.on(), "la cuenta se recuerda")

	# Fincas manipuladas
	var good = await b.net.rpc_call("farm_visit", {"p_id": a.net.session.get("id", b.net.social.friends[0].id)})
	check(Net.guest(good, 1) != null, "finca correcta")
	check(Net.guest(good.merged({"level": 11}, true), 1).s.level == 11, "finca de nivel 11")
	check(Net.guest(good.merged({"level": 99}, true), 1) == null, "finca de una versión más nueva")
	for change in [["seed", "x"], ["house", 99], ["sectors", ["0,0"]], ["removed", {"3,3": [64]}], ["plots", {"1,1": {"crop": "oro", "watered_at": 1}}],
			["plots", {"a,b": {"crop": "", "watered_at": 1}}], ["placed", {"1": {"kind": "coop", "x": 1, "y": 1}}], ["work", {"kind": "coop", "uid": "7", "ready_at": 1}]]:
		var bad: Dictionary = good.duplicate(true)
		bad.farm[change[0]] = change[1]
		check(Net.guest(bad, 1) == null, "finca manipulada: " + change[0])

	# Bloqueo
	await fb.online.meet()
	await press(fb, "Más opciones de Ana")
	await press(fb, "Bloquear a Ana")
	check(b.net.social.friends.is_empty(), "bloqueo")
	print("PASS: amigos, visita en directo, riego, copia en la nube y otro teléfono" if failed == 0 else "FALLAN %d" % failed)
	quit(mini(failed, 1))
