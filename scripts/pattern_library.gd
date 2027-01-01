class_name PatternLibrary
extends RefCounted

const SYMBOLS := "123456789ABCDEFGHJKLMNPQRSTUVWXYZ"

const CATEGORIES := [
	"All",
	"In Progress",
	"Mini / Icon",
	"Portrait",
	"Landscape",
	"Panorama",
	"Epic",
	"Custom",
]

# Size presets from the design table (label, width, height)
const SIZE_PRESETS := [
	{"label": "Mini 1:1\n40×40", "w": 40, "h": 40},
	{"label": "Mini 3:4\n50×65", "w": 50, "h": 65},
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

static func get_all_patterns() -> Array:
	var list: Array = _built_in_patterns()
	var custom := SaveManager.load_custom_patterns()
	for p in custom:
		list.append(p)
	return list

static func _make_palette(entries: Array) -> Array:
	var pal: Array = []
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		pal.append({
			"id": i + 1,
			"symbol": SYMBOLS.substr(i % SYMBOLS.length(), 1),
			"hex": e["hex"],
			"name": e["name"],
			"code": e.get("code", str(100 + i)),
		})
	return pal

static func _build_procedural(id: String, title: String, category: String, difficulty: String, w: int, h: int, entries: Array, fn: Callable) -> Dictionary:
	var pal := _make_palette(entries)
	var grid: Array = []
	grid.resize(w * h)
	for y in range(h):
		var v := float(y) / float(maxi(1, h - 1))
		for x in range(w):
			var u := float(x) / float(maxi(1, w - 1))
			grid[y * w + x] = int(fn.call(u, v))
	return {
		"id": id,
		"title": title,
		"category": category,
		"difficulty": difficulty,
		"width": w,
		"height": h,
		"palette": pal,
		"grid": grid,
		"total_stitches": w * h,
		"is_custom": false,
	}

static func _fn_mandala(u: float, v: float) -> int:
	var dx := u - 0.5
	var dy := v - 0.5
	var r := sqrt(dx * dx + dy * dy)
	var a := atan2(dy, dx)
	var petals := absf(cos(a * 4.0))
	if r < 0.08:
		return 3
	if r < 0.16 + petals * 0.10:
		return 4
	if r < 0.28 + petals * 0.12:
		return 5
	if r < 0.42:
		return 2
	return 1

static func _fn_tulip(u: float, v: float) -> int:
	var dx := u - 0.5
	if v < 0.45:
		var dy := (v - 0.28) / 0.20
		var d := sqrt((dx * 2.6) * (dx * 2.6) + dy * dy)
		if d < 0.55:
			return 5
		if d < 0.85:
			return 4
	if absf(dx) < 0.04 and v >= 0.42 and v < 0.90:
		return 2
	if v > 0.58 and v < 0.88:
		if absf(dx - (0.88 - v) * 0.7) < 0.08:
			return 3
		if absf(dx + (0.88 - v) * 0.7) < 0.08:
			return 3
	return 1

static func _fn_moon(u: float, v: float) -> int:
	var dx := u - 0.5
	var dy := (v - 0.30) * 1.33
	var d := sqrt(dx * dx + dy * dy)
	if d < 0.16:
		return 3
	if d < 0.25:
		return 4
	if v > 0.72 + 0.08 * sin(u * 12.0):
		return 5
	if v > 0.45:
		return 2
	return 1

static func _fn_sunset(u: float, v: float) -> int:
	var ridge1 := 0.58 + 0.10 * sin(u * 7.0 + 0.6)
	var ridge2 := 0.72 + 0.08 * cos(u * 11.0)
	if v > ridge2:
		return 6
	if v > ridge1:
		return 5
	var sd := sqrt((u - 0.5) * (u - 0.5) + (v - 0.42) * (v - 0.42))
	if sd < 0.14:
		return 4
	if v > 0.36:
		return 3
	if v > 0.18:
		return 2
	return 1

static func _fn_coast(u: float, v: float) -> int:
	if v > 0.80 + 0.04 * sin(u * 14.0):
		return 6
	if v > 0.56:
		return 5 if (int(floor(v * 35.0 + sin(u * 28.0))) % 2 == 0) else 4
	if v < 0.25 and absf(sin(u * 9.0) * cos(v * 18.0)) > 0.55:
		return 3
	if v > 0.38:
		return 2
	return 1

static func _fn_mosaic(u: float, v: float) -> int:
	var dx := u - 0.5
	var dy := v - 0.5
	var r := sqrt(dx * dx + dy * dy)
	var a := atan2(dy, dx) + PI
	return (int(floor(r * 10.0 + a * 0.955)) % 6) + 1

static func _built_in_patterns() -> Array:
	return [
		_build_procedural(
			"mini_mandala_40",
			"Compass Mandala",
			"Mini / Icon",
			"Mini",
			40, 40,
			[
				{"hex": "#1B4965", "name": "Navy", "code": "311"},
				{"hex": "#30C2EC", "name": "Sky", "code": "996"},
				{"hex": "#F7D138", "name": "Gold", "code": "742"},
				{"hex": "#E31D42", "name": "Ruby", "code": "666"},
				{"hex": "#FFFFFF", "name": "Snow", "code": "B5200"},
			],
			Callable(PatternLibrary, "_fn_mandala")
		),
		_build_procedural(
			"mini_tulip_50x65",
			"Emerald Tulip",
			"Mini / Icon",
			"Mini",
			50, 65,
			[
				{"hex": "#F5ECD7", "name": "Cream", "code": "712"},
				{"hex": "#2D6326", "name": "Stem", "code": "700"},
				{"hex": "#7FB335", "name": "Leaf", "code": "906"},
				{"hex": "#E24874", "name": "Rose", "code": "602"},
				{"hex": "#FF9EB0", "name": "Blush", "code": "604"},
			],
			Callable(PatternLibrary, "_fn_tulip")
		),
		_build_procedural(
			"portrait_moon_120x160",
			"Lantern Moon",
			"Portrait",
			"Portrait",
			120, 160,
			[
				{"hex": "#1B2A49", "name": "Midnight", "code": "311"},
				{"hex": "#304C89", "name": "Indigo", "code": "798"},
				{"hex": "#FDE74C", "name": "Moon", "code": "307"},
				{"hex": "#F78B13", "name": "Glow", "code": "970"},
				{"hex": "#2D4F2B", "name": "Pine", "code": "700"},
			],
			Callable(PatternLibrary, "_fn_moon")
		),
		_build_procedural(
			"landscape_sunset_160x120",
			"Alpine Sunset",
			"Landscape",
			"Landscape",
			160, 120,
			[
				{"hex": "#803A6B", "name": "Dusk", "code": "552"},
				{"hex": "#E24874", "name": "Coral", "code": "602"},
				{"hex": "#F78B13", "name": "Amber", "code": "970"},
				{"hex": "#FFBC3B", "name": "Sun", "code": "742"},
				{"hex": "#2B3A67", "name": "Ridge", "code": "311"},
				{"hex": "#1B1B1E", "name": "Peak", "code": "310"},
			],
			Callable(PatternLibrary, "_fn_sunset")
		),
		_build_procedural(
			"panorama_coast_250x125",
			"Coastal Horizon",
			"Panorama",
			"Panorama",
			250, 125,
			[
				{"hex": "#30C2EC", "name": "Sky", "code": "996"},
				{"hex": "#8AD0E6", "name": "Mist", "code": "995"},
				{"hex": "#FFFFFF", "name": "Cloud", "code": "B5200"},
				{"hex": "#1C5066", "name": "Ocean", "code": "311"},
				{"hex": "#466A8E", "name": "Wave", "code": "798"},
				{"hex": "#FBD5BB", "name": "Sand", "code": "945"},
			],
			Callable(PatternLibrary, "_fn_coast")
		),
		_build_procedural(
			"epic_mosaic_250x250",
			"Prism Mosaic",
			"Epic",
			"Epic",
			250, 250,
			[
				{"hex": "#1B4965", "name": "Navy", "code": "311"},
				{"hex": "#30C2EC", "name": "Cyan", "code": "996"},
				{"hex": "#7FB335", "name": "Lime", "code": "906"},
				{"hex": "#FFBC3B", "name": "Gold", "code": "742"},
				{"hex": "#E31D42", "name": "Ruby", "code": "666"},
				{"hex": "#803A6B", "name": "Plum", "code": "552"},
			],
			Callable(PatternLibrary, "_fn_mosaic")
		),
	]
