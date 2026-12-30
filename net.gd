extends Node
## Cuenta en línea de la finca abierta y su copia en la nube. Sin configurar o sin activar no usa la red.
## Todo pasa por las funciones de supabase/migrations. El juego local nunca espera a la conexión.

const CoreSave := preload("res://core/save.gd")
const CoreGame := preload("res://core/game.gd")
const Map := CoreGame.Map
const Cat := CoreGame.Cat
const OFFLINE := "Sin conexión. Tu finca sigue funcionando."
const SAYS := {"no_existe": "No encontramos ese código.", "eres_tu": "Ese es tu propio código.", "ya_amigos": "Ya son amigos.",
	"enviada": "Solicitud enviada.", "aceptada": "¡Ya son amigos!", "eliminada": "Ya no está en tu lista.",
	"bloqueado": "Listo. No volverán a verse.", "demasiadas": "Tienes demasiadas solicitudes pendientes.",
	"enlazado": "Finca encontrada.", "ya_enlazado": "Este teléfono ya tiene una cuenta.",
	"no_sois_amigos": "Ya no son amigos.", "sin_finca": "Todavía no ha guardado su finca en la nube.",
	"no_necesita": "Ese cultivo ya está regado.",
	"ya_ayudaste": "Ya hiciste tus cinco riegos de hoy aquí."}

signal free
signal synced        # la copia en la nube quedó al día
signal conflict      # hay otra versión en la nube; ver `cloud`

var url := str(ProjectSettings.get_setting("tiny_acres/supabase_url", "")).trim_suffix("/")
var key := str(ProjectSettings.get_setting("tiny_acres/supabase_key", ""))
var session := {}
var social := {}
var cloud := {}
var why := ""
var busy := false
var queued := {}
var due := 0


func _ready() -> void:
	if OS.is_debug_build() and OS.has_environment("TINY_ACRES_URL"):
		url = OS.get_environment("TINY_ACRES_URL")
		key = "local"


