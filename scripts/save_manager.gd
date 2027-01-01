class_name SaveManager
extends RefCounted

const SETTINGS_PATH := "user://settings.json"
const SAVES_DIR := "user://saves/"
const CUSTOM_PATTERNS_PATH := "user://custom_patterns.json"

static var settings: Dictionary = {
	"sound": false,
	"haptics": false,
	"auto_highlight": true,
	"wrong_color_lock": false,
	"fabric_theme": "cream", # cream, white, linen, dark
	"show_grid": true,
}

static func ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES_DIR)

static func load_settings() -> void:
	ensure_dirs()
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		for k in parsed.keys():
			settings[k] = parsed[k]

static func save_settings() -> void:
	ensure_dirs()
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(settings))
	f.close()

static func get_fabric_colors() -> Dictionary:
	match settings.get("fabric_theme", "cream"):
		"white":
			return {
				"bg": Color("#FFFFFF"),
				"hole": Color("#E4E6E8"),
				"grid": Color("#D0D5DC"),
				"grid10": Color("#95A0B0"),
				"text": Color("#2A2F38"),
			}
		"linen":
			return {
				"bg": Color("#E8DCC8"),
				"hole": Color("#CBBBA0"),
				"grid": Color("#BFA98A"),
				"grid10": Color("#8A7355"),
				"text": Color("#382B1E"),
			}
		"dark":
			return {
				"bg": Color("#242933"),
				"hole": Color("#1A1E26"),
				"grid": Color("#384050"),
				"grid10": Color("#5C6880"),
				"text": Color("#EAECEF"),
			}
		_:
			return {
				"bg": Color("#F6EFE2"),
				"hole": Color("#DDD2BE"),
				"grid": Color("#D0C3AA"),
				"grid10": Color("#9C8B6E"),
				"text": Color("#33291F"),
			}

static func _save_path(pattern_id: String) -> String:
	return SAVES_DIR + pattern_id.replace("/", "_").replace(" ", "_") + ".json"

static func save_progress(pattern_id: String, stitched: Array, width: int, height: int, stitch_order: Array = []) -> void:
	ensure_dirs()
	var total := 0
	for v in stitched:
		if int(v) > 0:
			total += 1
	var data := {
		"pattern_id": pattern_id,
		"width": width,
		"height": height,
		"stitched": stitched,
		"stitch_order": stitch_order,
		"stitched_count": total,
		"updated_at": int(Time.get_unix_time_from_system()),
	}
	var f := FileAccess.open(_save_path(pattern_id), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

static func load_progress(pattern_id: String) -> Dictionary:
	var p := _save_path(pattern_id)
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}

static func delete_progress(pattern_id: String) -> void:
	var p := _save_path(pattern_id)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)

static func load_custom_patterns() -> Array:
	ensure_dirs()
	if not FileAccess.file_exists(CUSTOM_PATTERNS_PATH):
		return []
	var f := FileAccess.open(CUSTOM_PATTERNS_PATH, FileAccess.READ)
	if f == null:
		return []
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_ARRAY:
		return parsed
	return []

static func save_custom_patterns(patterns: Array) -> void:
	ensure_dirs()
	var f := FileAccess.open(CUSTOM_PATTERNS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(patterns))
	f.close()
