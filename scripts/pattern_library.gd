class_name PatternLibrary
extends RefCounted

const SYMBOLS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

const CATEGORIES := [
	"All",
	"In Progress",
	"Mini / Icon",
	"Portrait",
	"Landscape",
	"Panorama",
	"Custom",
]

# Size presets from the design table (120x160 is the smallest resolution)
const SIZE_PRESETS := [
	{"label": "Portrait\n120×160", "w": 120, "h": 160},
	{"label": "Landscape\n160×120", "w": 160, "h": 120},
	{"label": "Wide 16:9\n240×135", "w": 240, "h": 135},
	{"label": "Panorama\n250×125", "w": 250, "h": 125},
	{"label": "Epic 1:1\n250×250", "w": 250, "h": 250},
]

# DMC-inspired color palette for custom pattern creator & photo converter
const DMC_PALETTE := [
	{"code": "310", "name": "Black", "hex": "#1B1B1E"},
	{"code": "B5200", "name": "Snow White", "hex": "#FFFFFF"},
	{"code": "666", "name": "Bright Red", "hex": "#E31D42"},
	{"code": "817", "name": "Coral Red", "hex": "#BB051F"},
	{"code": "602", "name": "Cranberry", "hex": "#E24874"},
	{"code": "970", "name": "Pumpkin", "hex": "#F78B13"},
	{"code": "742", "name": "Tangerine", "hex": "#FFBC3B"},
	{"code": "307", "name": "Lemon", "hex": "#FDED54"},
	{"code": "906", "name": "Parrot Green", "hex": "#7FB335"},
	{"code": "700", "name": "Bright Green", "hex": "#07731B"},
	{"code": "996", "name": "Electric Blue", "hex": "#30C2EC"},
	{"code": "798", "name": "Delft Blue", "hex": "#466A8E"},
	{"code": "311", "name": "Navy Blue", "hex": "#1C5066"},
	{"code": "552", "name": "Violet", "hex": "#803A6B"},
	{"code": "210", "name": "Lavender", "hex": "#C39FC3"},
	{"code": "434", "name": "Light Brown", "hex": "#985E33"},
	{"code": "898", "name": "Coffee Brown", "hex": "#492A13"},
	{"code": "945", "name": "Tawny", "hex": "#FBD5BB"},
	{"code": "318", "name": "Steel Gray", "hex": "#ABABAB"},
	{"code": "414", "name": "Dark Gray", "hex": "#8C8C8C"},
]

static var _cached_defaults: Array = []

static func get_all_patterns() -> Array:
	if _cached_defaults.is_empty():
		_cached_defaults = _built_in_patterns()
	var list: Array = _cached_defaults.duplicate()
	var custom := SaveManager.load_custom_patterns()
	for p in custom:
		list.append(p)
	return list

static func _color_dist_sq(a: Color, b: Color) -> float:
	var dr := a.r - b.r
	var dg := a.g - b.g
	var db := a.b - b.b
	return dr * dr * 0.299 + dg * dg * 0.587 + db * db * 0.114

