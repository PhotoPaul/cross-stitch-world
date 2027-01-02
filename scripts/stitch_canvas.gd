class_name StitchCanvas
extends Control

signal stitch_changed(stitched_count: int, total_stitches: int, color_counts: Dictionary)
signal pattern_completed()
signal replay_finished()
signal finished_art_tapped()
signal color_auto_picked(color_id: int)
signal wrong_stitch_attempted()

var pattern: Dictionary = {}
var grid_w: int = 0
var grid_h: int = 0
var target_grid: Array = []
var stitched_grid: Array = []
var stitch_order: Array = []
var palette_map: Dictionary = {} # color_id -> Dictionary

# O(1) cached stitch counters so dragging never scans 30k+ cells
var cached_total: int = 0
var cached_done: int = 0
var cached_counts: Dictionary = {} # color_id -> {"done": int, "total": int}

# Completion timelapse replay state
var is_replaying: bool = false
var awaiting_complete_tap: bool = false
var tap_down_pos: Vector2 = Vector2.ZERO
var tap_moved: bool = false
var replay_queue: Array = []
var replay_cursor: float = 0.0
var replay_rate: float = 60.0 # stitches per second
var replay_pause_timer: float = 0.0

var selected_color_id: int = 1
var tool_mode: String = "stitch" # stitch, pan, erase
var preview_mode: bool = false

# Camera transform in canvas local coordinates
var zoom: float = 1.0
var min_zoom: float = 0.5
var max_zoom: float = 4.5
var pan_offset: Vector2 = Vector2.ZERO
var base_cell_size: float = 48.0

# Undo / Redo stacks of Arrays of [idx, old_val, new_val]
var undo_stack: Array = []
var redo_stack: Array = []
var current_stroke: Array = []

# Pointer / multi-touch state
var touches: Dictionary = {}
var is_dragging_stitch: bool = false
var has_last_stitch_pos: bool = false
var last_stitch_pos: Vector2 = Vector2.ZERO
var pending_stitch: bool = false
var pending_stitch_pos: Vector2 = Vector2.ZERO
var pending_stitch_timer: float = 0.0
var is_two_finger_pan: bool = false
var is_panning: bool = false
var last_pan_pos: Vector2 = Vector2.ZERO
var last_pinch_dist: float = 0.0
var hint_cell: Vector2i = Vector2i(-1, -1)
var hint_timer: float = 0.0
var is_smooth_panning: bool = false
var pan_target_offset: Vector2 = Vector2.ZERO
var error_cell: Vector2i = Vector2i(-1, -1)
var error_timer: float = 0.0

var font: Font
var stitch_texture: Texture2D
var fabric_texture: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	font = ThemeDB.fallback_font
	if ResourceLoader.exists("res://assets/stitch_thread.jpg"):
		stitch_texture = load("res://assets/stitch_thread.jpg")
	else:
		stitch_texture = _generate_thread_texture(128)
	fabric_texture = _generate_fabric_texture(128)
	resized.connect(_on_resized)

