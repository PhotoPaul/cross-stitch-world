class_name PatternLibrary
extends RefCounted

const SYMBOLS := "123456789ABCDEFGHJKLMNPQRSTUVWXYZ"

const CATEGORIES := [
	"All",
	"In Progress",
	"Animals",
	"Nature",
	"Food",
	"Mandalas",
	"Cozy",
	"Custom",
]

# DMC-inspired color palette for the custom pattern creator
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

static func _make_pattern(id: String, title: String, category: String, difficulty: String, color_map: Dictionary, rows: Array) -> Dictionary:
	var height := rows.size()
	var width := 0
	if height > 0:
		width = String(rows[0]).length()

	var palette: Array = []
	var char_to_id: Dictionary = {}
	var idx := 1
	for ch in color_map.keys():
		var info: Dictionary = color_map[ch]
		var sym := SYMBOLS.substr((idx - 1) % SYMBOLS.length(), 1)
		palette.append({
			"id": idx,
			"symbol": sym,
			"hex": info["hex"],
			"name": info.get("name", "Color " + str(idx)),
			"code": info.get("code", str(100 + idx)),
		})
		char_to_id[ch] = idx
		idx += 1

	var grid: Array = []
	var total_stitches := 0
	for y in range(height):
		var row_str := String(rows[y])
		for x in range(width):
			var ch := "."
			if x < row_str.length():
				ch = row_str.substr(x, 1)
			var cid := int(char_to_id.get(ch, 0))
			grid.append(cid)
			if cid > 0:
				total_stitches += 1

	return {
		"id": id,
		"title": title,
		"category": category,
		"difficulty": difficulty,
		"width": width,
		"height": height,
		"palette": palette,
		"grid": grid,
		"total_stitches": total_stitches,
		"is_custom": false,
	}

