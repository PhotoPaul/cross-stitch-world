class_name PhotoCropper
extends Control

var source_image: Image
var texture: ImageTexture
var zoom: float = 1.0
var min_zoom: float = 0.5
var max_zoom: float = 6.0
var pan_offset: Vector2 = Vector2.ZERO

var touches: Dictionary = {}
var is_dragging: bool = false
var last_pos: Vector2 = Vector2.ZERO
var last_pinch_dist: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(func(): _clamp_pan(); queue_redraw())

func set_image(img: Image) -> void:
	source_image = img
	texture = ImageTexture.create_from_image(img)
	zoom = 1.0
	pan_offset = Vector2.ZERO
	# Fit image so its shorter side fills the crop square
	if source_image and size.x > 10 and size.y > 10:
		var crop_sz := _get_crop_rect().size.x
		var iw := float(source_image.get_width())
		var ih := float(source_image.get_height())
		var cover_scale := maxf(crop_sz / iw, crop_sz / ih)
		min_zoom = cover_scale * 0.5
		max_zoom = cover_scale * 8.0
		zoom = cover_scale
	queue_redraw()

func _get_crop_rect() -> Rect2:
	var s := minf(size.x, size.y) * 0.78
	var pos := (size - Vector2(s, s)) * 0.5
	return Rect2(pos, Vector2(s, s))

func _get_image_rect() -> Rect2:
	if source_image == null:
		return Rect2()
	var iw := float(source_image.get_width()) * zoom
	var ih := float(source_image.get_height()) * zoom
	var pos := (size - Vector2(iw, ih)) * 0.5 + pan_offset
	return Rect2(pos, Vector2(iw, ih))

func _clamp_pan() -> void:
	if source_image == null:
		return
	var crop := _get_crop_rect()
	var iw := float(source_image.get_width()) * zoom
	var ih := float(source_image.get_height()) * zoom
	var max_x := maxf(0.0, (iw - crop.size.x) * 0.5)
	var max_y := maxf(0.0, (ih - crop.size.y) * 0.5)
	pan_offset.x = clampf(pan_offset.x, -max_x, max_x)
	pan_offset.y = clampf(pan_offset.y, -max_y, max_y)

func _gui_input(event: InputEvent) -> void:
	if source_image == null:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom = clampf(zoom * 1.15, min_zoom, max_zoom)
			_clamp_pan()
			queue_redraw()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom = clampf(zoom * 0.87, min_zoom, max_zoom)
			_clamp_pan()
			queue_redraw()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			is_dragging = mb.pressed
			last_pos = mb.position
			accept_event()

	elif event is InputEventMouseMotion and is_dragging and touches.size() < 2:
		var mm := event as InputEventMouseMotion
		pan_offset += mm.position - last_pos
		last_pos = mm.position
		_clamp_pan()
		queue_redraw()
		accept_event()

	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			touches[st.index] = st.position
			if touches.size() == 2:
				var pts := touches.values()
				last_pinch_dist = pts[0].distance_to(pts[1])
				last_pos = (pts[0] + pts[1]) * 0.5
		else:
			touches.erase(st.index)
			if touches.size() < 2:
				last_pinch_dist = 0.0

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		touches[sd.index] = sd.position
		if touches.size() == 2:
			var pts := touches.values()
			var dist: float = pts[0].distance_to(pts[1])
			var center: Vector2 = (pts[0] + pts[1]) * 0.5
			if last_pinch_dist > 10.0:
				zoom = clampf(zoom * (dist / last_pinch_dist), min_zoom, max_zoom)
			pan_offset += center - last_pos
			last_pos = center
			last_pinch_dist = dist
			_clamp_pan()
			queue_redraw()
			accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1A1A1E"))
	if texture == null:
		return
	var img_rect := _get_image_rect()
	draw_texture_rect(texture, img_rect, false)

	var crop := _get_crop_rect()
	var dim := Color(0, 0, 0, 0.55)
	# Dimmed regions outside the square crop frame
	draw_rect(Rect2(0, 0, size.x, crop.position.y), dim)
	draw_rect(Rect2(0, crop.end.y, size.x, size.y - crop.end.y), dim)
	draw_rect(Rect2(0, crop.position.y, crop.position.x, crop.size.y), dim)
	draw_rect(Rect2(crop.end.x, crop.position.y, size.x - crop.end.x, crop.size.y), dim)
	# Crop border
	draw_rect(crop, Color.WHITE, false, 4.0)
	# Rule-of-thirds guides
	var gcol := Color(1, 1, 1, 0.35)
	for i in [1, 2]:
		var gx := crop.position.x + crop.size.x * float(i) / 3.0
		var gy := crop.position.y + crop.size.y * float(i) / 3.0
		draw_line(Vector2(gx, crop.position.y), Vector2(gx, crop.end.y), gcol, 1.5)
		draw_line(Vector2(crop.position.x, gy), Vector2(crop.end.x, gy), gcol, 1.5)

func get_cropped_image(out_size: int) -> Image:
	if source_image == null:
		return null
	var crop := _get_crop_rect()
	var img_rect := _get_image_rect()
	var sx := (crop.position.x - img_rect.position.x) / zoom
	var sy := (crop.position.y - img_rect.position.y) / zoom
	var sw := crop.size.x / zoom
	var sh := crop.size.y / zoom

	var iw := source_image.get_width()
	var ih := source_image.get_height()
	var rx := clampi(int(round(sx)), 0, iw - 1)
	var ry := clampi(int(round(sy)), 0, ih - 1)
	var rw := clampi(int(round(sw)), 1, iw - rx)
	var rh := clampi(int(round(sh)), 1, ih - ry)

	var region := source_image.get_region(Rect2i(rx, ry, rw, rh))
	region.resize(out_size, out_size, Image.INTERPOLATE_BILINEAR)
	return region
