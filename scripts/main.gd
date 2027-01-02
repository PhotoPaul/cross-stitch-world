extends Control

# Colors for cozy UI theme
const UI_BG := Color("#F4EFE6")
const UI_CARD := Color("#FFFFFF")
const UI_ACCENT := Color("#C94A5A")
const UI_ACCENT_DARK := Color("#A33544")
const UI_TEXT := Color("#2E241C")
const UI_MUTED := Color("#786A5E")
const UI_BORDER := Color("#DDD2C4")

var patterns: Array = []
var current_category: String = "All"
var current_pattern: Dictionary = {}

# Views
var gallery_view: Control
var stitch_view: Control
var creator_view: Control
var crop_view: Control
var settings_overlay: Control
var complete_overlay: Control

# Photo crop & convert widgets
var file_dialog: FileDialog
var photo_cropper: PhotoCropper
var crop_name_edit: LineEdit
var crop_grid_w: int = 120
var crop_grid_h: int = 160
var crop_max_colors: int = 12
var crop_size_btns: Array = []
var crop_color_btns: Array = []

# Gallery widgets
var category_bar: HBoxContainer
var gallery_grid: GridContainer

# Stitch view widgets
var stitch_title_lbl: Label
var stitch_progress_lbl: Label
var stitch_progress_bar: ProgressBar
var canvas: StitchCanvas
var palette_bar: HBoxContainer
var palette_buttons: Dictionary = {}
var mode_stitch_btn: Button
var mode_pan_btn: Button
var mode_erase_btn: Button
var preview_btn: Button

# Creator view widgets
var creator_name_edit: LineEdit
var creator_grid_data: Array = []
var creator_color_idx: int = 2
var creator_eraser: bool = false
var creator_cells: Array = []
var creator_palette_btns: Array = []

# Audio
var sfx_player: AudioStreamPlayer
var sfx_stitch: AudioStreamWAV
var sfx_error: AudioStreamWAV

func _ready() -> void:
	SaveManager.load_settings()
	if ResourceLoader.exists("res://assets/stitch_thread.jpg"):
		thread_preview_tex = load("res://assets/stitch_thread.jpg")
	_init_audio()
	_apply_base_theme()
	_build_gallery_view()
	_build_stitch_view()
	_build_creator_view()
	_build_crop_view()
	_build_file_dialog()
	_build_settings_overlay()
	_build_complete_overlay()
	_refresh_patterns()
	_show_view("gallery")
	var updater := AutoUpdater.new()
	add_child(updater)

func _init_audio() -> void:
	sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	sfx_stitch = _make_pop_wav(520.0, 0.045, 0.18)
	sfx_error = _make_pop_wav(190.0, 0.09, 0.22)

func _make_pop_wav(freq: float, duration: float, vol: float) -> AudioStreamWAV:
	var mix_rate := 22050
	var samples := int(mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / float(mix_rate)
		var env := exp(-t * 38.0)
		var s := sin(TAU * freq * t) * env * vol
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = data
	return wav

func _play_stitch_sfx() -> void:
	pass

func _play_error_sfx() -> void:
	pass

func _apply_base_theme() -> void:
	var bg := ColorRect.new()
	bg.color = UI_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

func _make_stylebox(bg_col: Color, radius: int = 16, border_col: Color = Color.TRANSPARENT, border_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if border_w > 0:
		sb.border_width_left = border_w
		sb.border_width_top = border_w
		sb.border_width_right = border_w
		sb.border_width_bottom = border_w
		sb.border_color = border_col
	return sb

func _make_button(text: String, bg_col: Color = UI_CARD, fg_col: Color = UI_TEXT, font_sz: int = 28, radius: int = 14) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", fg_col)
	b.add_theme_color_override("font_hover_color", fg_col)
	b.add_theme_color_override("font_pressed_color", fg_col)
	b.add_theme_stylebox_override("normal", _make_stylebox(bg_col, radius, UI_BORDER, 2))
	b.add_theme_stylebox_override("hover", _make_stylebox(bg_col.darkened(0.05), radius, UI_ACCENT, 2))
	b.add_theme_stylebox_override("pressed", _make_stylebox(bg_col.darkened(0.1), radius, UI_ACCENT, 2))
	b.focus_mode = Control.FOCUS_NONE
	return b

func _show_view(which: String) -> void:
	gallery_view.visible = (which == "gallery")
	stitch_view.visible = (which == "stitch")
	creator_view.visible = (which == "creator")
	if crop_view:
		crop_view.visible = (which == "crop")
	settings_overlay.visible = false
	complete_overlay.visible = false
	if which == "gallery":
		_refresh_patterns()

# ---------------------------------------------------------------------------
# GALLERY VIEW
# ---------------------------------------------------------------------------
func _build_gallery_view() -> void:
	gallery_view = VBoxContainer.new()
	gallery_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	gallery_view.add_theme_constant_override("separation", 12)
	add_child(gallery_view)

	# Header
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", _make_stylebox(UI_CARD, 0, UI_BORDER, 2))
	gallery_view.add_child(header_panel)

	var header_margin := MarginContainer.new()
	header_margin.add_theme_constant_override("margin_left", 28)
	header_margin.add_theme_constant_override("margin_right", 28)
	header_margin.add_theme_constant_override("margin_top", 28)
	header_margin.add_theme_constant_override("margin_bottom", 20)
	header_panel.add_child(header_margin)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 16)
	header_margin.add_child(header_row)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title_col)

	var title_lbl := Label.new()
	title_lbl.text = "Cross-Stitch World"
	title_lbl.add_theme_font_size_override("font_size", 46)
	title_lbl.add_theme_color_override("font_color", UI_TEXT)
	title_col.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Pick a pattern & start stitching"
	sub_lbl.add_theme_font_size_override("font_size", 24)
	sub_lbl.add_theme_color_override("font_color", UI_MUTED)
	title_col.add_child(sub_lbl)

	var reset_all_btn := _make_button("Reset All", UI_BG, UI_TEXT, 24, 16)
	reset_all_btn.custom_minimum_size = Vector2(150, 74)
	reset_all_btn.pressed.connect(_confirm_reset_all)
	header_row.add_child(reset_all_btn)

	var photo_btn := _make_button("Photo", UI_BG, UI_TEXT, 26, 16)
	photo_btn.custom_minimum_size = Vector2(118, 74)
	photo_btn.pressed.connect(func(): _open_photo_picker())
	header_row.add_child(photo_btn)

	var create_btn := _make_button("+ Create", UI_ACCENT, Color.WHITE, 26, 16)
	create_btn.custom_minimum_size = Vector2(150, 74)
	create_btn.pressed.connect(func(): _open_creator())
	header_row.add_child(create_btn)

	var gear_btn := _make_button("⚙", UI_BG, UI_TEXT, 36, 16)
	gear_btn.custom_minimum_size = Vector2(78, 74)
	gear_btn.pressed.connect(func(): settings_overlay.visible = true)
	header_row.add_child(gear_btn)

	# Category filter scroll
	var cat_scroll := ScrollContainer.new()
	cat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_scroll.custom_minimum_size = Vector2(0, 82)
	gallery_view.add_child(cat_scroll)

	var cat_margin := MarginContainer.new()
	cat_margin.add_theme_constant_override("margin_left", 24)
	cat_margin.add_theme_constant_override("margin_right", 24)
	cat_margin.add_theme_constant_override("margin_top", 6)
	cat_margin.add_theme_constant_override("margin_bottom", 6)
	cat_scroll.add_child(cat_margin)

	category_bar = HBoxContainer.new()
	category_bar.add_theme_constant_override("separation", 12)
	cat_margin.add_child(category_bar)

	# Grid scroll
	var grid_scroll := ScrollContainer.new()
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gallery_view.add_child(grid_scroll)

	var grid_margin := MarginContainer.new()
	grid_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_margin.add_theme_constant_override("margin_left", 24)
	grid_margin.add_theme_constant_override("margin_right", 24)
	grid_margin.add_theme_constant_override("margin_top", 8)
	grid_margin.add_theme_constant_override("margin_bottom", 32)
	grid_scroll.add_child(grid_margin)

	gallery_grid = GridContainer.new()
	gallery_grid.columns = 4
	gallery_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_grid.add_theme_constant_override("h_separation", 20)
	gallery_grid.add_theme_constant_override("v_separation", 20)
	grid_margin.add_child(gallery_grid)