## Cada finca local tiene su propia cuenta, guardada junto a ella.
func open(farm_path: String) -> void:
	var file := farm_path + ".net"
	if session.get("file") == file:
		return
	social = {}
	cloud = {}
	queued = {}
	var kept = CoreSave._parse(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else {}
	session = kept if kept is Dictionary else {}
	session.file = file


func available() -> bool:
	return url != "" and key != ""


func on() -> bool:
	return available() and session.get("joined", false)


func _write(mine: Dictionary) -> void:
	var tmp: String = mine.file + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f and f.store_string(JSON.stringify(mine)):
		f.close()
		CoreSave._replace(tmp, mine.file)


# --- Conexión ------------------------------------------------------------------

## Devuelve [código HTTP, contenido]. El código 0 significa sin conexión.
func _post(route: String, body: Dictionary, token := "") -> Array:
	var r := HTTPRequest.new()
	r.timeout = 12
	r.max_redirects = 0
	r.body_size_limit = 2000000
	add_child(r)
	var headers := ["apikey: " + key, "Content-Type: application/json"]
	if token != "":
		headers.append("Authorization: Bearer " + token)
	if r.request(url + route, headers, HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		r.queue_free()
		return [0, null]
	var a: Array = await r.request_completed
	r.queue_free()
	return [a[1] if a[0] == HTTPRequest.RESULT_SUCCESS else 0, CoreSave._parse(a[3].get_string_from_utf8())]


func _keep(mine: Dictionary, answer: Variant) -> bool:
	if not answer is Dictionary or not answer.get("access_token") is String or not answer.get("refresh_token") is String:
		return false
	mine.access = answer.access_token
	mine.refresh = answer.refresh_token
	mine.until = int(Time.get_unix_time_from_system()) + int(answer.get("expires_in", 3600)) - 60
	_write(mine)
	return true


func _renew(mine: Dictionary) -> bool:
	var a := await _post("/auth/v1/token?grant_type=refresh_token", {"refresh_token": mine.get("refresh", "")})
	if a[0] == 200 and _keep(mine, a[1]):
		return true
	why = "La sesión caducó. Vuelve a entrar con un código." if a[0] in [400, 401, 403] else OFFLINE
	if a[0] in [400, 401, 403]:
		mine.joined = false
		mine.erase("access")
		_write(mine)
	return false


## Testigo vigente para el canal en directo, o "" si no hay conexión.
func token() -> String:
	while busy:
		await free
	if not on():
		return ""
	var mine := session
	busy = true
	var ok: bool = mine.get("until", 0) > Time.get_unix_time_from_system() or await _renew(mine)
	busy = false
	free.emit()
	return mine.access if ok else ""


## Las llamadas van de una en una para no renovar dos veces la sesión. Devuelve null si falla.
func rpc_call(what: String, args := {}) -> Variant:
	while busy:
		await free
	if not available() or not session.has("access"):
		why = OFFLINE
		return null
	var mine := session
	busy = true
	var a := [401, null]
	if mine.get("until", 0) > Time.get_unix_time_from_system():
		a = await _post("/rest/v1/rpc/" + what, args, mine.access)
	if a[0] == 401:
		a = await _post("/rest/v1/rpc/" + what, args, mine.access) if await _renew(mine) else [-1, null]
	busy = false
	free.emit()
	if a[0] == 200 and is_same(mine, session):
		return a[1]
	if a[0] >= 0:
		why = OFFLINE if a[0] == 0 else "El servicio no pudo responder. Inténtalo más tarde."
	return null


## Crea la cuenta o, con un código de otro teléfono, abre la que ya existe.
func join(code := "") -> bool:
	if not session.has("access"):
		while busy:
			await free
		busy = true
		var mine := session
		var a := await _post("/auth/v1/signup", {"data": {}})
		busy = false
		free.emit()
		if a[0] != 200 or not _keep(mine, a[1]):
			why = OFFLINE if a[0] == 0 else "No se pudo activar. Inténtalo más tarde."
			return false
	if code != "":
		var answer = await rpc_call("device_link", {"p_code": code})
		# «ya_enlazado» sin haber terminado de entrar es la respuesta que se perdió la vez anterior.
		if answer not in ["enlazado", "ya_enlazado"]:
			if answer != null:
				why = SAYS.get(answer, OFFLINE)
			return false
	session.joined = true
	session.base = 0
	session.erase("tag")
	_write(session)
	return true


func load_social() -> bool:
	var a = await rpc_call("friend_list")
	if a is Dictionary and a.get("friends") is Array and a.get("helps") is Array:
		social = a
		return true
	return false


static func say(answer: Variant) -> String:
	return SAYS.get(answer, "No se pudo completar.")


# --- Copia en la nube ----------------------------------------------------------

static func tag(state: Dictionary) -> String:
	return "%d:%d" % [state.seed, state.rev]


## Anota la finca para subirla en segundo plano. Se llama después de guardar en el teléfono.
func touch(state: Dictionary, look: Array, wait := 3.0) -> void:
	if not on() or not cloud.is_empty() or tag(state) == session.get("tag", ""):
		return
	queued = {"state": state.duplicate(true), "look": look.duplicate()}
	due = Time.get_ticks_msec() + int(wait * 1000)


func _process(_delta) -> void:
	if not queued.is_empty() and not busy and Time.get_ticks_msec() >= due:
		push()


func _notification(what) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and not queued.is_empty() and not busy:
		push()


func push(force := false) -> bool:
	if queued.is_empty() or not on():
		return false
	var mine := session
	var sent := queued
	queued = {}
	# El mismo identificador se repite hasta tener respuesta, para no chocar con un envío propio.
	if not mine.has("push"):
		mine.push = Crypto.new().generate_random_bytes(16).hex_encode()
		_write(mine)
	var a = await rpc_call("farm_push", {"p_base": mine.get("base", 0), "p_push": mine.push,
		"p_state": sent.state, "p_look": sent.look, "p_force": force})
	if not a is Dictionary:
		if is_same(mine, session) and queued.is_empty():
			queued = sent
			due = Time.get_ticks_msec() + 20000
		return false
	if a.get("status") == "conflict":
		cloud = a
		conflict.emit()
		return false
	mine.base = a.version
	mine.tag = tag(sent.state)
	mine.erase("push")
	_write(mine)
	synced.emit()
	return true


## Mira si otro teléfono guardó después. Devuelve la finca de la nube si se puede usar sin preguntar.
func pull(game) -> Dictionary:
	var a = await rpc_call("farm_pull", {"p_base": session.get("base", 0)})
	if not a is Dictionary or not a.get("state") is Dictionary or a.get("push") == session.get("push", ""):
		return {}
	cloud = a
	if tag(game.s) == session.get("tag", ""):
		return a
	conflict.emit()
	return {}


## El jugador eligió la finca de la nube, o no había nada que perder en este teléfono.
func adopted() -> void:
	session.base = cloud.version
	session.tag = tag(cloud.state)
	session.erase("push")
	cloud = {}
	queued = {}
	_write(session)


## El jugador eligió la de este teléfono. El servidor aparta la otra.
func keep_mine(state: Dictionary, look: Array) -> bool:
	var other := cloud
	cloud = {}
	queued = {"state": state.duplicate(true), "look": look.duplicate()}
	if await push(true):
		return true
	cloud = other
	queued = {}
	return false


# --- Fincas ajenas -------------------------------------------------------------

static func look_ok(v: Variant) -> bool:
	if not v is Array or v.size() != 12:
		return false
	for i in 12:
		if not v[i] is int or v[i] < 0 or v[i] >= preload("res://catalogs/art.gd").LIMITS[i]:
			return false
	return true


static func _cell(k: Variant, size := Map.SIZE) -> bool:
	if not k is String or k.length() > 5:
		return false
	var c := CoreGame.cell_of(k) if k.count(",") == 1 else -Vector2i.ONE
	return CoreGame.key(c) == k and Rect2i(0, 0, size, size).has_point(c)


static func _between(v: Variant, low: int, high: int) -> bool:
	return v is int and v >= low and v <= high


## Lo recibido se comprueba entero antes de dibujarlo. Devuelve null si algo no cuadra.
static func guest(v: Variant, now: int) -> RefCounted:
	if not v is Dictionary or not v.get("farm") is Dictionary or not look_ok(v.get("look")) or not v.get("name") is String or not _between(v.get("level"), 0, Cat.MAX_LEVEL):
		return null
	var f: Dictionary = v.farm
	if not _between(f.get("seed"), 0, 0xffffffff) or not _between(f.get("house"), 0, Cat.HOUSE.size() - 1):
		return null
	for k in ["work", "removed", "plots", "placed"]:
		if not f.get(k) is Dictionary or f[k].size() > 4096:
			return null
	if not f.get("sectors") is Array or f.sectors.size() > 36:
		return null
	for k in f.sectors:
		if not _cell(k, Map.SIZE / Map.SECTOR) or not Map.is_inner_sector(CoreGame.cell_of(k)):
			return null
	for k in f.removed:
		if not _cell(k, Map.SIZE / Map.SECTOR) or not f.removed[k] is Array or f.removed[k].size() > 64:
			return null
		for i in f.removed[k]:
			if not _between(i, 0, 63):
				return null
	for k in f.plots:
		var p = f.plots[k]
		if not _cell(k) or not p is Dictionary or not (p.get("crop") is String and (p.crop == "" or Cat.CROPS.has(p.crop))) or not p.get("watered_at") is int:
			return null
	for uid in f.placed:
		var b = f.placed[uid]
		if not b is Dictionary or not b.get("kind") is String or not Cat.BUILDINGS.has(b.kind) or not _between(b.get("x"), 0, Map.SIZE - 1) \
				or not _between(b.get("y"), 0, Map.SIZE - 1) or not _between(b.get("rot"), 0, 3) or not b.get("batch_at", 0) is int:
			return null
	if not f.work.is_empty():
		if not f.work.get("ready_at") is int or not (_between(f.work.get("stage"), 0, Cat.HOUSE.size() - 1) if f.work.get("kind") == "house"
				else f.work.get("uid") is String and f.placed.has(f.work.uid)):
			return null
	var g = CoreGame.create(f.seed, now)
	for k in ["house", "work", "sectors", "removed", "plots", "placed"]:
		g.s[k] = f[k]
	g.s.level = v.level
	g.s.name = v.name.left(16)
	for h in v.helps if v.get("helps") is Array else []:
		if h is Dictionary and h.get("at") is int and g.s.plots.has(h.get("cell")) and g.s.plots[h.cell].crop != "" and g.s.plots[h.cell].watered_at < 0:
			g.s.plots[h.cell].watered_at = mini(h.at, now)
	return g
