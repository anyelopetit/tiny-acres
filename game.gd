extends RefCounted

static func initial() -> Dictionary:
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://catalog.json"))
	state.merge({"seed": 0, "revision": 0, "operations": [],
		"volume": 80, "vibration": true, "reduced": false})
	return state

static func valid(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var defaults := initial()
	for key in defaults:
		if not data.has(key):
			return false
		if defaults[key] is float or defaults[key] is int:
			if not (data[key] is float or data[key] is int) or data[key] < 0 or int(data[key]) != data[key]:
				return false
		elif typeof(data[key]) != typeof(defaults[key]):
			return false
	if data.has("farm") and (data.level>10 or not preload("res://farming.gd").valid(data.farm)):
		return false
	if data.has("look"):
		if not data.look is Array or data.look.size() != 12:
			return false
		for i in range(12):
			var v = data.look[i]
			if not (v is int or v is float) or v != int(v) or v < 0 or v >= preload("res://catalogs/art.gd").LIMITS[i]:
				return false
	return data.version == 1 and data.volume <= 100 and data.operations.size() == data.revision

static func change(state: Dictionary, id: String, key: String, value: Variant) -> Dictionary:
	if id.is_empty() or id in state.operations or key not in ["seed", "volume", "vibration", "reduced", "look"]:
		return {}
	if key == "seed" and (state.seed != 0 or value <= 0):
		return {}
	var next := state.duplicate(true)
	next[key] = value
	next.operations.append(id)
	next.revision += 1
	return next if valid(next) else {}