func _refresh_patterns() -> void:
	patterns = PatternLibrary.get_all_patterns()
	# Rebuild category chips
	for c in category_bar.get_children():
		c.queue_free()
	for cat in PatternLibrary.CATEGORIES:
		var is_sel: bool = (cat == current_category)
		var btn := _make_button(cat, UI_ACCENT if is_sel else UI_CARD, Color.WHITE if is_sel else UI_TEXT, 26, 28)
		btn.custom_minimum_size = Vector2(0, 62)
		btn.pressed.connect(func():
			current_category = cat
			_refresh_patterns()
		)
		category_bar.add_child(btn)

	# Rebuild pattern cards
	for c in gallery_grid.get_children():
		c.queue_free()

	for p in patterns:
		var pid := String(p.get("id", ""))
		var save := SaveManager.load_progress(pid)
		var stitched_arr: Array = save.get("stitched", [])
		var done_count := int(save.get("stitched_count", 0))
		var total_count := int(p.get("total_stitches", 1))
		var pct := 0
		if total_count > 0:
			pct = int(round(100.0 * float(done_count) / float(total_count)))

		if current_category == "In Progress" and done_count == 0:
			continue
		elif current_category == "Custom" and not bool(p.get("is_custom", false)):
			continue
		elif current_category != "All" and current_category != "In Progress" and current_category != "Custom" and String(p.get("category", "")) != current_category:
			continue

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_theme_stylebox_override("panel", _make_stylebox(UI_CARD, 22, UI_BORDER, 2))
		gallery_grid.add_child(card)

		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_PASS
		pad.add_theme_constant_override("margin_left", 16)
		pad.add_theme_constant_override("margin_right", 16)
		pad.add_theme_constant_override("margin_top", 16)
		pad.add_theme_constant_override("margin_bottom", 16)
		card.add_child(pad)

		var vbox := VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_PASS
		vbox.add_theme_constant_override("separation", 10)
		pad.add_child(vbox)

		if pct == 100:
			var thumb := PatternThumb.new()
			thumb.mouse_filter = Control.MOUSE_FILTER_PASS
			thumb.custom_minimum_size = Vector2(220, 220)
			thumb.setup(p, stitched_arr)
			vbox.add_child(thumb)
		else:
			# Surprise mystery card — hide picture until 100% completed!
			var mystery := PanelContainer.new()
			mystery.mouse_filter = Control.MOUSE_FILTER_PASS
			mystery.custom_minimum_size = Vector2(220, 220)
			mystery.add_theme_stylebox_override("panel", _make_stylebox(Color("#EAE2D4"), 16, UI_BORDER, 2))
			vbox.add_child(mystery)

			var m_lbl := Label.new()
			m_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
			m_lbl.text = "%d × %d" % [int(p["width"]), int(p["height"])]
			m_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			m_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			m_lbl.add_theme_font_size_override("font_size", 42)
			m_lbl.add_theme_color_override("font_color", UI_MUTED)
			mystery.add_child(m_lbl)

		var t_lbl := Label.new()
		t_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		t_lbl.text = String(p.get("title", "Pattern")) if pct == 100 else "%d × %d" % [int(p["width"]), int(p["height"])]
		t_lbl.add_theme_font_size_override("font_size", 30)
		t_lbl.add_theme_color_override("font_color", UI_TEXT)
		t_lbl.clip_text = true
		vbox.add_child(t_lbl)

		var meta_lbl := Label.new()
		meta_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		meta_lbl.text = "%s • %d×%d • %d%%" % [String(p.get("difficulty", "Easy")), int(p["width"]), int(p["height"]), pct]
		meta_lbl.add_theme_font_size_override("font_size", 22)
		meta_lbl.add_theme_color_override("font_color", UI_ACCENT if pct == 100 else UI_MUTED)
		vbox.add_child(meta_lbl)

		var pb := ProgressBar.new()
		pb.mouse_filter = Control.MOUSE_FILTER_PASS
		pb.min_value = 0
		pb.max_value = 100
		pb.value = pct
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 12)
		pb.add_theme_stylebox_override("background", _make_stylebox(UI_BG, 6))
		pb.add_theme_stylebox_override("fill", _make_stylebox(UI_ACCENT if pct < 100 else Color("#3E9A5F"), 6))
		vbox.add_child(pb)

		var btn_row := HBoxContainer.new()
		btn_row.mouse_filter = Control.MOUSE_FILTER_PASS
		btn_row.add_theme_constant_override("separation", 10)
		vbox.add_child(btn_row)

		var open_btn := _make_button("Completed ✓" if pct == 100 else ("Continue" if done_count > 0 else "Stitch"), UI_ACCENT if pct < 100 else Color("#3E9A5F"), Color.WHITE, 26, 14)
		open_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		open_btn.custom_minimum_size = Vector2(0, 62)
		open_btn.pressed.connect(func(): _open_pattern(p))
		btn_row.add_child(open_btn)

		if done_count > 0:
			var rst_btn := _make_button("Reset", UI_BG, UI_TEXT, 22, 14)
			rst_btn.mouse_filter = Control.MOUSE_FILTER_PASS
			rst_btn.custom_minimum_size = Vector2(104, 62)
			rst_btn.pressed.connect(func():
				SaveManager.delete_progress(pid)
				_refresh_patterns()
			)
			btn_row.add_child(rst_btn)

