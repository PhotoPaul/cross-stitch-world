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
			"name": e.get("name", "Color " + str(i + 1)),
			"code": e.get("code", str(100 + i)),
		})
	return pal

static func _rainbow_32() -> Array:
	var out: Array = []
	for i in range(32):
		var h := float(i) / 32.0
		var c := Color.from_hsv(h, 0.95, 0.98)
		out.append({"hex": "#" + c.to_html(false), "name": "Rainbow " + str(i + 1), "code": "RB" + str(i + 1)})
	return out

static func _ramp_32(stops: Array, prefix: String) -> Array:
	var out: Array = []
	var n := stops.size() - 1
	for i in range(32):
		var t := float(i) / 31.0
		var seg := clampf(t * float(n), 0.0, float(n) - 0.0001)
		var idx := int(floor(seg))
		var f := seg - float(idx)
		var c := Color(String(stops[idx])).lerp(Color(String(stops[idx + 1])), f)
		out.append({"hex": "#" + c.to_html(false), "name": prefix + " " + str(i + 1), "code": prefix.substr(0, 2).to_upper() + str(i + 1)})
	return out

static func _build_procedural(id: String, title: String, category: String, difficulty: String, w: int, h: int, entries: Array, fn: Callable) -> Dictionary:
	var pal := _make_palette(entries)
	var grid: Array = []
	grid.resize(w * h)
	for y in range(h):
		var v := float(y) / float(maxi(1, h - 1))
		for x in range(w):
			var u := float(x) / float(maxi(1, w - 1))
			grid[y * w + x] = clampi(int(fn.call(u, v)), 1, pal.size())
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

static func _fn_rainbow_spiral(u: float, v: float) -> int:
	var dx := u - 0.5
	var dy := v - 0.5
	var r := sqrt(dx * dx + dy * dy)
	var a := (atan2(dy, dx) + PI) / TAU
	var t := fmod(a + r * 2.2, 1.0)
	return int(floor(t * 32.0)) + 1

static func _fn_tulip(u: float, v: float) -> int:
	var dx := u - 0.5
	if v < 0.45:
		var dy := (v - 0.27) / 0.20
		var d := sqrt((dx * 2.5) * (dx * 2.5) + dy * dy)
		if d < 0.88:
			return 18 + int(clampf((1.0 - d) * 14.0, 0.0, 14.0))
	if absf(dx) < 0.045 and v >= 0.42 and v < 0.90:
		return 10 + int(clampf((1.0 - absf(dx) / 0.045) * 4.0, 0.0, 4.0))
	if v > 0.56 and v < 0.88:
		if absf(dx - (0.88 - v) * 0.7) < 0.09 or absf(dx + (0.88 - v) * 0.7) < 0.09:
			return 11 + int(clampf((v - 0.56) * 18.0, 0.0, 6.0))
	return 1 + int(clampf(v * 9.0, 0.0, 8.0))

static func _fn_moon(u: float, v: float) -> int:
	var dx := u - 0.5
	var dy := (v - 0.28) * 1.33
	var d := sqrt(dx * dx + dy * dy)
	if v > 0.74 + 0.07 * sin(u * 14.0):
		return 1 + int(clampf((1.0 - v) * 18.0, 0.0, 5.0))
	if d < 0.16:
		return 28 + int(clampf((1.0 - d / 0.16) * 4.0, 0.0, 4.0))
	if d < 0.36:
		return 18 + int(clampf((1.0 - (d - 0.16) / 0.20) * 10.0, 0.0, 9.0))
	return 6 + int(clampf(v * 14.0, 0.0, 11.0))

static func _fn_sunset(u: float, v: float) -> int:
	var ridge1 := 0.58 + 0.10 * sin(u * 7.0 + 0.6)
	var ridge2 := 0.72 + 0.08 * cos(u * 11.0)
	if v > ridge2:
		return 1 + int(clampf((1.0 - v) * 14.0, 0.0, 4.0))
	if v > ridge1:
		return 5 + int(clampf((1.0 - v) * 12.0, 0.0, 5.0))
	var sd := sqrt((u - 0.5) * (u - 0.5) + (v - 0.42) * (v - 0.42))
	if sd < 0.15:
		return 27 + int(clampf((1.0 - sd / 0.15) * 5.0, 0.0, 5.0))
	return 10 + int(clampf(v * 28.0, 0.0, 16.0))

static func _fn_coast(u: float, v: float) -> int:
	if v > 0.80 + 0.04 * sin(u * 14.0):
		return 25 + int(clampf((v - 0.76) * 28.0, 0.0, 7.0))
	if v > 0.55:
		var wave := sin(u * 28.0 + v * 40.0) * 0.5 + 0.5
		return 1 + int(clampf(wave * 11.0, 0.0, 11.0))
	if v < 0.26 and absf(sin(u * 9.0) * cos(v * 18.0)) > 0.52:
		return 22 + int(clampf((0.26 - v) * 12.0, 0.0, 3.0))
	return 13 + int(clampf((1.0 - v) * 16.0, 0.0, 9.0))

static func _fn_rainbow_prism(u: float, v: float) -> int:
	var dx := u - 0.5
	var dy := v - 0.5
	var r := sqrt(dx * dx + dy * dy)
	var a := (atan2(dy, dx) + PI) / TAU
	var wave := sin(u * 10.0) * 0.08 + cos(v * 10.0) * 0.08
	var t := fmod(absf(r * 3.0 + a * 2.0 + wave), 1.0)
	return int(floor(t * 32.0)) + 1

static func _built_in_patterns() -> Array:
	return [
		_build_procedural(
			"mini_rainbow_40",
			"Rainbow Spiral",
			"Mini / Icon",
			"Mini",
			40, 40,
			_rainbow_32(),
			Callable(PatternLibrary, "_fn_rainbow_spiral")
		),
		_build_procedural(
			"mini_tulip_50x65",
			"Emerald Tulip",
			"Mini / Icon",
			"Mini",
			50, 65,
			_ramp_32(["#EAF4F8", "#8AD0E6", "#1C5066", "#2D6326", "#7FB335", "#D9383A", "#FF6FA5", "#FFE5EE"], "Tulip"),
			Callable(PatternLibrary, "_fn_tulip")
		),
		_build_procedural(
			"portrait_moon_120x160",
			"Lantern Moon",
			"Portrait",
			"Portrait",
			120, 160,
			_ramp_32(["#0F172A", "#1E2F5A", "#304C89", "#6B4E9B", "#F78B13", "#FDE74C", "#FFF9C4"], "Moon"),
			Callable(PatternLibrary, "_fn_moon")
		),
		_build_procedural(
			"landscape_sunset_160x120",
			"Alpine Sunset",
			"Landscape",
			"Landscape",
			160, 120,
			_ramp_32(["#12131A", "#2B3A67", "#6B2D5C", "#E24874", "#F78B13", "#FFBC3B", "#FFF49C"], "Sunset"),
			Callable(PatternLibrary, "_fn_sunset")
		),
		_build_procedural(
			"panorama_coast_250x125",
			"Coastal Horizon",
			"Panorama",
			"Panorama",
			250, 125,
			_ramp_32(["#0F3D5E", "#1C6E8C", "#30C2EC", "#8AD0E6", "#FFFFFF", "#FBD5BB", "#E5B278"], "Coast"),
			Callable(PatternLibrary, "_fn_coast")
		),
		_build_procedural(
			"epic_rainbow_prism_250x250",
			"Rainbow Prism",
			"Epic",
			"Epic",
			250, 250,
			_rainbow_32(),
			Callable(PatternLibrary, "_fn_rainbow_prism")
		),
	]
