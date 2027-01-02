class_name AutoUpdater
extends Node

const CURRENT_VERSION := "1.8.3"
const LATEST_API_URL := "https://api.github.com/repos/PhotoPaul/cross-stitch-world/releases/latest"
const UPDATE_APK_PATH := "user://updates/update.apk"

var check_req: HTTPRequest
var dl_req: HTTPRequest
var is_downloading: bool = false
var target_version: String = ""
var apk_download_url: String = ""

var overlay: ColorRect
var title_lbl: Label
var status_lbl: Label
var progress_bar: ProgressBar
var fallback_btn: Button
var cancel_btn: Button

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://updates")
	check_req = HTTPRequest.new()
	check_req.timeout = 12.0
	check_req.request_completed.connect(_on_check_completed)
	add_child(check_req)

	dl_req = HTTPRequest.new()
	dl_req.download_file = UPDATE_APK_PATH
	dl_req.timeout = 120.0
	dl_req.request_completed.connect(_on_download_completed)
	add_child(dl_req)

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
	vbox.add_theme_constant_override("separation", 16)
	pad.add_child(vbox)

	title_lbl = Label.new()
	title_lbl.text = "Updating Cross-Stitch World"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 34)
	title_lbl.add_theme_color_override("font_color", Color("#2E241C"))
	vbox.add_child(title_lbl)

	status_lbl = Label.new()
	status_lbl.text = "Downloading update... 0%"
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_lbl.add_theme_font_size_override("font_size", 26)
	status_lbl.add_theme_color_override("font_color", Color("#5B4E42"))
	vbox.add_child(status_lbl)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0
	progress_bar.max_value = 100
	progress_bar.value = 0
	progress_bar.show_percentage = true
	progress_bar.custom_minimum_size = Vector2(0, 36)
	vbox.add_child(progress_bar)

	fallback_btn = Button.new()
	fallback_btn.text = "Open APK in Browser"
	fallback_btn.visible = false
	fallback_btn.custom_minimum_size = Vector2(0, 62)
	fallback_btn.add_theme_font_size_override("font_size", 26)
	fallback_btn.pressed.connect(func():
		if not apk_download_url.is_empty():
			OS.shell_open(apk_download_url)
	)
	vbox.add_child(fallback_btn)

	cancel_btn = Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(0, 62)
	cancel_btn.add_theme_font_size_override("font_size", 26)
	cancel_btn.pressed.connect(func():
		dl_req.cancel_request()
		is_downloading = false
		overlay.visible = false
	)
	vbox.add_child(cancel_btn)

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
	is_downloading = true
	overlay.visible = true
	fallback_btn.visible = false
	cancel_btn.text = "Cancel"
	title_lbl.text = "Updating to %s" % target_version
	status_lbl.text = "Downloading %s... 0%%" % target_version
	progress_bar.value = 0
	var headers := ["User-Agent: CrossStitchWorld-App"]
	dl_req.request(apk_download_url, headers)

func _process(_delta: float) -> void:
	if not is_downloading:
		return
	var body_size := dl_req.get_body_size()
	var dl_bytes := dl_req.get_downloaded_bytes()
	if body_size > 0:
		var pct := int(clampf(100.0 * float(dl_bytes) / float(body_size), 0.0, 100.0))
		progress_bar.value = pct
		status_lbl.text = "Downloading %s... %d%%" % [target_version, pct]
	elif dl_bytes > 0:
		var mb := float(dl_bytes) / (1024.0 * 1024.0)
		status_lbl.text = "Downloading %s... %.1f MB" % [target_version, mb]

func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	is_downloading = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		status_lbl.text = "Download failed (HTTP %d)." % response_code
		fallback_btn.visible = true
		cancel_btn.text = "Close"
		return
	progress_bar.value = 100
	var abs_path := ProjectSettings.globalize_path(UPDATE_APK_PATH)
	if Engine.has_singleton("ApkInstaller"):
		var err: String = str(Engine.get_singleton("ApkInstaller").call("installApk", abs_path))
		if err != "":
			status_lbl.text = "Install error: %s" % err
			fallback_btn.visible = true
		else:
			status_lbl.text = "Launching installer for %s..." % target_version
	else:
		status_lbl.text = "Downloaded %s. Tap below to open." % target_version
		fallback_btn.visible = true
	cancel_btn.text = "Close"