func _confirm_reset_all() -> void:
	var dlg := ConfirmationDialog.new()
	dlg.title = "Reset All Pieces?"
	dlg.dialog_text = "Are you sure you want to reset progress on ALL pieces?"
	dlg.ok_button_text = "Reset All"
	dlg.cancel_button_text = "Cancel"
	dlg.confirmed.connect(func():
		for p in PatternLibrary.get_all_patterns():
			SaveManager.delete_progress(String(p.get("id", "")))
		_refresh_patterns()
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	add_child(dlg)
	dlg.popup_centered()

# ---------------------------------------------------------------------------
# STITCHING VIEW (Landscape Cross-Stitch World layout)
# ---------------------------------------------------------------------------
var sidebar_timer_lbl: Label
var sidebar_thumb: PatternThumb
var sidebar_pct_lbl: Label
var sidebar_sym_lbl: Label
var sidebar_count_lbl: Label
var sidebar_swatch_panel: PanelContainer
var sidebar_swatch_tex: TextureRect
var thread_preview_tex: Texture2D
var zoom_preset_btns: Dictionary = {}
var palette_drawer: Control
var palette_backdrop: Control
var palette_grid: GridContainer
var thumb_mystery_cover: ColorRect
var session_seconds: float = 0.0
var is_stitch_timer_active: bool = false

# Long-press tracking for color swatch button & picker buttons
const LONG_PRESS_TIME := 0.42
var swatch_holding: bool = false
var swatch_hold_time: float = 0.0
var swatch_long_fired: bool = false
var picker_holding_cid: int = -1
var picker_hold_time: float = 0.0
var picker_long_fired: bool = false

# Triple-tap Menu cheat code state
var menu_tap_count: int = 0
var menu_tap_timer: float = 0.0

func _process(delta: float) -> void:
	if menu_tap_count > 0:
		menu_tap_timer -= delta
		if menu_tap_timer <= 0.0:
			var count := menu_tap_count
			menu_tap_count = 0
			if count == 1:
				is_stitch_timer_active = false
				_show_view("gallery")
	if swatch_holding and not swatch_long_fired:
		swatch_hold_time += delta
		if swatch_hold_time >= LONG_PRESS_TIME:
			swatch_long_fired = true
			if canvas:
				canvas.find_nearest_unstitched(canvas.selected_color_id)
	if picker_holding_cid >= 0 and not picker_long_fired:
		picker_hold_time += delta
		if picker_hold_time >= LONG_PRESS_TIME:
			picker_long_fired = true
			var cid := picker_holding_cid
			canvas.selected_color_id = cid
			canvas.tool_mode = "stitch"
			if palette_drawer:
				palette_drawer.visible = false
			if palette_backdrop:
				palette_backdrop.visible = false
			_update_tool_buttons()
			_update_palette_selection()
			_refresh_sidebar_swatch(cid)
			canvas.find_nearest_unstitched(cid)
	if is_stitch_timer_active and stitch_view != null and stitch_view.visible:
		session_seconds += delta
		var total_m := int(floor(session_seconds / 60.0))
		var h := int(floor(float(total_m) / 60.0))
		var m := total_m % 60
		if sidebar_timer_lbl:
			if h > 0:
				sidebar_timer_lbl.text = "⏱ %dh %dm" % [h, m]
			else:
				sidebar_timer_lbl.text = "⏱ %dm" % m

func _build_stitch_view() -> void:
	stitch_view = HBoxContainer.new()
	stitch_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	stitch_view.add_theme_constant_override("separation", 0)
	add_child(stitch_view)

	# LEFT: Full-height interactive canvas
	canvas = StitchCanvas.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.stitch_changed.connect(_on_stitch_changed)
	canvas.pattern_completed.connect(_on_pattern_completed)
	canvas.replay_finished.connect(_on_replay_finished)
	canvas.finished_art_tapped.connect(_on_finished_art_tapped)
	canvas.color_auto_picked.connect(_on_color_auto_picked)
	canvas.wrong_stitch_attempted.connect(_play_error_sfx)
	stitch_view.add_child(canvas)

	# RIGHT: Deep blue Cross-Stitch World sidebar
	var sidebar := PanelContainer.new()
	sidebar.custom_minimum_size = Vector2(310, 0)
	sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_stylebox_override("panel", _make_stylebox(Color("#2F4C73"), 0, Color("#1E3350"), 2))
	stitch_view.add_child(sidebar)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 14)
	sidebar.add_child(sv)

	# Bright lime-green "Menu" button at top
	var menu_btn := Button.new()
	menu_btn.text = "Menu"
	menu_btn.custom_minimum_size = Vector2(0, 92)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.add_theme_font_size_override("font_size", 42)
	menu_btn.add_theme_color_override("font_color", Color.WHITE)
	menu_btn.add_theme_stylebox_override("normal", _make_stylebox(Color("#8BC53F"), 0, Color("#6FA32C"), 3))
	menu_btn.add_theme_stylebox_override("hover", _make_stylebox(Color("#9AD44C"), 0, Color("#6FA32C"), 3))
	menu_btn.add_theme_stylebox_override("pressed", _make_stylebox(Color("#77AD32"), 0, Color("#5B8722"), 3))
	menu_btn.pressed.connect(func():
		menu_tap_count += 1
		menu_tap_timer = 0.35
		if menu_tap_count >= 3:
			menu_tap_count = 0
			menu_tap_timer = 0.0
			if canvas:
				canvas.cheat_solve_all()
	)
	sv.add_child(menu_btn)

	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_bottom", 18)
	sv.add_child(pad)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	pad.add_child(col)

	# Timer
	sidebar_timer_lbl = Label.new()
	sidebar_timer_lbl.text = "⏱ 0m"
	sidebar_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sidebar_timer_lbl.add_theme_font_size_override("font_size", 32)
	sidebar_timer_lbl.add_theme_color_override("font_color", Color.WHITE)
	col.add_child(sidebar_timer_lbl)

	# Top spacer to vertically center the color picker swatch on the sidebar
	var sp_top := Control.new()
	sp_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp_top)

	# Selected Color Swatch box vertically centered on the right sidebar
	var swatch_btn := Button.new()
	swatch_btn.custom_minimum_size = Vector2(0, 108)
	swatch_btn.focus_mode = Control.FOCUS_NONE
	swatch_btn.add_theme_stylebox_override("normal", _make_stylebox(Color.WHITE, 8, Color.WHITE, 4))
	swatch_btn.add_theme_stylebox_override("hover", _make_stylebox(Color("#F0F4FA"), 8, Color("#F2D649"), 4))
	swatch_btn.button_down.connect(func():
		swatch_holding = true
		swatch_hold_time = 0.0
		swatch_long_fired = false
	)
	swatch_btn.button_up.connect(func():
		var was_long := swatch_long_fired
		swatch_holding = false
		swatch_long_fired = false
		if not was_long and palette_drawer:
			palette_drawer.visible = not palette_drawer.visible
			if palette_backdrop:
				palette_backdrop.visible = palette_drawer.visible
	)
	col.add_child(swatch_btn)

	var sw_row := HBoxContainer.new()
	sw_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	sw_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw_row.add_theme_constant_override("separation", 4)
	swatch_btn.add_child(sw_row)

	var sym_box := PanelContainer.new()
	sym_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sym_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sym_box.add_theme_stylebox_override("panel", _make_stylebox(Color("#F4F6FA"), 4))
	sw_row.add_child(sym_box)

	sidebar_sym_lbl = Label.new()
	sidebar_sym_lbl.text = "A"
	sidebar_sym_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sidebar_sym_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sidebar_sym_lbl.add_theme_font_size_override("font_size", 46)
	sidebar_sym_lbl.add_theme_color_override("font_color", Color("#1F2A3A"))
	sym_box.add_child(sidebar_sym_lbl)

	sidebar_swatch_panel = PanelContainer.new()
	sidebar_swatch_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar_swatch_panel.clip_contents = true
	sidebar_swatch_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sidebar_swatch_panel.add_theme_stylebox_override("panel", _make_stylebox(Color("#2F6E6E"), 4))
	sw_row.add_child(sidebar_swatch_panel)

	if thread_preview_tex != null:
		sidebar_swatch_tex = TextureRect.new()
		sidebar_swatch_tex.texture = thread_preview_tex
		sidebar_swatch_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sidebar_swatch_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		sidebar_swatch_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		sidebar_swatch_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sidebar_swatch_panel.add_child(sidebar_swatch_tex)

	sidebar_count_lbl = Label.new()
	sidebar_count_lbl.text = "0"
	sidebar_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sidebar_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sidebar_count_lbl.add_theme_font_size_override("font_size", 32)
	sidebar_count_lbl.add_theme_color_override("font_color", Color.WHITE)
	sidebar_count_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	sidebar_count_lbl.add_theme_constant_override("outline_size", 4)
	sidebar_swatch_panel.add_child(sidebar_count_lbl)

	# Simple percentage readout
	sidebar_pct_lbl = Label.new()
	sidebar_pct_lbl.text = "0%"
	sidebar_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sidebar_pct_lbl.add_theme_font_size_override("font_size", 32)
	sidebar_pct_lbl.add_theme_color_override("font_color", Color.WHITE)
	col.add_child(sidebar_pct_lbl)

	# Spacer
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)

	# Full-width larger background media play/pause button at bottom of right sidebar
	var media_btn := _make_button("⏯", Color("#446897"), Color.WHITE, 48, 16)
	media_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	media_btn.custom_minimum_size = Vector2(0, 96)
	media_btn.pressed.connect(func():
		if Engine.has_singleton("ApkInstaller"):
			Engine.get_singleton("ApkInstaller").call("toggleMediaPlayPause")
	)
	col.add_child(media_btn)

	# Keep hidden refs so existing helper calls remain safe
	stitch_title_lbl = Label.new()
	stitch_progress_lbl = Label.new()
	stitch_progress_bar = ProgressBar.new()
	mode_stitch_btn = _make_button("✎", Color("#FFF8D6"), Color("#1F2A3A"), 36, 8)
	mode_pan_btn = _make_button("Pan", UI_BG, UI_TEXT, 22, 8)
	mode_erase_btn = _make_button("Erase", UI_BG, UI_TEXT, 22, 8)
	preview_btn = _make_button("👁", UI_BG, UI_TEXT, 22, 8)

	# Transparent tap-outside backdrop to close color picker while keeping current color
	palette_backdrop = Control.new()
	palette_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	palette_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	palette_backdrop.visible = false
	palette_backdrop.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			palette_drawer.visible = false
			palette_backdrop.visible = false
	)
	add_child(palette_backdrop)

	# Right-docked Color Picker Drawer (double width = 620px when open, hides back to 310px sidebar when closed)
	palette_drawer = PanelContainer.new()
	palette_drawer.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	palette_drawer.offset_left = -620
	palette_drawer.offset_right = 0
	palette_drawer.add_theme_stylebox_override("panel", _make_stylebox(Color("#1E3350"), 0, Color("#FFFFFF"), 3))
	palette_drawer.visible = false
	add_child(palette_drawer)

	var d_scroll := ScrollContainer.new()
	d_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	d_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	palette_drawer.add_child(d_scroll)

	var d_pad := MarginContainer.new()
	d_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_pad.add_theme_constant_override("margin_left", 10)
	d_pad.add_theme_constant_override("margin_right", 10)
	d_pad.add_theme_constant_override("margin_top", 12)
	d_pad.add_theme_constant_override("margin_bottom", 12)
	d_scroll.add_child(d_pad)

	var d_vbox := VBoxContainer.new()
	d_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	d_pad.add_child(d_vbox)

	palette_grid = GridContainer.new()
	palette_grid.columns = 4
	palette_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	palette_grid.add_theme_constant_override("h_separation", 6)
	palette_grid.add_theme_constant_override("v_separation", 6)
	d_vbox.add_child(palette_grid)
	palette_bar = HBoxContainer.new() # unused compatibility stub