func _generate_fabric_texture(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var inv := 1.0 / float(sz)
	for y in range(sz):
		var v := float(y) * inv
		for x in range(sz):
			var u := float(x) * inv
			# Woven Aida basket-weave warp & weft threads (4x4 per cell)
			var wx := sin(u * TAU * 8.0) * 0.5 + 0.5
			var wy := sin(v * TAU * 8.0) * 0.5 + 0.5
			var checker := 1.0 if ((int(floor(u * 4.0)) + int(floor(v * 4.0))) % 2 == 0) else 0.0
			var weave := lerpf(wx, wy, checker)
			# Subtle fiber noise
			var grain := 0.96 + 0.04 * sin(u * 173.0 + v * 91.0) * cos(v * 149.0 - u * 67.0)
			# Corner Aida pinhole recess
			var du := minf(u, 1.0 - u)
			var dv := minf(v, 1.0 - v)
			var hole := smoothstep(0.03, 0.11, sqrt(du * du + dv * dv))
			var lum := (0.86 + weave * 0.12) * grain * lerpf(0.76, 1.0, hole)
			lum = clampf(lum, 0.65, 1.0)
			img.set_pixel(x, y, Color(lum, lum, lum, 1.0))
	return ImageTexture.create_from_image(img)

func _generate_thread_texture(sz: int) -> ImageTexture:
	# 1) Build a heightfield representing a plump, overlapping cross-stitch
	var heights := PackedFloat32Array()
	heights.resize(sz * sz)
	var ao_map := PackedFloat32Array()
	ao_map.resize(sz * sz)
	var inv := 1.0 / float(sz - 1)

	for y in range(sz):
		var v := float(y) * inv - 0.5
		for x in range(sz):
			var u := float(x) * inv - 0.5
			var idx := y * sz + x

			# Distances to the two stitch diagonals
			var d_slash := absf(u + v) * 0.70710678 # top thread (/)
			var d_back := absf(u - v) * 0.70710678  # bottom thread (\)
			var p_slash := (u - v) * 0.70710678
			var p_back := (u + v) * 0.70710678

			# Rounded square tuck along edges so each stitch pops upward like a plump cushion
			var edge_d := maxf(absf(u), absf(v))
			var corner_r := Vector2(maxf(0.0, absf(u) - 0.34), maxf(0.0, absf(v) - 0.34)).length()
			var seam_ao := 1.0 - smoothstep(0.39, 0.50, edge_d) * 0.52
			seam_ao *= (1.0 - smoothstep(0.04, 0.16, corner_r) * 0.38)
			var h := 0.16 * (1.0 - smoothstep(0.38, 0.50, edge_d))

			# Bottom diagonal thread (\) — chunky rounded bundle with 5 visible strand ridges
			var r_back := 0.37
			if d_back < r_back:
				var nb := d_back / r_back
				var cyl_b := sqrt(maxf(0.0, 1.0 - nb * nb))
				var groove_b := 0.085 * sin(d_back * 76.0 + p_back * 5.0)
				var hb := (0.50 + 0.14 * (1.0 - absf(p_back) * 0.9)) * cyl_b + groove_b * cyl_b
				h = maxf(h, hb)

			# Crisp dark shadow cast by top thread (/) over bottom thread (\)
			var cross_shadow := 1.0
			var r_slash := 0.35
			if d_slash >= r_slash and d_slash < r_slash + 0.14:
				cross_shadow = lerpf(0.56, 1.0, (d_slash - r_slash) / 0.14)

			# Top diagonal thread (/) — plump glossy bundle crossing over
			if d_slash < r_slash:
				var ns := d_slash / r_slash
				var cyl_s := sqrt(maxf(0.0, 1.0 - ns * ns))
				var groove_s := 0.095 * sin(d_slash * 80.0 + p_slash * 6.0)
				var hs := (0.94 + 0.18 * (1.0 - absf(p_slash) * 0.85)) * cyl_s + groove_s * cyl_s
				h = maxf(h, hs + 0.10 * cyl_s)
				cross_shadow = 1.0

			heights[idx] = h
			ao_map[idx] = seam_ao * cross_shadow

	# 2) Shade heightfield with strong directional light + glossy silky sheen
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var light_dir := Vector3(-0.48, -0.58, 0.80).normalized()
	var view_dir := Vector3(0.0, 0.0, 1.0)
	var half_vec := (light_dir + view_dir).normalized()
	var bump_strength := 6.4

	for y in range(sz):
		var ym := maxi(0, y - 1)
		var yp := mini(sz - 1, y + 1)
		for x in range(sz):
			var xm := maxi(0, x - 1)
			var xp := mini(sz - 1, x + 1)
			var idx := y * sz + x

			var hx := (heights[y * sz + xp] - heights[y * sz + xm]) * bump_strength
			var hy := (heights[yp * sz + x] - heights[ym * sz + x]) * bump_strength
			var n := Vector3(-hx, -hy, 1.0).normalized()

			var diff := maxf(0.0, n.dot(light_dir))
			var spec := pow(maxf(0.0, n.dot(half_vec)), 14.0) * 0.36
			var ambient := 0.40

			var lum := (ambient + diff * 0.64 + spec) * ao_map[idx]
			lum = clampf(lum, 0.22, 1.0)
			img.set_pixel(x, y, Color(lum, lum, lum, 1.0))

	return ImageTexture.create_from_image(img)

func load_pattern(p: Dictionary, saved_stitched: Array = [], saved_order: Array = []) -> void:
	pattern = p
	grid_w = int(p.get("width", 16))
	grid_h = int(p.get("height", 16))
	target_grid = p.get("grid", []).duplicate()
	palette_map.clear()
	for entry in p.get("palette", []):
		palette_map[int(entry["id"])] = entry

	if saved_stitched.size() == grid_w * grid_h:
		stitched_grid = saved_stitched.duplicate()
		# Auto-repair any legacy wrong-color mistake stitches from older versions
		var repaired := false
		for i in range(stitched_grid.size()):
			var sid := int(stitched_grid[i])
			var tid := int(target_grid[i])
			if sid > 0 and tid > 0 and sid != tid:
				stitched_grid[i] = tid
				repaired = true
		stitch_order = saved_order.duplicate()
		if repaired:
			SaveManager.save_progress(String(p.get("id", "")), stitched_grid, grid_w, grid_h, stitch_order)
	else:
		stitched_grid = []
		stitched_grid.resize(grid_w * grid_h)
		stitched_grid.fill(0)
		stitch_order.clear()

	is_replaying = false
	awaiting_complete_tap = false
	replay_queue.clear()
	replay_pause_timer = 0.0

	undo_stack.clear()
	redo_stack.clear()
	current_stroke.clear()
	hint_cell = Vector2i(-1, -1)
	hint_timer = 0.0
	preview_mode = false

	if p.get("palette", []).size() > 0:
		selected_color_id = int(p["palette"][0]["id"])

	fit_to_view()
	_recompute_stats()
	_emit_stats()
	queue_redraw()

func _on_resized() -> void:
	if grid_w > 0 and grid_h > 0:
		fit_to_view()

func fit_to_view(ignore_min_zoom_limit: bool = false) -> void:
	if size.x <= 10 or size.y <= 10 or grid_w <= 0 or grid_h <= 0:
		return
	var margin := 48.0
	var avail_w := maxf(100.0, size.x - margin * 2.0)
	var avail_h := maxf(100.0, size.y - margin * 2.0)
	var cw := avail_w / float(grid_w)
	var ch := avail_h / float(grid_h)
	if ignore_min_zoom_limit:
		base_cell_size = maxf(1.0, minf(cw, ch))
		min_zoom = 1.0
		max_zoom = maxf(4.0, 48.0 / base_cell_size)
		zoom = 1.0
	else:
		base_cell_size = clampf(minf(cw, ch), 1.0, 96.0)
		# Lock zoom to show 25x15 squares (no zooming in or out during stitching)
		var locked_cs := maxf(size.x / 25.0, size.y / 15.0)
		var locked_z := locked_cs / base_cell_size
		min_zoom = locked_z
		max_zoom = locked_z
		zoom = locked_z
	pan_offset = Vector2.ZERO
	queue_redraw()

func set_zoom_delta(factor: float) -> void:
	var new_zoom := clampf(zoom * factor, min_zoom, max_zoom)
	pan_offset *= (new_zoom / zoom)
	zoom = new_zoom
	queue_redraw()

func set_zoom_preset(preset: String) -> void:
	match preset:
		"0x":
			fit_to_view()
		"2x":
			zoom = 2.0
			queue_redraw()
		"3x":
			zoom = 3.0
			queue_redraw()

func get_cell_size() -> float:
	return base_cell_size * zoom

func get_grid_origin() -> Vector2:
	var cs := get_cell_size()
	var total := Vector2(grid_w * cs, grid_h * cs)
	return (size - total) * 0.5 + pan_offset

func screen_to_cell(pos: Vector2) -> Vector2i:
	var origin := get_grid_origin()
	var cs := get_cell_size()
	var rel := pos - origin
	var cx := int(floor(rel.x / cs))
	var cy := int(floor(rel.y / cs))
	return Vector2i(cx, cy)

func _process(delta: float) -> void:
	var dirty := false
	if hint_timer > 0.0:
		hint_timer = maxf(0.0, hint_timer - delta)
		dirty = true
	if error_timer > 0.0:
		error_timer = maxf(0.0, error_timer - delta)
		dirty = true
	if is_replaying:
		if replay_pause_timer > 0.0:
			replay_pause_timer = maxf(0.0, replay_pause_timer - delta)
		else:
			var prev_idx := int(floor(replay_cursor))
			replay_cursor += replay_rate * delta
			var new_idx := mini(int(floor(replay_cursor)), replay_queue.size())
			for i in range(prev_idx, new_idx):
				var cell_idx := int(replay_queue[i])
				stitched_grid[cell_idx] = int(target_grid[cell_idx])
			dirty = true
			if new_idx >= replay_queue.size():
				is_replaying = false
				awaiting_complete_tap = true
				_emit_stats()
				emit_signal("replay_finished")
	if pending_stitch and not is_two_finger_pan and touches.size() < 2:
		pending_stitch_timer += delta
		if pending_stitch_timer >= 0.028:
			pending_stitch = false
			is_dragging_stitch = true
			has_last_stitch_pos = true
			last_stitch_pos = pending_stitch_pos
			current_stroke = []
			if _apply_at_cell(pending_stitch_pos):
				dirty = true
				_emit_stats()
	if is_smooth_panning:
		pan_offset = pan_offset.lerp(pan_target_offset, clampf(delta * 9.0, 0.0, 1.0))
		dirty = true
		if pan_offset.distance_to(pan_target_offset) < 1.5:
			pan_offset = pan_target_offset
			is_smooth_panning = false
	if dirty:
		queue_redraw()

func start_completion_replay() -> void:
	preview_mode = true
	awaiting_complete_tap = false
	fit_to_view(true)
	replay_queue.clear()
	var seen: Dictionary = {}
	for idx in stitch_order:
		var i := int(idx)
		if i >= 0 and i < target_grid.size() and int(target_grid[i]) > 0 and not seen.has(i):
			replay_queue.append(i)
			seen[i] = true
	# Include any stitched cell missing from stitch_order
	for i in range(target_grid.size()):
		if int(target_grid[i]) > 0 and not seen.has(i):
			replay_queue.append(i)
			seen[i] = true
	stitched_grid.fill(0)
	replay_cursor = 0.0
	replay_pause_timer = 0.35
	# Aim for a crisp ~2.8s fast-forward replay
	replay_rate = maxf(25.0, float(replay_queue.size()) / 2.8)
	is_replaying = true
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if grid_w <= 0 or grid_h <= 0 or is_replaying:
		return

	# Wheel zoom disabled (locked to 25x15)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			is_panning = mb.pressed
			last_pan_pos = mb.position
			accept_event()
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if awaiting_complete_tap:
					is_panning = true
					last_pan_pos = mb.position
					tap_down_pos = mb.position
					tap_moved = false
				elif tool_mode == "pan":
					is_panning = true
					last_pan_pos = mb.position
				elif touches.size() >= 2 or is_two_finger_pan:
					pending_stitch = false
					is_dragging_stitch = false
				elif mb.double_click and not preview_mode:
					# Double-tap any non-selected color on the artwork to select it immediately
					var dt_cell := screen_to_cell(mb.position)
					if dt_cell.x >= 0 and dt_cell.y >= 0 and dt_cell.x < grid_w and dt_cell.y < grid_h:
						var dt_idx := dt_cell.y * grid_w + dt_cell.x
						var dt_tid := int(target_grid[dt_idx])
						if dt_tid > 0 and dt_tid != selected_color_id:
							selected_color_id = dt_tid
							emit_signal("color_auto_picked", dt_tid)
							queue_redraw()
							accept_event()
							return
				else:
					# Instant stitch on frame 0 (no delay!)
					pending_stitch = false
					is_dragging_stitch = true
					has_last_stitch_pos = true
					last_stitch_pos = mb.position
					current_stroke = []
					if _apply_at_cell(mb.position):
						_emit_stats()
						queue_redraw()
			else:
				if awaiting_complete_tap and not tap_moved and touches.size() < 2:
					is_panning = false
					emit_signal("finished_art_tapped")
					accept_event()
					return
				if pending_stitch and not is_two_finger_pan and touches.size() < 2:
					pending_stitch = false
					current_stroke = []
					if _apply_at_cell(pending_stitch_pos):
						_commit_stroke()
						_emit_stats()
						queue_redraw()
				if is_dragging_stitch:
					_commit_stroke()
				pending_stitch = false
				is_dragging_stitch = false
				has_last_stitch_pos = false
				is_panning = false
			accept_event()
			return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if is_panning or is_two_finger_pan or touches.size() >= 2:
			is_smooth_panning = false
			if awaiting_complete_tap and mm.position.distance_to(tap_down_pos) > 18.0:
				tap_moved = true
			if is_panning:
				pan_offset += mm.position - last_pan_pos
				last_pan_pos = mm.position
				queue_redraw()
			accept_event()
			return
		elif pending_stitch:
			if mm.position.distance_to(pending_stitch_pos) > 4.0:
				pending_stitch = false
				is_dragging_stitch = true
				has_last_stitch_pos = true
				last_stitch_pos = pending_stitch_pos
				current_stroke = []
				var changed := false
				if _apply_at_cell(pending_stitch_pos):
					changed = true
				var step := maxf(4.0, get_cell_size() * 0.25)
				var dist := last_stitch_pos.distance_to(mm.position)
				var steps := maxi(1, int(ceil(dist / step)))
				for i in range(1, steps + 1):
					var pt := last_stitch_pos.lerp(mm.position, float(i) / float(steps))
					if _apply_at_cell(pt):
						changed = true
				last_stitch_pos = mm.position
				if changed:
					_emit_stats()
					queue_redraw()
			accept_event()
			return
		elif is_dragging_stitch and tool_mode != "pan":
			var changed := false
			if has_last_stitch_pos:
				var step := maxf(4.0, get_cell_size() * 0.25)
				var dist := last_stitch_pos.distance_to(mm.position)
				var steps := maxi(1, int(ceil(dist / step)))
				for i in range(1, steps + 1):
					var pt := last_stitch_pos.lerp(mm.position, float(i) / float(steps))
					if _apply_at_cell(pt):
						changed = true
			else:
				changed = _apply_at_cell(mm.position)
			last_stitch_pos = mm.position
			has_last_stitch_pos = true
			if changed:
				_emit_stats()
				queue_redraw()
			accept_event()
			return

	# Multi-touch two-finger pan (never stitches!)
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			touches[st.index] = st.position
			if touches.size() >= 2:
				# Immediately cancel any pending/active single-finger stitch
				pending_stitch = false
				is_dragging_stitch = false
				current_stroke.clear()
				is_two_finger_pan = true
				var pts := touches.values()
				last_pan_pos = (pts[0] + pts[1]) * 0.5
		else:
			touches.erase(st.index)
			if touches.size() == 0:
				is_two_finger_pan = false
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		touches[sd.index] = sd.position
		if touches.size() >= 2:
			var pts := touches.values()
			var center: Vector2 = (pts[0] + pts[1]) * 0.5
			pan_offset += center - last_pan_pos
			last_pan_pos = center
			queue_redraw()
			accept_event()

func _zoom_at(screen_pos: Vector2, factor: float) -> void:
	var new_zoom := clampf(zoom * factor, min_zoom, max_zoom)
	var ratio := new_zoom / zoom
	var center := size * 0.5
	var rel := screen_pos - center - pan_offset
	pan_offset -= rel * (ratio - 1.0)
	zoom = new_zoom
	queue_redraw()

func _apply_at_cell(pos: Vector2) -> bool:
	var cell := screen_to_cell(pos)
	if cell.x < 0 or cell.y < 0 or cell.x >= grid_w or cell.y >= grid_h:
		return false
	var idx := cell.y * grid_w + cell.x
	var target_id := int(target_grid[idx])
	if target_id == 0:
		return false

	var old_val := int(stitched_grid[idx])
	if tool_mode == "erase":
		if old_val == 0:
			return false
		stitched_grid[idx] = 0
		current_stroke.append([idx, old_val, 0])
		return true

	# Stitch mode: ONLY allow matching target color (mistakes disabled)
	if old_val == target_id or target_id != selected_color_id:
		return false

	stitched_grid[idx] = target_id
	current_stroke.append([idx, old_val, target_id])
	if old_val != target_id:
		cached_done += 1
		if cached_counts.has(target_id):
			cached_counts[target_id]["done"] = int(cached_counts[target_id]["done"]) + 1
	if not stitch_order.has(idx):
		stitch_order.append(idx)
	if hint_cell == cell:
		hint_cell = Vector2i(-1, -1)
		hint_timer = 0.0
	return true

func _commit_stroke() -> void:
	if current_stroke.is_empty():
		return
	undo_stack.append(current_stroke.duplicate())
	redo_stack.clear()
	current_stroke.clear()
	SaveManager.save_progress(String(pattern.get("id", "")), stitched_grid, grid_w, grid_h, stitch_order)
	_emit_stats()
	_check_complete()

func undo() -> void:
	if undo_stack.is_empty():
		return
	var stroke: Array = undo_stack.pop_back()
	for change in stroke:
		stitched_grid[int(change[0])] = int(change[1])
	redo_stack.append(stroke)
	SaveManager.save_progress(String(pattern.get("id", "")), stitched_grid, grid_w, grid_h)
	_emit_stats()
	queue_redraw()

func redo() -> void:
	if redo_stack.is_empty():
		return
	var stroke: Array = redo_stack.pop_back()
	for change in stroke:
		stitched_grid[int(change[0])] = int(change[2])
	undo_stack.append(stroke)
	SaveManager.save_progress(String(pattern.get("id", "")), stitched_grid, grid_w, grid_h)
	_emit_stats()
	queue_redraw()

func find_nearest_unstitched(color_id: int) -> void:
	var cs := get_cell_size()
	var best := Vector2i(-1, -1)
	# Pick the top-most, left-most unstitched cell matching color_id
	for y in range(grid_h):
		for x in range(grid_w):
			var idx := y * grid_w + x
			if int(target_grid[idx]) == color_id and int(stitched_grid[idx]) != color_id:
				best = Vector2i(x, y)
				break
		if best.x >= 0:
			break
	if best.x >= 0:
		hint_cell = best
		hint_timer = 2.0
		# Place the target square in the exact middle center of the art canvas
		var cell_center_from_grid := Vector2((best.x + 0.5) * cs, (best.y + 0.5) * cs)
		var grid_half := Vector2(grid_w * cs * 0.5, grid_h * cs * 0.5)
		pan_target_offset = grid_half - cell_center_from_grid
		is_smooth_panning = true
		queue_redraw()

func find_hint() -> void:
	find_nearest_unstitched(selected_color_id)

func cheat_solve_all() -> void:
	if target_grid.is_empty():
		return
	stitch_order.clear()
	for i in range(target_grid.size()):
		var tid := int(target_grid[i])
		if tid > 0:
			stitched_grid[i] = tid
			stitch_order.append(i)
	SaveManager.save_progress(String(pattern.get("id", "")), stitched_grid, grid_w, grid_h, stitch_order)
	_emit_stats()
	start_completion_replay()

func reset_progress() -> void:
	stitched_grid.fill(0)
	stitch_order.clear()
	undo_stack.clear()
	redo_stack.clear()
	is_replaying = false
	awaiting_complete_tap = false
	preview_mode = false
	SaveManager.delete_progress(String(pattern.get("id", "")))
	fit_to_view(false)
	_recompute_stats()
	_emit_stats()
	queue_redraw()

func _recompute_stats() -> void:
	cached_done = 0
	cached_total = 0
	cached_counts.clear()
	for entry in palette_map.values():
		cached_counts[int(entry["id"])] = {"done": 0, "total": 0}
	for i in range(target_grid.size()):
		var tid := int(target_grid[i])
		if tid == 0:
			continue
		cached_total += 1
		cached_counts[tid]["total"] = int(cached_counts[tid]["total"]) + 1
		if int(stitched_grid[i]) == tid:
			cached_done += 1
			cached_counts[tid]["done"] = int(cached_counts[tid]["done"]) + 1

func _emit_stats() -> void:
	emit_signal("stitch_changed", cached_done, cached_total, cached_counts)

func _check_complete() -> void:
	var total := 0
	var done := 0
	for i in range(target_grid.size()):
		var tid := int(target_grid[i])
		if tid == 0:
			continue
		total += 1
		if int(stitched_grid[i]) == tid:
			done += 1
	if total > 0 and done == total:
		emit_signal("pattern_completed")

func _draw() -> void:
	var fabric := SaveManager.get_fabric_colors()
	var bg_col: Color = fabric["bg"]
	var hole_col: Color = fabric["hole"]
	var grid_col: Color = fabric["grid"]
	var grid10_col: Color = fabric["grid10"]
	var text_col: Color = fabric["text"]

	# Background around canvas
	draw_rect(Rect2(Vector2.ZERO, size), bg_col.darkened(0.08))

	if grid_w <= 0 or grid_h <= 0:
		return

	var cs := get_cell_size()
	var origin := get_grid_origin()
	var total_size := Vector2(grid_w * cs, grid_h * cs)
	var pad := maxf(8.0, cs * 0.25)

	# Soft fabric shadow & main Aida cloth square
	draw_rect(Rect2(origin - Vector2(pad, pad) + Vector2(6, 8), total_size + Vector2(pad * 2, pad * 2)), Color(0, 0, 0, 0.14))
	draw_rect(Rect2(origin - Vector2(pad, pad), total_size + Vector2(pad * 2, pad * 2)), bg_col)

	var auto_hl := bool(SaveManager.settings.get("auto_highlight", true))
	var show_grid := bool(SaveManager.settings.get("show_grid", true)) and not preview_mode

	# Viewport culling: only draw cells actually visible on screen (huge FPS boost on large patterns!)
	var x_start := maxi(0, int(floor(-origin.x / cs)) - 1)
	var x_end := mini(grid_w - 1, int(floor((size.x - origin.x) / cs)) + 1)
	var y_start := maxi(0, int(floor(-origin.y / cs)) - 1)
	var y_end := mini(grid_h - 1, int(floor((size.y - origin.y) / cs)) + 1)

	# Draw visible cells
	for y in range(y_start, y_end + 1):
		for x in range(x_start, x_end + 1):
			var idx := y * grid_w + x
			var rect := Rect2(origin + Vector2(x * cs, y * cs), Vector2(cs, cs))
			var tid := int(target_grid[idx])
			var sid := int(stitched_grid[idx])

			# Aida fabric corner holes
			if not preview_mode and cs >= 18.0:
				var hr := maxf(1.2, cs * 0.045)
				draw_circle(rect.position, hr, hole_col)

			if sid > 0 and palette_map.has(sid):
				# Stitched full-coverage macro-fiber cross-stitch!
				var col := Color(String(palette_map[sid]["hex"]))
				_draw_cross_stitch(rect, col)
			elif tid > 0 and not preview_mode and palette_map.has(tid):
				var info: Dictionary = palette_map[tid]
				var is_sel := (tid == selected_color_id)
				if fabric_texture != null:
					var f_tint := Color("#B8C4D4") if (auto_hl and is_sel) else Color("#FFFFFF")
					draw_texture_rect(fabric_texture, rect, false, f_tint if is_sel else bg_col)
				else:
					draw_rect(rect.grow(-1.0), Color("#B8C4D4") if (auto_hl and is_sel) else Color(bg_col))

				# Clear black border around every unstitched square
				if auto_hl and is_sel:
					draw_rect(rect.grow(-0.5), Color("#000000"), false, maxf(2.5, cs * 0.065))
				else:
					draw_rect(rect, Color("#000000"), false, maxf(1.2, cs * 0.03))

				# Bold, easy-to-read symbol text
				if cs >= 14.0:
					var sym := String(info["symbol"])
					var fsize := int(clampf(cs * (0.60 if is_sel else 0.50), 11.0, 36.0))
					var s_col := Color("#000000") if is_sel else Color("#222222")
					var o_size := 3 if is_sel else 1
					var ts := font.get_string_size(sym, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
					var tpos := rect.position + Vector2((cs - ts.x) * 0.5, (cs + ts.y * 0.65) * 0.5)
					draw_string_outline(font, tpos, sym, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, o_size, Color(0, 0, 0, 0.85 if is_sel else 0.45))
					draw_string(font, tpos, sym, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, s_col)

	# Hint highlight ring
	if hint_timer > 0.0 and hint_cell.x >= 0:
		var hrect := Rect2(origin + Vector2(hint_cell.x * cs, hint_cell.y * cs), Vector2(cs, cs))
		var pulse := 0.5 + 0.5 * sin(hint_timer * 10.0)
		draw_rect(hrect.grow(2.0 + pulse * 4.0), Color(1.0, 0.78, 0.12, 0.9), false, 4.0)

	# Error cell flash
	if error_timer > 0.0 and error_cell.x >= 0:
		var erect := Rect2(origin + Vector2(error_cell.x * cs, error_cell.y * cs), Vector2(cs, cs))
		draw_rect(erect, Color(0.9, 0.15, 0.2, error_timer * 0.9), false, 4.0)

	# Grid lines (culled to visible range)
	if show_grid:
		var gy0 := maxf(origin.y, 0.0)
		var gy1 := minf(origin.y + total_size.y, size.y)
		var gx0 := maxf(origin.x, 0.0)
		var gx1 := minf(origin.x + total_size.x, size.x)
		for x in range(x_start, mini(grid_w, x_end + 1) + 1):
			var px := origin.x + x * cs
			draw_line(
				Vector2(px, gy0),
				Vector2(px, gy1),
				grid_col,
				1.0
			)
		for y in range(y_start, mini(grid_h, y_end + 1) + 1):
			var py := origin.y + y * cs
			draw_line(
				Vector2(gx0, py),
				Vector2(gx1, py),
				grid_col,
				1.0
			)

func _draw_cross_stitch(rect: Rect2, col: Color) -> void:
	# Boost saturation & value slightly so the macro thread texture looks vibrant
	var vibrant := Color.from_hsv(col.h, minf(1.0, col.s * 1.32), minf(1.0, col.v * 1.28), 1.0)
	if stitch_texture != null:
		# Expand slightly by 0.5px to prevent hairline seams between zoomed cells
		draw_texture_rect(stitch_texture, rect.grow(0.5), false, vibrant)
	else:
		draw_rect(rect, vibrant)
