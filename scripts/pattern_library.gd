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

# 32 deliberately high-contrast colors using golden-angle hue separation
# and alternating bright / vivid / deep / neutral bands so neighbors never blend together.
static func _contrast_32(seed_hue: float = 0.0) -> Array:
	var out: Array = []
	var golden := 0.38196601125
	for i in range(32):
		if i == 0:
			out.append({"hex": "#111318", "name": "Obsidian", "code": "HC1"})
		elif i == 1:
			out.append({"hex": "#FFFFFF", "name": "Pure White", "code": "HC2"})
		else:
			var h := fmod(seed_hue + float(i) * golden, 1.0)
			var mode := i % 3
			var s := 0.96 if mode == 0 else (0.88 if mode == 1 else 0.95)
			var v := 0.98 if mode == 0 else (0.62 if mode == 1 else 0.85)
			var c := Color.from_hsv(h, s, v)
			out.append({"hex": "#" + c.to_html(false), "name": "Tone " + str(i + 1), "code": "HC" + str(i + 1)})
	return out

const BAYER_4X4 := [
	 0,  8,  2, 10,
	12,  4, 14,  6,
	 3, 11,  1,  9,
	15,  7, 13,  5,
]

static func _build_procedural(id: String, title: String, category: String, difficulty: String, w: int, h: int, entries: Array, fn: Callable) -> Dictionary:
	var pal := _make_palette(entries)
	var grid: Array = []
	grid.resize(w * h)
	var psize := pal.size()
	for y in range(h):
		var v := float(y) / float(maxi(1, h - 1))
		var by := (y & 3) * 4
		for x in range(w):
			var u := float(x) / float(maxi(1, w - 1))
			var cid := clampi(int(fn.call(u, v)), 1, psize)
			# Apply 4x4 Bayer ordered dither on non-outline cells to break up flat regions
			if cid > 2:
				var threshold := int(BAYER_4X4[by + (x & 3)])
				if threshold >= 12:
					cid = ((cid - 3 + 7) % (psize - 2)) + 3
				elif threshold >= 9:
					cid = ((cid - 3 + 13) % (psize - 2)) + 3
			grid[y * w + x] = cid
	# Re-assign symbols in reading order (top-left square is always A, then next new color is B, C, ... Z, 0-9)
	var old_to_new: Dictionary = {}
	var new_pal: Array = []
	var next_id := 1
	for i in range(grid.size()):
		var oid := int(grid[i])
		if oid <= 0:
			continue
		if not old_to_new.has(oid):
			old_to_new[oid] = next_id
			var orig: Dictionary = pal[oid - 1]
			new_pal.append({
				"id": next_id,
				"symbol": SYMBOLS.substr((next_id - 1) % SYMBOLS.length(), 1),
				"hex": orig["hex"],
				"name": orig.get("name", "Color " + str(next_id)),
				"code": orig.get("code", str(100 + next_id)),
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
		"palette": new_pal,
		"grid": grid,
		"total_stitches": w * h,
		"is_custom": false,
	}

static func _fn_pop_burst(u: float, v: float) -> int:
	var dx := u - 0.5
	var dy := v - 0.5
	var r := sqrt(dx * dx + dy * dy)
	var a := (atan2(dy, dx) + PI) / TAU
	var ring := int(floor(r * 7.0))
	var wedge := int(floor(a * 12.0))
	if r < 0.08:
		return 2
	return ((ring * 7 + wedge * 5) % 30) + 3

static func _fn_harlequin(u: float, v: float) -> int:
	var d1 := int(floor((u + v) * 8.0))
	var d2 := int(floor((u - v + 1.0) * 8.0))
	var f1 := fmod((u + v) * 8.0, 1.0)
	var f2 := fmod((u - v + 1.0) * 8.0, 1.0)
	if f1 < 0.07 or f2 < 0.07:
		return 1 # crisp dark seam
	return ((d1 * 11 + d2 * 7) % 31) + 2

static func _fn_stained_glass(u: float, v: float) -> int:
	var gx := u * 6.0
	var gy := v * 8.0
	var ix := int(floor(gx))
	var iy := int(floor(gy))
	var fx := gx - float(ix)
	var fy := gy - float(iy)
	if fx < 0.06 or fy < 0.06 or absf(fx - fy) < 0.05:
		return 1 # bold black lead line
	var tri := 1 if fx > fy else 0
	return ((ix * 13 + iy * 7 + tri * 17) % 31) + 2

static func _fn_neon_arcade(u: float, v: float) -> int:
	if v > 0.42:
		var bx := int(floor(u * 10.0))
		var h_cut := 0.42 + fmod(float(bx * 37) * 0.017, 0.28)
		if v > h_cut:
			var wx := fmod(u * 40.0, 1.0)
			var wy := fmod(v * 30.0, 1.0)
			if wx > 0.25 and wx < 0.75 and wy > 0.25 and wy < 0.75:
				return ((bx * 9 + int(floor(v * 15.0)) * 5) % 30) + 3
			return 1 if bx % 2 == 0 else 2
	var band := int(floor(v * 10.0))
	var col := int(floor(u * 16.0))
	return ((band * 11 + col * 3) % 30) + 3

static func _fn_festival(u: float, v: float) -> int:
	var row := int(floor(v * 5.0))
	var fy := fmod(v * 5.0, 1.0)
	var fx := fmod(u * 12.0 + float(row) * 0.5, 1.0)
	var flag_id := int(floor(u * 12.0 + float(row) * 0.5))
	if fy < 0.08:
		return 1
	if absf(fx - 0.5) * 2.0 < (1.0 - fy):
		return ((row * 13 + flag_id * 7) % 30) + 3
	return 2

static func _fn_kaleidoscope(u: float, v: float) -> int:
	var ax := absf(u - 0.5) * 2.0
	var ay := absf(v - 0.5) * 2.0
	var tx := int(floor(ax * 8.0))
	var ty := int(floor(ay * 8.0))
	var fx := fmod(ax * 8.0, 1.0)
	var fy := fmod(ay * 8.0, 1.0)
	if fx < 0.06 or fy < 0.06:
		return 1
	var ring := int(floor(sqrt(ax * ax + ay * ay) * 6.0))
	return ((tx * 9 + ty * 13 + ring * 5) % 31) + 2

static func _built_in_patterns() -> Array:
	return [
		_build_procedural(
			"mini_pop_burst_40",
			"Pop-Art Burst",
			"Mini / Icon",
			"Mini",
			40, 40,
			_contrast_32(0.02),
			Callable(PatternLibrary, "_fn_pop_burst")
		),
		_build_procedural(
			"mini_harlequin_50x65",
			"Harlequin Quilt",
			"Mini / Icon",
			"Mini",
			50, 65,
			_contrast_32(0.18),
			Callable(PatternLibrary, "_fn_harlequin")
		),
		_build_procedural(
			"portrait_stained_120x160",
			"Stained Glass",
			"Portrait",
			"Portrait",
			120, 160,
			_contrast_32(0.35),
			Callable(PatternLibrary, "_fn_stained_glass")
		),
		_build_procedural(
			"landscape_arcade_160x120",
			"Neon Arcade",
			"Landscape",
			"Landscape",
			160, 120,
			_contrast_32(0.54),
			Callable(PatternLibrary, "_fn_neon_arcade")
		),
		_build_procedural(
			"panorama_festival_250x125",
			"Festival Bunting",
			"Panorama",
			"Panorama",
			250, 125,
			_contrast_32(0.71),
			Callable(PatternLibrary, "_fn_festival")
		),
		_build_procedural(
			"epic_kaleidoscope_250x250",
			"Kaleidoscope Tiles",
			"Epic",
			"Epic",
			250, 250,
			_contrast_32(0.86),
			Callable(PatternLibrary, "_fn_kaleidoscope")
		),
	]