func _update_zoom_preset_buttons(active_preset: String) -> void:
	for zp in zoom_preset_btns.keys():
		var b: Button = zoom_preset_btns[zp]
		var is_a: bool = (zp == active_preset)
		b.add_theme_stylebox_override("normal", _make_stylebox(Color("#446897"), 8, Color("#F2D649") if is_a else Color("#7FA0C8"), 5 if is_a else 2))
		b.add_theme_color_override("font_color", Color("#FFF8D6") if is_a else Color.WHITE)

func _open_pattern(p: Dictionary) -> void:
	current_pattern = p
	stitch_title_lbl.text = String(p.get("title", "Pattern"))
	var save := SaveManager.load_progress(String(p.get("id", "")))
	var saved_arr: Array = save.get("stitched", [])
	var saved_order: Array = save.get("stitch_order", [])
	if sidebar_thumb:
		sidebar_thumb.setup(p, saved_arr)
	session_seconds = 0.0
	is_stitch_timer_active = true
	_build_palette_bar(p.get("palette", []))
	canvas.load_pattern(p, saved_arr, saved_order)
	_set_tool_mode("stitch")
	_update_zoom_preset_buttons("0x")
	_show_view("stitch")
	var total_st := int(p.get("total_stitches", 0))
	var done_st := int(save.get("stitched_count", 0))
	if total_st > 0 and done_st >= total_st:
		canvas.call_deferred("start_completion_replay")

func _build_palette_bar(pal: Array) -> void:
	for c in palette_grid.get_children():
		c.queue_free()
	palette_buttons.clear()

	for entry in pal:
		var cid := int(entry["id"])
		var raw_col := Color(String(entry["hex"]))
		var col := Color.from_hsv(raw_col.h, minf(1.0, raw_col.s * 1.18), minf(1.0, raw_col.v * 1.14), 1.0)
		var sym := String(entry["symbol"])
		var text_col := Color("#FFFFFF")

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(66, 96)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.clip_contents = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = sym + "\n0"
		btn.add_theme_font_size_override("font_size", 22)
		btn.add_theme_color_override("font_color", text_col)
		btn.add_theme_color_override("font_hover_color", text_col)
		btn.add_theme_color_override("font_pressed_color", text_col)
		btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		btn.add_theme_constant_override("outline_size", 5)

		if thread_preview_tex != null:
			var tr := TextureRect.new()
			tr.texture = thread_preview_tex
			tr.modulate = col
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(tr)

		var lbl := Label.new()
		lbl.text = sym + "\n0"
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 30)
		lbl.add_theme_color_override("font_color", text_col)
		lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		lbl.add_theme_constant_override("outline_size", 7)
		btn.add_child(lbl)
		btn.text = ""
		btn.button_down.connect(func():
			picker_holding_cid = cid
			picker_hold_time = 0.0
			picker_long_fired = false
		)
		btn.button_up.connect(func():
			var was_long := picker_long_fired
			picker_holding_cid = -1
			picker_long_fired = false
			if not was_long:
				canvas.selected_color_id = cid
				canvas.tool_mode = "stitch"
				if palette_drawer:
					palette_drawer.visible = false
				if palette_backdrop:
					palette_backdrop.visible = false
				_update_tool_buttons()
				_update_palette_selection()
				_refresh_sidebar_swatch(cid)
				canvas.queue_redraw()
		)
		palette_grid.add_child(btn)
		palette_buttons[cid] = {"btn": btn, "lbl": lbl, "col": col, "sym": sym, "text_col": text_col}
	_update_palette_selection()

