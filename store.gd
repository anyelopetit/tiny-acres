extends RefCounted

const Game = preload("res://game.gd")
var prefix: String
var active := -1
var recovered := false

func _init(path := "user://farm"):
	prefix = path

func read_slot(slot: int) -> Dictionary:
	var path := prefix + str(slot)
	if not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_string(path)
	var payload := raw.substr(65)
	if raw.left(65) != payload.sha256_text() + "\n":
		return {}
	var data = JSON.parse_string(payload)
	if Game.valid(data) and data.has("farm"):
		preload("res://farming.gd").upgrade(data.farm)
		for key in ["lots","removed"]:
			data.farm[key]=data.farm[key].map(func(v): return int(v))
	if Game.valid(data) and data.has("look"):
		data.look = data.look.map(func(value): return int(value))
	return data if Game.valid(data) else {}

func restore() -> Dictionary:
	active = -1
	recovered = false
	var best := {}
	for slot in range(2):
		var data := read_slot(slot)
		if data.is_empty():
			recovered = recovered or FileAccess.file_exists(prefix + str(slot))
		elif best.is_empty() or data.revision > best.revision:
			active = slot
			best = data
	return Game.initial() if best.is_empty() and not recovered else best

func save(state: Dictionary) -> bool:
	if not Game.valid(state) or (active == -1 and recovered):
		return false
	var slot := 1 if active == 0 else 0
	var payload := JSON.stringify(state)
	var file := FileAccess.open(prefix + str(slot), FileAccess.WRITE)
	if not file:
		return false
	file.store_string(payload.sha256_text() + "\n" + payload)
	file.close()
	if read_slot(slot).get("revision") != state.revision:
		return false
	active = slot
	return true