# Load an artwork JPG from res://assets/patterns/, resize to (w, h),
# quantize cleanly to 32 distinct high-contrast colors with zero dithering,
# and assign symbols A-Z then 0-9 in reading order (top-left is always A).
static func _load_image_pattern(id: String, title: String, category: String, difficulty: String, path: String, w: int, h: int, max_colors: int = 32) -> Dictionary:
	var tex: Texture2D = load(path)
	var img: Image = null
	if tex != null:
		img = tex.get_image()
	if img == null or img.is_empty():
		return {}
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)

	# 1) Greedy max-contrast palette extraction using perceptual color distance
	var buckets: Dictionary = {}
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			# Coarse 5-bit per channel quantization to group pixels
			var key := (int(c.r * 31.0) << 10) | (int(c.g * 31.0) << 5) | int(c.b * 31.0)
			if not buckets.has(key):
				buckets[key] = {"count": 1, "r": c.r, "g": c.g, "b": c.b}
			else:
				var b: Dictionary = buckets[key]
				b["count"] = int(b["count"]) + 1
				b["r"] = float(b["r"]) + c.r
				b["g"] = float(b["g"]) + c.g
				b["b"] = float(b["b"]) + c.b

	var ranked: Array = []
	for b in buckets.values():
		var cnt := float(b["count"])
		ranked.append({
			"count": int(b["count"]),
			"col": Color(float(b["r"]) / cnt, float(b["g"]) / cnt, float(b["b"]) / cnt),
		})
	ranked.sort_custom(func(a, b): return int(a["count"]) > int(b["count"]))

	# Pick up to max_colors that are visually distinct from already-picked colors
	var picked: Array = []
	var min_dist_sq := 0.012
	for item in ranked:
		if picked.size() >= max_colors:
			break
		var cand: Color = item["col"]
		var too_close := false
		for p in picked:
			if _color_dist_sq(cand, p) < min_dist_sq:
				too_close = true
				break
		if not too_close:
			picked.append(cand)
	# Backfill if fewer than max_colors passed the strict distance threshold
	if picked.size() < max_colors:
		for item in ranked:
			if picked.size() >= max_colors:
				break
			var cand: Color = item["col"]
			if not picked.has(cand):
				picked.append(cand)

	# 2) Map every pixel to nearest picked color (no dithering)
	var raw_grid: Array = []
	raw_grid.resize(w * h)
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var best_i := 0
			var best_d := 999.0
			for i in range(picked.size()):
				var d := _color_dist_sq(c, picked[i])
				if d < best_d:
					best_d = d
					best_i = i
			raw_grid[y * w + x] = best_i

	# 3) Re-index in reading order so top-left is always A (then B, C, ... Z, 0-9)
	var old_to_new: Dictionary = {}
	var palette: Array = []
	var grid: Array = []
	grid.resize(w * h)
	var next_id := 1
	for i in range(raw_grid.size()):
		var oid := int(raw_grid[i])
		if not old_to_new.has(oid):
			old_to_new[oid] = next_id
			var raw_c: Color = picked[oid]
			var c := Color.from_hsv(raw_c.h, minf(1.0, raw_c.s * 1.55), minf(1.0, raw_c.v * 1.38))
			palette.append({
				"id": next_id,
				"symbol": SYMBOLS.substr((next_id - 1) % SYMBOLS.length(), 1),
				"hex": "#" + c.to_html(false),
				"name": "Color " + str(next_id),
				"code": "ART" + str(next_id),
			})
			next_id += 1
		grid[i] = int(old_to_new[oid])

	return {
		"id": id,
		"title": title,
		"category": category,
		"difficulty": difficulty,
		"width": w,
		"height": h,
		"palette": palette,
		"grid": grid,
		"total_stitches": w * h,
		"is_custom": false,
	}

static func _built_in_patterns() -> Array:
	var list: Array = []
	for item in [
		["art_greenhouse_120x160", "Whimsical Greenhouse", "Portrait", "Portrait", "res://assets/patterns/greenhouse.jpg", 120, 160],
		["art_village_120x160", "Folk-Art Village", "Portrait", "Portrait", "res://assets/patterns/village.jpg", 120, 160],
		["art_bookshop_120x160", "Magical Bookshop", "Portrait", "Portrait", "res://assets/patterns/bookshop.jpg", 120, 160],
		["art_butterfly_120x160", "Butterfly Garden", "Portrait", "Portrait", "res://assets/patterns/butterfly_garden.jpg", 120, 160],
		["art_coral_reef_160x120", "Vibrant Coral Reef", "Landscape", "Landscape", "res://assets/patterns/coral_reef.jpg", 160, 120],
		["art_mushroom_160x120", "Mushroom Forest", "Landscape", "Landscape", "res://assets/patterns/mushroom_forest.jpg", 160, 120],
		["art_harbor_160x120", "Mediterranean Harbor", "Landscape", "Landscape", "res://assets/patterns/harbor.jpg", 160, 120],
		["art_koi_160x120", "Japanese Koi Garden", "Landscape", "Landscape", "res://assets/patterns/koi_garden.jpg", 160, 120],
		["art_sky_market_240x135", "Cloud-Island Market", "Panorama", "Panorama", "res://assets/patterns/sky_market.jpg", 240, 135],
		["art_balloons_240x135", "Balloon Festival", "Panorama", "Panorama", "res://assets/patterns/balloon_festival.jpg", 240, 135],
	]:
		var p := _load_image_pattern(item[0], item[1], item[2], item[3], item[4], int(item[5]), int(item[6]), 32)
		if not p.is_empty():
			list.append(p)
	return list