func _refresh_sidebar_swatch(cid: int) -> void:
	if not palette_buttons.has(cid):
		return
	var info: Dictionary = palette_buttons[cid]
	var btn: Button = info["btn"]
	if sidebar_sym_lbl:
		sidebar_sym_lbl.text = String(info["sym"])
	if sidebar_swatch_panel:
		sidebar_swatch_panel.add_theme_stylebox_override("panel", _make_stylebox(info["col"], 4))
	if sidebar_swatch_tex:
		sidebar_swatch_tex.modulate = info["col"]
	if sidebar_count_lbl:
		if info.has("lbl") and info["lbl"] != null:
			var l_lines := String(info["lbl"].text).split("\n")
			if l_lines.size() >= 2:
				sidebar_count_lbl.text = l_lines[1]
		else:
			var lines := btn.text.split("\n")
			if lines.size() >= 2:
				sidebar_count_lbl.text = lines[1]

func _update_palette_selection() -> void:
	for cid in palette_buttons.keys():
		var info: Dictionary = palette_buttons[cid]
		var btn: Button = info["btn"]
		var is_sel: bool = (cid == canvas.selected_color_id)
		var border_col := Color("#F2D649") if is_sel else Color(1, 1, 1, 0.45)
		var bw := 6 if is_sel else 2
		btn.add_theme_stylebox_override("normal", _make_stylebox(Color.TRANSPARENT, 14, border_col, bw))
		btn.add_theme_stylebox_override("hover", _make_stylebox(Color(1, 1, 1, 0.12), 14, Color("#F2D649"), 6))
		btn.add_theme_stylebox_override("pressed", _make_stylebox(Color(0, 0, 0, 0.15), 14, Color("#F2D649"), 6))

func _set_tool_mode(mode: String) -> void:
	canvas.tool_mode = mode
	_update_tool_buttons()

func _update_tool_buttons() -> void:
	var active_sb := _make_stylebox(UI_ACCENT, 12, UI_ACCENT_DARK, 2)
	var idle_sb := _make_stylebox(UI_BG, 12, UI_BORDER, 2)
	mode_stitch_btn.add_theme_stylebox_override("normal", active_sb if canvas.tool_mode == "stitch" else idle_sb)
	mode_stitch_btn.add_theme_color_override("font_color", Color.WHITE if canvas.tool_mode == "stitch" else UI_TEXT)
	mode_pan_btn.add_theme_stylebox_override("normal", active_sb if canvas.tool_mode == "pan" else idle_sb)
	mode_pan_btn.add_theme_color_override("font_color", Color.WHITE if canvas.tool_mode == "pan" else UI_TEXT)
	mode_erase_btn.add_theme_stylebox_override("normal", active_sb if canvas.tool_mode == "erase" else idle_sb)
	mode_erase_btn.add_theme_color_override("font_color", Color.WHITE if canvas.tool_mode == "erase" else UI_TEXT)
	preview_btn.add_theme_stylebox_override("normal", active_sb if canvas.preview_mode else idle_sb)
	preview_btn.add_theme_color_override("font_color", Color.WHITE if canvas.preview_mode else UI_TEXT)

func _on_stitch_changed(stitched_count: int, total: int, counts: Dictionary) -> void:
	if canvas.is_dragging_stitch and canvas.tool_mode == "stitch":
		_play_stitch_sfx()
	var pct := 0
	if total > 0:
		pct = int(round(100.0 * float(stitched_count) / float(total)))
	stitch_progress_lbl.text = "%d / %d (%d%%)" % [stitched_count, total, pct]
	stitch_progress_bar.value = pct
	if sidebar_pct_lbl:
		sidebar_pct_lbl.text = "%d%%" % pct
	if sidebar_thumb and not current_pattern.is_empty():
		sidebar_thumb.setup(current_pattern, canvas.stitched_grid)
	var next_available := -1
	for cid in counts.keys():
		if palette_buttons.has(cid):
			var info: Dictionary = palette_buttons[cid]
			var rem := maxi(0, int(counts[cid]["total"]) - int(counts[cid]["done"]))
			var is_done := (rem == 0)
			info["btn"].visible = true
			info["btn"].disabled = is_done
			info["btn"].modulate = Color(0.22, 0.22, 0.22, 0.78) if is_done else Color.WHITE
			if rem > 0 and next_available < 0:
				next_available = int(cid)
			var txt := "%s\n%s" % [String(info["sym"]), "✓" if is_done else str(rem)]
			if info.has("lbl") and info["lbl"] != null:
				info["lbl"].text = txt
			else:
				info["btn"].text = txt
	# If the active color just reached 0, auto-select the next remaining color
	var selection_changed := false
	if counts.has(canvas.selected_color_id):
		var cur_rem := maxi(0, int(counts[canvas.selected_color_id]["total"]) - int(counts[canvas.selected_color_id]["done"]))
		if cur_rem == 0 and next_available >= 0:
			canvas.selected_color_id = next_available
			selection_changed = true
			canvas.queue_redraw()
	if counts.has(canvas.selected_color_id) and palette_buttons.has(canvas.selected_color_id):
		var sel_id := canvas.selected_color_id
		var sel_info: Dictionary = palette_buttons[sel_id]
		var sel_rem := maxi(0, int(counts[sel_id]["total"]) - int(counts[sel_id]["done"]))
		if sidebar_sym_lbl:
			sidebar_sym_lbl.text = String(sel_info["sym"])
		if sidebar_count_lbl:
			sidebar_count_lbl.text = "✓" if sel_rem == 0 else str(sel_rem)
		if selection_changed and sidebar_swatch_panel:
			sidebar_swatch_panel.add_theme_stylebox_override("panel", _make_stylebox(sel_info["col"], 4))
		if selection_changed and sidebar_swatch_tex:
			sidebar_swatch_tex.modulate = sel_info["col"]
	if selection_changed:
		_update_palette_selection()

func _on_color_auto_picked(cid: int) -> void:
	_update_palette_selection()
	_refresh_sidebar_swatch(cid)

func _on_pattern_completed() -> void:
	_update_tool_buttons()
	canvas.start_completion_replay()

func _on_replay_finished() -> void:
	# Stay in full-art admire mode until the user taps once on the canvas
	pass

func _on_finished_art_tapped() -> void:
	complete_overlay.visible = true

