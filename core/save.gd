extends RefCounted
## Guardado con suma de control y copia anterior (issue #1).

const FORMAT := 1

var path: String


func _init(file_path := "user://farm.json") -> void:
	path = file_path


func backup_path() -> String:
	return path + ".bak"


func exists() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(backup_path())


## Escribe aparte, comprueba lo escrito y solo entonces sustituye. La anterior queda de copia.
func write(state: Dictionary) -> Error:
	var body := JSON.stringify(state)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify({"format": FORMAT, "sum": body.sha256_text(), "body": body}))
	f.close()
	if _read(tmp).is_empty():
		return ERR_FILE_CORRUPT
	# Una principal dañada nunca debe pisar una copia buena.
	if not _read(path).is_empty():
		var e := _replace(path, backup_path())
		if e != OK:
			return e
	return _replace(tmp, path)


## {status, state}. status: "ok", "recovered", "none" o "damaged".
func read() -> Dictionary:
	var main := _read(path)
	if not main.is_empty():
		return {"status": "ok", "state": main}
	var old := _read(backup_path())
	if not old.is_empty():
		return {"status": "recovered", "state": old}
	return {"status": "damaged" if exists() else "none", "state": {}}


## Para «Nueva partida»: aparta la actual sin borrarla. Llamar solo tras confirmar.
func archive() -> Error:
	for p in [path, backup_path()]:
		if FileAccess.file_exists(p):
			var e := _replace(p, p + ".old")
			if e != OK:
				return e
	return OK


static func _replace(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))


static func _read(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var box = _parse(FileAccess.get_file_as_string(p))
	if not box is Dictionary or box.get("format") != FORMAT or not box.get("body") is String:
		return {}
	if box.body.sha256_text() != box.get("sum"):
		return {}
	var state = _parse(box.body)
	return state if state is Dictionary else {}


static func _parse(text: String) -> Variant:
	var json := JSON.new()
	return _ints(json.data) if json.parse(text) == OK else null


## JSON devuelve decimales; el estado solo usa enteros.
static func _ints(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v)
		TYPE_ARRAY:
			return v.map(_ints)
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = _ints(v[k])
			return out
	return v
