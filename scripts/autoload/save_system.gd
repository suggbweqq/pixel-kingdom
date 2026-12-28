extends Node
## Offline persistent JSON save/load system for PIXEL KINGDOM.

const SAVE_PATH := "user://pixel_kingdom_save.json"
const SAVE_VERSION := 1

var data: Dictionary = {}


func _ready() -> void:
	load_game()


func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"unlocked_world": 1,
		"unlocked_levels": {"1": 1}, # world_str -> max unlocked level (1..8)
		"completed": {},             # "W-L" -> true
		"high_scores": {},           # "W-L" -> int
		"gems": {},                  # "W-L" -> [bool, bool, bool]
		"total_coins": 0,
		"settings": {
			"music_vol": 0.7,
			"sfx_vol": 0.85,
			"touch_opacity": 0.78,
			"touch_scale": 1.0,
			"haptics": true,
			"show_touch_on_desktop": false,
		},
		"p1_char": "sir_pip",
		"p2_char": "lyra",
		"game_beaten": false,
	}


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		data = _default_data()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		data = _default_data()
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		data = _default_data()
		return
	var def := _default_data()
	for k in def.keys():
		if not parsed.has(k):
			parsed[k] = def[k]
	if typeof(parsed["settings"]) != TYPE_DICTIONARY:
		parsed["settings"] = def["settings"]
	else:
		for sk in def["settings"].keys():
			if not parsed["settings"].has(sk):
				parsed["settings"][sk] = def["settings"][sk]
	data = parsed
	GameState.p1_char = str(data.get("p1_char", "sir_pip"))
	GameState.p2_char = str(data.get("p2_char", "lyra"))


func save_game() -> bool:
	data["p1_char"] = GameState.p1_char
	data["p2_char"] = GameState.p2_char
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


func reset_progress() -> void:
	var kept_settings: Dictionary = data.get("settings", _default_data()["settings"]).duplicate()
	data = _default_data()
	data["settings"] = kept_settings
	save_game()


func level_key(world: int, level: int) -> String:
	return "%d-%d" % [world, level]


func is_world_unlocked(world: int) -> bool:
	if world <= 1:
		return true
	return world <= int(data.get("unlocked_world", 1))


func is_level_unlocked(world: int, level: int) -> bool:
	if not is_world_unlocked(world):
		return false
	var umap: Dictionary = data.get("unlocked_levels", {"1": 1})
	return level <= int(umap.get(str(world), 1 if world == 1 else 0))


func is_level_completed(world: int, level: int) -> bool:
	var comp: Dictionary = data.get("completed", {})
	return bool(comp.get(level_key(world, level), false))


func get_level_gems(world: int, level: int) -> Array[bool]:
	var gmap: Dictionary = data.get("gems", {})
	var arr: Array = gmap.get(level_key(world, level), [false, false, false])
	var res: Array[bool] = [false, false, false]
	for i in range(mini(3, arr.size())):
		res[i] = bool(arr[i])
	return res


func get_total_gems() -> int:
	var count := 0
	var gmap: Dictionary = data.get("gems", {})
	for k in gmap.keys():
		var arr: Array = gmap[k]
		for v in arr:
			if bool(v):
				count += 1
	return count


func get_completed_count() -> int:
	var count := 0
	var comp: Dictionary = data.get("completed", {})
	for k in comp.keys():
		if bool(comp[k]):
			count += 1
	return count


func get_high_score(world: int, level: int) -> int:
	var hs: Dictionary = data.get("high_scores", {})
	return int(hs.get(level_key(world, level), 0))


func record_level_clear(world: int, level: int, score: int, coins: int, gems: Array[bool]) -> void:
	var key := level_key(world, level)
	data["completed"][key] = true
	if score > int(data["high_scores"].get(key, 0)):
		data["high_scores"][key] = score
	var prev_gems := get_level_gems(world, level)
	var merged: Array = [
		prev_gems[0] or (gems.size() > 0 and gems[0]),
		prev_gems[1] or (gems.size() > 1 and gems[1]),
		prev_gems[2] or (gems.size() > 2 and gems[2]),
	]
	data["gems"][key] = merged
	data["total_coins"] = int(data.get("total_coins", 0)) + coins

	var umap: Dictionary = data.get("unlocked_levels", {"1": 1})
	if level < 8:
		umap[str(world)] = maxi(int(umap.get(str(world), 1)), level + 1)
	elif world < 8:
		data["unlocked_world"] = maxi(int(data.get("unlocked_world", 1)), world + 1)
		umap[str(world + 1)] = maxi(int(umap.get(str(world + 1), 0)), 1)
	else:
		data["game_beaten"] = true
	data["unlocked_levels"] = umap
	save_game()


func get_setting(key: String, default_val: Variant) -> Variant:
	var s: Dictionary = data.get("settings", {})
	return s.get(key, default_val)


func set_setting(key: String, val: Variant) -> void:
	if not data.has("settings") or typeof(data["settings"]) != TYPE_DICTIONARY:
		data["settings"] = {}
	data["settings"][key] = val
	save_game()