# ---------------------------------------------------------------------------
# CUSTOM PATTERN CREATOR (16x16)
# ---------------------------------------------------------------------------
func _build_creator_view() -> void:
	creator_view = VBoxContainer.new()
	creator_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	creator_view.add_theme_constant_override("separation", 16)
	add_child(creator_view)

	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _make_stylebox(UI_CARD, 0, UI_BORDER, 2))
	creator_view.add_child(header)

	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 20)
	hm.add_theme_constant_override("margin_right", 20)
	hm.add_theme_constant_override("margin_top", 22)
	hm.add_theme_constant_override("margin_bottom", 18)
	header.add_child(hm)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 14)
	hm.add_child(hrow)

	var back_btn := _make_button("←", UI_BG, UI_TEXT, 36, 14)
	back_btn.custom_minimum_size = Vector2(76, 68)
	back_btn.pressed.connect(func(): _show_view("gallery"))
	hrow.add_child(back_btn)

	creator_name_edit = LineEdit.new()
	creator_name_edit.placeholder_text = "My Pattern Name"
	creator_name_edit.text = "My Creation"
	creator_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creator_name_edit.add_theme_font_size_override("font_size", 30)
	creator_name_edit.add_theme_color_override("font_color", UI_TEXT)
	creator_name_edit.add_theme_stylebox_override("normal", _make_stylebox(UI_BG, 12, UI_BORDER, 2))
	hrow.add_child(creator_name_edit)

	var save_btn := _make_button("Save", UI_ACCENT, Color.WHITE, 28, 14)
	save_btn.custom_minimum_size = Vector2(120, 68)
	save_btn.pressed.connect(_save_custom_pattern)
	hrow.add_child(save_btn)

	# 16x16 Drawing Grid
	var grid_center := CenterContainer.new()
	grid_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	creator_view.add_child(grid_center)

	var grid_frame := PanelContainer.new()
	grid_frame.add_theme_stylebox_override("panel", _make_stylebox(UI_CARD, 16, UI_BORDER, 2))
	grid_center.add_child(grid_frame)

	var gpad := MarginContainer.new()
	gpad.add_theme_constant_override("margin_left", 14)
	gpad.add_theme_constant_override("margin_right", 14)
	gpad.add_theme_constant_override("margin_top", 14)
	gpad.add_theme_constant_override("margin_bottom", 14)
	grid_frame.add_child(gpad)

	var grid := GridContainer.new()
	grid.columns = 16
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	gpad.add_child(grid)

	creator_grid_data.resize(256)
	creator_grid_data.fill(-1)
	creator_cells.clear()
	for i in range(256):
		var cell := Button.new()
		cell.custom_minimum_size = Vector2(54, 54)
		cell.focus_mode = Control.FOCUS_NONE
		cell.add_theme_stylebox_override("normal", _make_stylebox(Color("#F6EFE2"), 4, UI_BORDER, 1))
		cell.pressed.connect(func():
			if creator_eraser:
				creator_grid_data[i] = -1
			else:
				creator_grid_data[i] = creator_color_idx
			_update_creator_cell(i)
		)
		grid.add_child(cell)
		creator_cells.append(cell)

	# Creator tools + DMC palette
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_theme_constant_override("separation", 16)
	creator_view.add_child(tools)

	var erase_btn := _make_button("Eraser", UI_BG, UI_TEXT, 26, 12)
	erase_btn.custom_minimum_size = Vector2(160, 62)
	erase_btn.pressed.connect(func():
		creator_eraser = not creator_eraser
		erase_btn.add_theme_stylebox_override("normal", _make_stylebox(UI_ACCENT if creator_eraser else UI_BG, 12, UI_BORDER, 2))
		erase_btn.add_theme_color_override("font_color", Color.WHITE if creator_eraser else UI_TEXT)
	)
	tools.add_child(erase_btn)

	var clear_btn := _make_button("Clear All", UI_BG, UI_TEXT, 26, 12)
	clear_btn.custom_minimum_size = Vector2(160, 62)
	clear_btn.pressed.connect(func():
		creator_grid_data.fill(-1)
		for i in range(256):
			_update_creator_cell(i)
	)
	tools.add_child(clear_btn)

	var pal_scroll := ScrollContainer.new()
	pal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pal_scroll.custom_minimum_size = Vector2(0, 120)
	creator_view.add_child(pal_scroll)

	var pal_margin := MarginContainer.new()
	pal_margin.add_theme_constant_override("margin_left", 20)
	pal_margin.add_theme_constant_override("margin_right", 20)
	pal_margin.add_theme_constant_override("margin_bottom", 24)
	pal_scroll.add_child(pal_margin)

	var pal_row := HBoxContainer.new()
	pal_row.add_theme_constant_override("separation", 12)
	pal_margin.add_child(pal_row)

	creator_palette_btns.clear()
	for i in range(PatternLibrary.DMC_PALETTE.size()):
		var entry: Dictionary = PatternLibrary.DMC_PALETTE[i]
		var col := Color(String(entry["hex"]))
		var b := Button.new()
		b.custom_minimum_size = Vector2(78, 78)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", _make_stylebox(col, 18, UI_ACCENT if i == creator_color_idx else UI_BORDER, 5 if i == creator_color_idx else 2))
		b.pressed.connect(func():
			creator_eraser = false
			creator_color_idx = i
			_refresh_creator_palette_selection()
		)
		pal_row.add_child(b)
		creator_palette_btns.append(b)

func _open_creator() -> void:
	_show_view("creator")

func _update_creator_cell(i: int) -> void:
	var cell: Button = creator_cells[i]
	var ci := int(creator_grid_data[i])
	if ci < 0:
		cell.add_theme_stylebox_override("normal", _make_stylebox(Color("#F6EFE2"), 4, UI_BORDER, 1))
	else:
		var col := Color(String(PatternLibrary.DMC_PALETTE[ci]["hex"]))
		cell.add_theme_stylebox_override("normal", _make_stylebox(col, 4, col.darkened(0.25), 1))

func _refresh_creator_palette_selection() -> void:
	for i in range(creator_palette_btns.size()):
		var col := Color(String(PatternLibrary.DMC_PALETTE[i]["hex"]))
		var b: Button = creator_palette_btns[i]
		var is_sel := (i == creator_color_idx)
		b.add_theme_stylebox_override("normal", _make_stylebox(col, 18, UI_ACCENT if is_sel else UI_BORDER, 5 if is_sel else 2))

func _save_custom_pattern() -> void:
	var used_map: Dictionary = {}
	var palette: Array = []
	var grid: Array = []
	var total := 0
	var next_id := 1
	for ci in creator_grid_data:
		var v := int(ci)
		if v < 0:
			grid.append(0)
			continue
		if not used_map.has(v):
			var dmc: Dictionary = PatternLibrary.DMC_PALETTE[v]
			var sym := PatternLibrary.SYMBOLS.substr((next_id - 1) % PatternLibrary.SYMBOLS.length(), 1)
			palette.append({
				"id": next_id,
				"symbol": sym,
				"hex": dmc["hex"],
				"name": dmc["name"],
				"code": dmc["code"],
			})
			used_map[v] = next_id
			next_id += 1
		grid.append(int(used_map[v]))
		total += 1
	if total == 0:
		return
	var title := creator_name_edit.text.strip_edges()
	if title.is_empty():
		title = "My Pattern"
	var p := {
		"id": "custom_" + str(int(Time.get_unix_time_from_system())),
		"title": title,
		"category": "Custom",
		"difficulty": "Custom",
		"width": 16,
		"height": 16,
		"palette": palette,
		"grid": grid,
		"total_stitches": total,
		"is_custom": true,
	}
	var custom := SaveManager.load_custom_patterns()
	custom.append(p)
	SaveManager.save_custom_patterns(custom)
	_show_view("gallery")

