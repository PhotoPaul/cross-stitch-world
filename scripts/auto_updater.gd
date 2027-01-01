class_name AutoUpdater
extends Node

const CURRENT_VERSION := "1.6.3"
const LATEST_API_URL := "https://api.github.com/repos/PhotoPaul/cross-stitch-world/releases/latest"

var check_req: HTTPRequest
var target_version: String = ""
var apk_download_url: String = ""

var overlay: ColorRect
var title_lbl: Label
var status_lbl: Label
var download_btn: Button
var close_btn: Button

func _ready() -> void:
	check_req = HTTPRequest.new()
	check_req.timeout = 12.0
	check_req.request_completed.connect(_on_check_completed)
	add_child(check_req)

	_build_overlay()

	var t := get_tree().create_timer(1.2)
	t.timeout.connect(_start_check)

func _build_overlay() -> void:
	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	get_parent().call_deferred("add_child", overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FFFFFF")
	sb.corner_radius_top_left = 22
	sb.corner_radius_top_right = 22
	sb.corner_radius_bottom_left = 22
	sb.corner_radius_bottom_right = 22
	sb.border_width_left = 3
	sb.border_width_top = 3
	sb.border_width_right = 3
	sb.border_width_bottom = 3
	sb.border_color = Color("#2F4C73")
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 32)
	pad.add_theme_constant_override("margin_right", 32)
	pad.add_theme_constant_override("margin_top", 28)
	pad.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	pad.add_child(vbox)

	title_lbl = Label.new()
	title_lbl.text = "Update Available"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 36)
	title_lbl.add_theme_color_override("font_color", Color("#2E241C"))
	vbox.add_child(title_lbl)

	status_lbl = Label.new()
	status_lbl.text = ""
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_lbl.add_theme_font_size_override("font_size", 26)
	status_lbl.add_theme_color_override("font_color", Color("#5B4E42"))
	vbox.add_child(status_lbl)

	download_btn = Button.new()
	download_btn.text = "Download Update"
	download_btn.custom_minimum_size = Vector2(0, 72)
	download_btn.add_theme_font_size_override("font_size", 28)
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color("#8BC53F")
	dsb.corner_radius_top_left = 14
	dsb.corner_radius_top_right = 14
	dsb.corner_radius_bottom_left = 14
	dsb.corner_radius_bottom_right = 14
	download_btn.add_theme_stylebox_override("normal", dsb)
	download_btn.add_theme_color_override("font_color", Color.WHITE)
	download_btn.pressed.connect(func():
		if not apk_download_url.is_empty():
			OS.shell_open(apk_download_url)
		overlay.visible = false
	)
	vbox.add_child(download_btn)

	close_btn = Button.new()
	close_btn.text = "Later"
	close_btn.custom_minimum_size = Vector2(0, 62)
	close_btn.add_theme_font_size_override("font_size", 26)
	close_btn.pressed.connect(func():
		overlay.visible = false
	)
	vbox.add_child(close_btn)

func _start_check() -> void:
	var headers := ["User-Agent: CrossStitchWorld-App"]
	check_req.request(LATEST_API_URL, headers)

func _parse_ver(v: String) -> Array:
	var clean := v.strip_edges().trim_prefix("v").trim_prefix("V")
	var parts := clean.split(".")
	var out: Array = [0, 0, 0]
	for i in range(mini(3, parts.size())):
		out[i] = int(parts[i])
	return out

func _is_newer(remote_v: String, local_v: String) -> bool:
	var r := _parse_ver(remote_v)
	var l := _parse_ver(local_v)
	for i in range(3):
		if int(r[i]) > int(l[i]):
			return true
		if int(r[i]) < int(l[i]):
			return false
	return false

func _on_check_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		return
	var json = JSON.parse_string(body.get_string_from_utf8())
	if typeof(json) != TYPE_DICTIONARY:
		return
	var tag := String(json.get("tag_name", ""))
	if not _is_newer(tag, CURRENT_VERSION):
		return
	var assets: Array = json.get("assets", [])
	apk_download_url = ""
	for a in assets:
		var url := String(a.get("browser_download_url", ""))
		if url.to_lower().ends_with(".apk"):
			apk_download_url = url
			break
	if apk_download_url.is_empty():
		return
	target_version = tag
	title_lbl.text = "Update %s Available" % target_version
	status_lbl.text = "Tap Download Update to open the latest APK in your browser (current: v%s)." % CURRENT_VERSION
	overlay.visible = true
