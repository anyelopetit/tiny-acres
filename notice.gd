extends RefCounted
## Avisos de cosecha y de energía completa con el juego cerrado. Los programa el teléfono, sin servidor ni conexión.
## Android usa android/Harvest.java. En iPhone se dejan dos archivos que lee ios/plugins/harvest.

const Cat := preload("res://core/catalog.gd")
const PERMISSION := "android.permission.POST_NOTIFICATIONS"
const GROUP := 120   # cosechas que maduran casi a la vez van en un solo aviso
const LIMIT := 20
const NAMES := {"radish": ["rábano", "rábanos"], "carrot": ["zanahoria", "zanahorias"], "wheat": ["trigo", "trigos"],
	"corn": ["maíz", "maíces"], "tomato": ["tomate", "tomates"]}


## Se pide al regar o despejar, cuando ya hay algo de lo que avisar. Android no repregunta si se rechazó.
static func ask() -> void:
	if OS.get_name() == "Android" and not OS.get_granted_permissions().has(PERMISSION):
		OS.request_permission(PERMISSION)
	elif OS.get_name() == "iOS" and not FileAccess.file_exists("user://notices.ask"):
		_write("user://notices.ask", "1")


## Lista de {at, title, text} para los cultivos que aún crecen y la energía que falta.
static func plan(state: Dictionary, now: int) -> Array:
	var ripe := []
	for k in state.get("plots", {}):
		var p: Dictionary = state.plots[k]
		if p.crop != "" and p.watered_at >= 0 and p.watered_at + Cat.CROPS[p.crop].time > now:
			ripe.append([p.watered_at + Cat.CROPS[p.crop].time, p.crop])
	ripe.sort_custom(func(a, b): return a[0] < b[0])
	var groups := []
	for r in ripe:
		if groups.is_empty() or r[0] > groups.back().first + GROUP:
			groups.append({"first": r[0], "at": r[0], "crops": []})
		groups.back().at = r[0]
		groups.back().crops.append(r[1])
	var list := groups.slice(0, LIMIT - 1).map(func(g): return {"at": g.at, "title": "¡Cosecha lista!", "text": text(g.crops)})
	if state.has("energy"):
		var missing: int = Cat.ENERGY_BASE + Cat.ENERGY_PER_LEVEL * int(state.level) - int(state.energy)
		var full: int = int(state.energy_at) + missing * Cat.ENERGY_SECONDS
		if missing > 0 and full > now:
			list.append({"at": full, "title": "¡Energía completa!", "text": "Ya recuperaste toda tu energía. ¡Vuelve a la finca cuando quieras!"})
	return list


static func text(crops: Array) -> String:
	var kind: Array = NAMES[crops[0]]
	if crops.size() == 1:
		return "Tu %s ya se puede cosechar. ¡Tu finca te espera!" % kind[0]
	if crops.all(func(c): return c == crops[0]):
		return "Ya puedes cosechar %d %s. ¡Tu finca te espera!" % [crops.size(), kind[1]]
	return "Ya puedes cosechar %d cultivos. ¡Tu finca te espera!" % crops.size()


static func _java() -> Array:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return []
	var harvest = JavaClassWrapper.wrap("com.anyelopetit.tinyacres.Harvest")
	return [harvest, Engine.get_singleton("AndroidRuntime").getApplicationContext()] if harvest else []


static func _write(path: String, text_value: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(text_value)


static func schedule(state: Dictionary) -> void:
	if OS.get_name() == "iOS":
		_write("user://notices.json", JSON.stringify(plan(state, int(Time.get_unix_time_from_system()))))
		return
	var java := _java()
	if java.is_empty():
		return
	var id := 0
	for n in plan(state, int(Time.get_unix_time_from_system())):
		java[0].schedule(java[1], id, n.at, n.title, n.text)
		id += 1


static func clear() -> void:
	var java := _java()
	if not java.is_empty():
		java[0].clear(java[1], LIMIT)