# ---------------------------------------------------------------------------
# SETTINGS OVERLAY
# ---------------------------------------------------------------------------
func _build_settings_overlay() -> void:
	settings_overlay = ColorRect.new()
	settings_overlay.color = Color(0, 0, 0, 0.45)
	settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_overlay.visible = false
	add_child(settings_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override("panel", _make_stylebox(UI_CARD, 28, UI_BORDER, 2))
	center.add_child(panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 36)
	pad.add_theme_constant_override("margin_right", 36)
	pad.add_theme_constant_override("margin_top", 32)
	pad.add_theme_constant_override("margin_bottom", 32)
	panel.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	pad.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "Settings"
	hdr.add_theme_font_size_override("font_size", 42)
	hdr.add_theme_color_override("font_color", UI_TEXT)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hdr)

	for item in [
		["sound", "Stitch Sound Effects"],
		["haptics", "Haptic Feedback"],
		["auto_highlight", "Highlight Selected Symbol"],
		["wrong_color_lock", "Prevent Wrong-Color Stitches"],
		["show_grid", "Show Aida Grid Lines"],
	]:
		var key: String = item[0]
		var lbl: String = item[1]
		var cb := CheckButton.new()
		cb.text = lbl
		cb.button_pressed = bool(SaveManager.settings.get(key, true))
		cb.add_theme_font_size_override("font_size", 28)
		cb.add_theme_color_override("font_color", UI_TEXT)
		cb.toggled.connect(func(v: bool):
			SaveManager.settings[key] = v
			SaveManager.save_settings()
			if canvas:
				canvas.queue_redraw()
		)
		vbox.add_child(cb)

	var theme_lbl := Label.new()
	theme_lbl.text = "Aida Fabric Color"
	theme_lbl.add_theme_font_size_override("font_size", 28)
	theme_lbl.add_theme_color_override("font_color", UI_TEXT)
	vbox.add_child(theme_lbl)

	var theme_row := HBoxContainer.new()
	theme_row.add_theme_constant_override("separation", 12)
	vbox.add_child(theme_row)

	for t in [["cream", "Cream"], ["white", "White"], ["linen", "Linen"], ["dark", "Dark"]]:
		var tk: String = t[0]
		var tl: String = t[1]
		var tb := _make_button(tl, UI_BG, UI_TEXT, 24, 12)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 64)
		tb.pressed.connect(func():
			SaveManager.settings["fabric_theme"] = tk
			SaveManager.save_settings()
			if canvas:
				canvas.queue_redraw()
		)
		theme_row.add_child(tb)

	var close_btn := _make_button("Done", UI_ACCENT, Color.WHITE, 30, 16)
	close_btn.custom_minimum_size = Vector2(0, 76)
	close_btn.pressed.connect(func(): settings_overlay.visible = false)
	vbox.add_child(close_btn)

# ---------------------------------------------------------------------------
# COMPLETION OVERLAY
# ---------------------------------------------------------------------------
func _build_complete_overlay() -> void:
	complete_overlay = ColorRect.new()
	complete_overlay.color = Color(0, 0, 0, 0.5)
	complete_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	complete_overlay.visible = false
	add_child(complete_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	complete_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	panel.add_theme_stylebox_override("panel", _make_stylebox(UI_CARD, 28, UI_ACCENT, 4))
	center.add_child(panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 36)
	pad.add_theme_constant_override("margin_right", 36)
	pad.add_theme_constant_override("margin_top", 38)
	pad.add_theme_constant_override("margin_bottom", 36)
	panel.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	pad.add_child(vbox)

	var title := Label.new()
	title.text = "Pattern Complete!"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", UI_ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = "Beautiful embroidery! Every stitch is finished."
	desc.add_theme_font_size_override("font_size", 28)
	desc.add_theme_color_override("font_color", UI_TEXT)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(desc)

	var replay_btn := _make_button("Replay Timelapse", UI_BG, UI_TEXT, 28, 14)
	replay_btn.custom_minimum_size = Vector2(0, 72)
	replay_btn.pressed.connect(func():
		complete_overlay.visible = false
		canvas.start_completion_replay()
	)
	vbox.add_child(replay_btn)

	var preview_done := _make_button("View Finished Art", UI_BG, UI_TEXT, 28, 14)
	preview_done.custom_minimum_size = Vector2(0, 72)
	preview_done.pressed.connect(func():
		complete_overlay.visible = false
		canvas.preview_mode = true
		canvas.queue_redraw()
		_update_tool_buttons()
	)
	vbox.add_child(preview_done)

	var reset_btn := _make_button("Stitch Again (Reset)", UI_BG, UI_TEXT, 26, 14)
	reset_btn.custom_minimum_size = Vector2(0, 68)
	reset_btn.pressed.connect(func():
		complete_overlay.visible = false
		canvas.reset_progress()
	)
	vbox.add_child(reset_btn)

	var gallery_btn := _make_button("Back to Gallery", UI_ACCENT, Color.WHITE, 30, 14)
	gallery_btn.custom_minimum_size = Vector2(0, 76)
	gallery_btn.pressed.connect(func(): _show_view("gallery"))
	vbox.add_child(gallery_btn)

# ---------------------------------------------------------------------------
# PHOTO PICKER, TWO-FINGER CROP & DMC CONVERTER
# ---------------------------------------------------------------------------
func _build_file_dialog() -> void:
	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.use_native_dialog = true
	file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Image Files"])
	var pics_dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if not pics_dir.is_empty():
		file_dialog.current_dir = pics_dir
	file_dialog.file_selected.connect(_on_photo_selected)
	add_child(file_dialog)

func _open_photo_picker() -> void:
	if file_dialog:
		if OS.has_feature("android"):
			OS.request_permissions()
		file_dialog.popup_centered_ratio(0.92)

func _load_image_safe(path: String) -> Image:
	var img := Image.new()
	var err := img.load(path)
	if err == OK and not img.is_empty():
		return img
	# Fallback: read raw bytes via FileAccess (works better with some Android URIs/paths)
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() > 16:
		if img.load_jpg_from_buffer(bytes) == OK and not img.is_empty():
			return img
		if img.load_png_from_buffer(bytes) == OK and not img.is_empty():
			return img
		if img.load_webp_from_buffer(bytes) == OK and not img.is_empty():
			return img
	return null

func _on_photo_selected(path: String) -> void:
	var img := _load_image_safe(path)
	if img == null or img.is_empty():
		var dlg := AcceptDialog.new()
		dlg.title = "Could Not Load Photo"
		dlg.dialog_text = "Failed to load image from:\n" + path
		add_child(dlg)
		dlg.popup_centered()
		return
	crop_name_edit.text = path.get_file().get_basename()
	_show_view("crop")
	photo_cropper.call_deferred("set_image", img)

func _build_crop_view() -> void:
	crop_view = VBoxContainer.new()
	crop_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	crop_view.add_theme_constant_override("separation", 0)
	add_child(crop_view)

	# Header
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _make_stylebox(UI_CARD, 0, UI_BORDER, 2))
	crop_view.add_child(header)

	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 18)
	hm.add_theme_constant_override("margin_right", 18)
	hm.add_theme_constant_override("margin_top", 20)
	hm.add_theme_constant_override("margin_bottom", 16)
	header.add_child(hm)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 12)
	hm.add_child(hrow)

	var back_btn := _make_button("←", UI_BG, UI_TEXT, 36, 14)
	back_btn.custom_minimum_size = Vector2(76, 68)
	back_btn.pressed.connect(func(): _show_view("gallery"))
	hrow.add_child(back_btn)

	crop_name_edit = LineEdit.new()
	crop_name_edit.placeholder_text = "Photo Pattern"
	crop_name_edit.text = "Photo Pattern"
	crop_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crop_name_edit.add_theme_font_size_override("font_size", 28)
	crop_name_edit.add_theme_color_override("font_color", UI_TEXT)
	crop_name_edit.add_theme_stylebox_override("normal", _make_stylebox(UI_BG, 12, UI_BORDER, 2))
	hrow.add_child(crop_name_edit)

	# Cropper canvas
	photo_cropper = PhotoCropper.new()
	photo_cropper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	photo_cropper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crop_view.add_child(photo_cropper)

	# Controls panel
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_stylebox(UI_CARD, 0, UI_BORDER, 2))
	crop_view.add_child(panel)

	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 24)
	pm.add_theme_constant_override("margin_right", 24)
	pm.add_theme_constant_override("margin_top", 18)
	pm.add_theme_constant_override("margin_bottom", 26)
	panel.add_child(pm)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	pm.add_child(pv)

	var hint := Label.new()
	hint.text = "Pinch with two fingers to zoom & pan to crop"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", UI_MUTED)
	pv.add_child(hint)

	var size_scroll := ScrollContainer.new()
	size_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_scroll.custom_minimum_size = Vector2(0, 80)
	pv.add_child(size_scroll)

	var size_row := HBoxContainer.new()
	size_row.add_theme_constant_override("separation", 8)
	size_scroll.add_child(size_row)

	crop_size_btns.clear()
	for preset in PatternLibrary.SIZE_PRESETS:
		var pw := int(preset["w"])
		var ph := int(preset["h"])
		var is_cur: bool = (pw == crop_grid_w and ph == crop_grid_h)
		var btn := _make_button(String(preset["label"]), UI_ACCENT if is_cur else UI_BG, Color.WHITE if is_cur else UI_TEXT, 18, 12)
		btn.custom_minimum_size = Vector2(142, 72)
		btn.pressed.connect(func():
			crop_grid_w = pw
			crop_grid_h = ph
			_refresh_crop_option_buttons()
		)
		size_row.add_child(btn)
		crop_size_btns.append({"w": pw, "h": ph, "btn": btn})

	var col_row := HBoxContainer.new()
	col_row.add_theme_constant_override("separation", 10)
	pv.add_child(col_row)

	var col_lbl := Label.new()
	col_lbl.text = "Colors:"
	col_lbl.custom_minimum_size = Vector2(90, 0)
	col_lbl.add_theme_font_size_override("font_size", 24)
	col_lbl.add_theme_color_override("font_color", UI_TEXT)
	col_row.add_child(col_lbl)

	crop_color_btns.clear()
	for mc in [8, 12, 16]:
		var btn := _make_button(str(mc), UI_ACCENT if mc == crop_max_colors else UI_BG, Color.WHITE if mc == crop_max_colors else UI_TEXT, 24, 12)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 58)
		btn.pressed.connect(func():
			crop_max_colors = mc
			_refresh_crop_option_buttons()
		)
		col_row.add_child(btn)
		crop_color_btns.append({"val": mc, "btn": btn})

	var convert_btn := _make_button("Convert & Stitch", UI_ACCENT, Color.WHITE, 30, 16)
	convert_btn.custom_minimum_size = Vector2(0, 76)
	convert_btn.pressed.connect(_convert_cropped_photo)
	pv.add_child(convert_btn)

