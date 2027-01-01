class_name PatternThumb
extends Control

var pattern: Dictionary = {}
var stitched: Array = []

func setup(p: Dictionary, saved_stitched: Array = []) -> void:
	pattern = p
	stitched = saved_stitched
	custom_minimum_size = Vector2(180, 180)
	queue_redraw()

func _draw() -> void:
	var w := int(pattern.get("width", 16))
	var h := int(pattern.get("height", 16))
	if w <= 0 or h <= 0:
		return
	var fabric := SaveManager.get_fabric_colors()
	draw_rect(Rect2(Vector2.ZERO, size), fabric["bg"])

	var pad := 10.0
	var cs := minf((size.x - pad * 2.0) / float(w), (size.y - pad * 2.0) / float(h))
	var origin := (size - Vector2(w * cs, h * cs)) * 0.5

	var pmap: Dictionary = {}
	for entry in pattern.get("palette", []):
		pmap[int(entry["id"])] = Color(String(entry["hex"]))

	var grid: Array = pattern.get("grid", [])
	var has_save := stitched.size() == w * h
	for y in range(h):
		for x in range(w):
			var idx := y * w + x
			var tid := int(grid[idx])
			if tid == 0 or not pmap.has(tid):
				continue
			var col: Color = pmap[tid]
			var rect := Rect2(origin + Vector2(x * cs, y * cs), Vector2(cs, cs))
			if has_save and int(stitched[idx]) == 0:
				# Faded preview for unstitched cells
				draw_rect(rect.grow(-0.5), Color(col.r, col.g, col.b, 0.25))
			else:
				draw_rect(rect.grow(-0.4), col)