static func _built_in_patterns() -> Array:
	return [
		_make_pattern(
			"heart_blossom",
			"Crimson Heart",
			"Cozy",
			"Easy",
			{
				"R": {"hex": "#E03A52", "name": "Bright Red", "code": "666"},
				"D": {"hex": "#A81C32", "name": "Garnet", "code": "815"},
				"P": {"hex": "#FF8FA3", "name": "Rose Pink", "code": "604"},
				"W": {"hex": "#FFF5F7", "name": "Highlight", "code": "B5200"},
			},
			[
				"................",
				"................",
				"...RRRR..RRRR...",
				"..RWWPRRRRPPRR..",
				".RWPRRRRRRRRRDR.",
				".RPRRRRRRRRRRDR.",
				".RRRRRRRRRRRRDR.",
				".RRRRRRRRRRRDR..",
				"..RRRRRRRRRRDR..",
				"...RRRRRRRRDR...",
				"....RRRRRRDR....",
				".....RRRRDR.....",
				"......RRDR......",
				".......DD.......",
				"................",
				"................",
			]
		),
		_make_pattern(
			"fox_face",
			"Woodland Fox",
			"Animals",
			"Medium",
			{
				"O": {"hex": "#E67028", "name": "Pumpkin", "code": "970"},
				"D": {"hex": "#B54814", "name": "Rust", "code": "920"},
				"W": {"hex": "#FAF6F0", "name": "Cream", "code": "712"},
				"B": {"hex": "#231F20", "name": "Black", "code": "310"},
				"P": {"hex": "#F29CA3", "name": "Inner Ear", "code": "604"},
			},
			[
				"..DD........DD..",
				"..DOD......DOD..",
				"..DPOD....DOPD..",
				"..DOOODDDDOOOD..",
				"..DOOOOOOOOOOD..",
				".DOOOOOOOOOOOOD.",
				".DOOOOBOOBOOOOD.",
				".DOWOOOOOOOOOWD.",
				".DWWWOObbOOWWWD.",
				"..WWWWOBBWWWW...",
				"...WWWWBBWWWW...",
				"....WWWWWWWW....",
				".....WWWWWW.....",
				"......WWWW......",
				"................",
				"................",
			].map(func(s): return s.replace("b", "O"))
		),
		_make_pattern(
			"mushroom_cottage",
			"Toadstool",
			"Nature",
			"Easy",
			{
				"R": {"hex": "#D9383A", "name": "Poppy Red", "code": "666"},
				"D": {"hex": "#9C1E26", "name": "Deep Red", "code": "817"},
				"W": {"hex": "#FFF9F0", "name": "Ivory", "code": "712"},
				"C": {"hex": "#E8D5B7", "name": "Stem Tan", "code": "738"},
				"G": {"hex": "#5DA048", "name": "Moss Green", "code": "702"},
				"E": {"hex": "#3B7030", "name": "Forest", "code": "700"},
			},
			[
				"......RRRR......",
				"....RRRWRRRR....",
				"...RWWWRRRRRR...",
				"..RRRRRRRRWWRR..",
				".RRRRWWRRRRWWRR.",
				".RRRRRRRRRRRRRR.",
				"DRRRWWRRRRRRWRRD",
				"DRRRRRRRRRRRRRRD",
				".DDDDDDDDDDDDDD.",
				".....CCCCCC.....",
				".....CWCCCC.....",
				".....CCCCCC.....",
				"....CCCCCCCC....",
				"..GGGCCCCCCGGG..",
				".EEGGGGGGGGGGEE.",
				".EEEEEEEEEEEEEE.",
			]
		),
		_make_pattern(
			"cozy_coffee",
			"Morning Brew",
			"Food",
			"Easy",
			{
				"S": {"hex": "#C8D3DC", "name": "Steam", "code": "318"},
				"T": {"hex": "#3E9CA8", "name": "Teal Cup", "code": "3809"},
				"D": {"hex": "#256770", "name": "Dark Teal", "code": "3808"},
				"W": {"hex": "#FFFFFF", "name": "Cup Shine", "code": "B5200"},
				"B": {"hex": "#5E3A24", "name": "Espresso", "code": "898"},
				"C": {"hex": "#D99A5B", "name": "Crema", "code": "434"},
			},
			[
				".....S...S......",
				"......S...S.....",
				".....S...S......",
				"................",
				"..DDDDDDDDDD....",
				"..DTTBCCCBTDD...",
				"..DTWTTTTTTTD...",
				"..DTWTTTTTTTDTT.",
				"..DTWTTTTTTTD.DT",
				"..DTWTTTTTTTD.DT",
				"..DTTTTTTTTTDTT.",
				"...DTTTTTTTDD...",
				"....DDDDDDDD....",
				"..TTTTTTTTTTTT..",
				".DDDDDDDDDDDDDD.",
				"................",
			]
		),
		_make_pattern(
			"sunflower",
			"Golden Sunflower",
			"Nature",
			"Medium",
			{
				"Y": {"hex": "#F7D138", "name": "Sunflower", "code": "743"},
				"O": {"hex": "#E89B1C", "name": "Marigold", "code": "741"},
				"B": {"hex": "#5A3317", "name": "Seed Brown", "code": "898"},
				"L": {"hex": "#8B5A2B", "name": "Tan Seed", "code": "434"},
				"G": {"hex": "#569A44", "name": "Leaf Green", "code": "702"},
				"D": {"hex": "#2D6326", "name": "Stem Green", "code": "700"},
			},
			[
				"......YYYY......",
				"....YYOYYOYY....",
				"..YYOYYYYYYOYY..",
				".YYOYYBBBBYYOYY.",
				".YOYYBLBLBLYYOY.",
				"YYOYBBLBLBLBYOYY",
				"YYOYBLBBBBBLYOYY",
				".YOYYBLBLBLYYOY.",
				".YYOYYBBBBYYOYY.",
				"..YYOYYYYYYOYY..",
				"....YYOYYOYY....",
				"......YGGY......",
				"..GGGG.GD.GGGG..",
				"...GGG.GD.GGG...",
				".......GD.......",
				".......DD.......",
			]
		),
		_make_pattern(
			"lucky_cat",
			"Kitten",
			"Animals",
			"Easy",
			{
				"G": {"hex": "#8C96A4", "name": "Gray Fur", "code": "414"},
				"D": {"hex": "#545C68", "name": "Charcoal", "code": "317"},
				"W": {"hex": "#F7F8FA", "name": "White", "code": "B5200"},
				"P": {"hex": "#F298A8", "name": "Blush Pink", "code": "604"},
				"B": {"hex": "#1B1B1E", "name": "Eyes", "code": "310"},
				"R": {"hex": "#E04054", "name": "Collar", "code": "666"},
			},
			[
				"..DD........DD..",
				"..DGD......DGD..",
				"..DPGD....DGPD..",
				"..DGGGGGGGGGGD..",
				"..DGDDGGGGDDGD..",
				".DGGGGGGGGGGGGD.",
				".DGGWBGGGGGWGGD.",
				".DGWWGGGGGGWWGD.",
				".DGGGGPPPPGGGGD.",
				"..DGGGGWWGGGGD..",
				"...DRRRRRRRRD...",
				"...DGGWWWWGGD...",
				"...DGWWWWWWGD...",
				"...DGGWWWWGGD...",
				"...DDGGGGGGDD...",
				"....DDDDDDDD....",
			]
		),
		_make_pattern(
			"pixel_strawberry",
			"Sweet Berry",
			"Food",
			"Easy",
			{
				"G": {"hex": "#4E9A3E", "name": "Leaf", "code": "702"},
				"D": {"hex": "#2A6620", "name": "Dark Leaf", "code": "700"},
				"R": {"hex": "#E32944", "name": "Berry Red", "code": "666"},
				"C": {"hex": "#B5152F", "name": "Deep Red", "code": "817"},
				"Y": {"hex": "#FCE068", "name": "Seeds", "code": "307"},
				"W": {"hex": "#FF9EB0", "name": "Shine", "code": "604"},
			},
			[
				"......DD........",
				".....DGGD.......",
				"...GGGGGGGGGG...",
				"..DGGDGGGGDGGD..",
				"..CCRRRRRRRRCC..",
				".CRWRRRYRRRRRRC.",
				".CRWRRRRRRYRRRC.",
				".CRRYRRRRRRRRRC.",
				".CRRRRRRYRRRYRC.",
				"..CRRRRYRRRRRC..",
				"..CRRRYRRRRYRC..",
				"...CRRRRRRRRC...",
				"....CRRYRRRC....",
				".....CRRRRC.....",
				"......CCCC......",
				"................",
			]
		),
		_make_pattern(
			"mini_mandala",
			"Lotus Mandala",
			"Mandalas",
			"Medium",
			{
				"P": {"hex": "#7D3C98", "name": "Royal Purple", "code": "552"},
				"L": {"hex": "#BB8FCE", "name": "Lavender", "code": "210"},
				"T": {"hex": "#2E9BA8", "name": "Teal", "code": "3809"},
				"G": {"hex": "#F4C542", "name": "Gold", "code": "742"},
				"C": {"hex": "#E94E77", "name": "Rose", "code": "602"},
			},
			[
				".......TT.......",
				"......TGGT......",
				".....TPPPPT.....",
				"....TPLCCPLT....",
				"...TPLCGGLPLT...",
				"..TPLCGGGGCLPT..",
				".TPLCGPGGPGCLPT.",
				"TGPCGGPGGPGGCPGT",
				"TGPCGGPGGPGGCPGT",
				".TPLCGPGGPGCLPT.",
				"..TPLCGGGGCLPT..",
				"...TPLCGGLPLT...",
				"....TPLCCPLT....",
				".....TPPPPT.....",
				"......TGGT......",
				".......TT.......",
			]
		),
		_make_pattern(
			"cobalt_mandala",
			"Nordic Star",
			"Mandalas",
			"Medium",
			{
				"N": {"hex": "#1B4965", "name": "Navy", "code": "311"},
				"B": {"hex": "#4582B5", "name": "Delft Blue", "code": "798"},
				"S": {"hex": "#8AD0E6", "name": "Sky Blue", "code": "996"},
				"W": {"hex": "#FFFFFF", "name": "Snow", "code": "B5200"},
				"G": {"hex": "#E8B931", "name": "Amber", "code": "742"},
			},
			[
				".......NN.......",
				"......NSSN......",
				"..NN..NBBN..NN..",
				"..NSNNBWWBNNSM..".replace("M", "S"),
				"...NBBWWWWBBN...",
				"...NBWGGGGWBN...",
				".NNBWGNNNNNGWNN.",
				"NSBWGNNWWWNNGWBS",
				"NSBWGNNWWWNNGWBS",
				".NNBWGNNNNNGWNN.",
				"...NBWGGGGWBN...",
				"...NBBWWWWBBN...",
				"..NSNNBWWBNNSM..".replace("M", "S"),
				"..NN..NBBN..NN..",
				"......NSSN......",
				".......NN.......",
			]
		),
		_make_pattern(
			"cozy_house",
			"Cottage",
			"Cozy",
			"Medium",
			{
				"R": {"hex": "#C84B31", "name": "Roof Tile", "code": "920"},
				"D": {"hex": "#8F2D1D", "name": "Dark Roof", "code": "817"},
				"W": {"hex": "#F5ECD7", "name": "Stucco", "code": "712"},
				"B": {"hex": "#6E473B", "name": "Timber", "code": "898"},
				"Y": {"hex": "#FFD66B", "name": "Window", "code": "742"},
				"G": {"hex": "#5DA048", "name": "Garden", "code": "702"},
			},
			[
				"..........BB....",
				".......RR.BB....",
				"......RRRRBB....",
				".....RRRRRRD....",
				"....RRRRRRRRD...",
				"...RRRRRRRRRRD..",
				"..RRRRRRRRRRRRD.",
				".DDDDDDDDDDDDDD.",
				"..WWBWWWWWWBWW..",
				"..WWBYYWWYYBWW..",
				"..WWBYYWWYYBWW..",
				"..WWWWBBBBWWWW..",
				"..WWWWBYYBWWWW..",
				"..WWWWBYYBWWWW..",
				".GGGGGBBBBGGGGG.",
				".GGGGGGGGGGGGGG.",
			]
		),
		_make_pattern(
			"blue_whale",
			"Ocean Whale",
			"Animals",
			"Easy",
			{
				"B": {"hex": "#2B6CB0", "name": "Ocean Blue", "code": "798"},
				"D": {"hex": "#1A4373", "name": "Deep Sea", "code": "311"},
				"S": {"hex": "#84C5E8", "name": "Spray", "code": "996"},
				"W": {"hex": "#F2F7FA", "name": "Belly", "code": "B5200"},
				"K": {"hex": "#1B1B1E", "name": "Eye", "code": "310"},
			},
			[
				".....S...S......",
				"....S.S.S.S.....",
				"......S.S.......",
				".......S........",
				"....BBBBBBBB....",
				"..BBDDDBBBBBB...",
				".BDDDDDBBBBBBB..",
				".BDKBBBBBWWWWB.D",
				".BWWWWWWWWWWWBDD",
				"..WWWWWWWWWWWDD.",
				"...BBBBBBBBBBB..",
				"....DDDDDDDDD...",
				"SS.SS.SS.SS.SS.S",
				".SS.SS.SS.SS.SS.",
				"................",
				"................",
			]
		),
		_make_pattern(
			"cupcake",
			"Cherry Cupcake",
			"Food",
			"Easy",
			{
				"R": {"hex": "#E32944", "name": "Cherry", "code": "666"},
				"P": {"hex": "#FF8FB1", "name": "Frosting", "code": "604"},
				"W": {"hex": "#FFF0F5", "name": "Swirl", "code": "B5200"},
				"S": {"hex": "#5BC0EB", "name": "Sprinkle", "code": "996"},
				"Y": {"hex": "#FDE74C", "name": "Sprinkle Y", "code": "307"},
				"T": {"hex": "#C68B59", "name": "Wrapper", "code": "434"},
				"D": {"hex": "#8C5A32", "name": "Shade", "code": "898"},
			},
			[
				".......RR.......",
				"......RRRR......",
				"......WWWW......",
				"....WWPPPPWW....",
				"...PPPSPPYPPP...",
				"..PPWPPPPPWPWP..",
				"..PYPPPPPSPPPP..",
				".PPPPPPPPPPPPPP.",
				".DTWDTWDTWDTWDT.",
				"..TDTWDTWDTWDT..",
				"..TDTWDTWDTWDT..",
				"...TDTWDTWDTD...",
				"...TDTWDTWDTD...",
				"....DDDDDDDD....",
				"................",
				"................",
			]
		),
	]