func _refresh_crop_option_buttons() -> void:
	for item in crop_size_btns:
		var is_sel: bool = (int(item["w"]) == crop_grid_w and int(item["h"]) == crop_grid_h)
		var btn: Button = item["btn"]
		btn.add_theme_stylebox_override("normal", _make_stylebox(UI_ACCENT if is_sel else UI_BG, 12, UI_BORDER, 2))
		btn.add_theme_color_override("font_color", Color.WHITE if is_sel else UI_TEXT)
	for item in crop_color_btns:
		var is_sel: bool = int(item["val"]) == crop_max_colors
		var btn: Button = item["btn"]
		btn.add_theme_stylebox_override("normal", _make_stylebox(UI_ACCENT if is_sel else UI_BG, 12, UI_BORDER, 2))
		btn.add_theme_color_override("font_color", Color.WHITE if is_sel else UI_TEXT)

func _nearest_dmc_index(c: Color, allowed_indices: Array) -> int:
	var best_idx := int(allowed_indices[0])
	var best_dist := 999.0
	for i in allowed_indices:
		var dmc_c := Color(String(PatternLibrary.DMC_PALETTE[int(i)]["hex"]))
		var dr := c.r - dmc_c.r
		var dg := c.g - dmc_c.g
		var db := c.b - dmc_c.b
		var d := dr * dr * 0.299 + dg * dg * 0.587 + db * db * 0.114
		if d < best_dist:
			best_dist = d
			best_idx = int(i)
	return best_idx

func _convert_cropped_photo() -> void:
	var cropped := photo_cropper.get_cropped_image(maxi(crop_grid_w, crop_grid_h))
	if cropped == null:
		return
	cropped.resize(crop_grid_w, crop_grid_h, Image.INTERPOLATE_BILINEAR)

	# First pass: count nearest DMC color across all 20 colors
	var all_idx: Array = []
	for i in range(PatternLibrary.DMC_PALETTE.size()):
		all_idx.append(i)
	var freq: Dictionary = {}
	for y in range(crop_grid_h):
		for x in range(crop_grid_w):
			var di := _nearest_dmc_index(cropped.get_pixel(x, y), all_idx)
			freq[di] = int(freq.get(di, 0)) + 1

	# Keep top N most frequent colors
	var ranked: Array = freq.keys()
	ranked.sort_custom(func(a, b): return int(freq[a]) > int(freq[b]))
	var kept: Array = ranked.slice(0, mini(crop_max_colors, ranked.size()))

	# Second pass: build palette & grid using only kept colors
	var dmc_to_id: Dictionary = {}
	var palette: Array = []
	var next_id := 1
	for di in kept:
		var entry: Dictionary = PatternLibrary.DMC_PALETTE[int(di)]
		var sym := PatternLibrary.SYMBOLS.substr((next_id - 1) % PatternLibrary.SYMBOLS.length(), 1)
		palette.append({
			"id": next_id,
			"symbol": sym,
			"hex": entry["hex"],
			"name": entry["name"],
			"code": entry["code"],
		})
		dmc_to_id[int(di)] = next_id
		next_id += 1

	var grid: Array = []
	for y in range(crop_grid_h):
		for x in range(crop_grid_w):
			var di := _nearest_dmc_index(cropped.get_pixel(x, y), kept)
			grid.append(int(dmc_to_id[di]))

	var title := crop_name_edit.text.strip_edges()
	if title.is_empty():
		title = "Photo Pattern"

	var p := {
		"id": "photo_" + str(int(Time.get_unix_time_from_system())),
		"title": title,
		"category": "Custom",
		"difficulty": "Photo",
		"width": crop_grid_w,
		"height": crop_grid_h,
		"palette": palette,
		"grid": grid,
		"total_stitches": crop_grid_w * crop_grid_h,
		"is_custom": true,
	}
	var custom := SaveManager.load_custom_patterns()
	custom.append(p)
	SaveManager.save_custom_patterns(custom)
	_open_pattern(p)
