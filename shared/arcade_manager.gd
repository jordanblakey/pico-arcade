extends Node

const HUB_SCENE := "res://hub/arcade_hub.tscn"
const CRT_SHADER := preload("res://shared/crt.gdshader")
const SETTINGS_PATH := "user://arcade_settings.cfg"

const DEFAULT_CONTROLS := {
	"Asteroids": [
		["D-PAD / STICK", "Left/Right to Rotate, Up to Thrust"],
		["A  /  SPACE", "Fire Laser"],
		["B  /  SHIFT", "Hyperspace Warp"],
	],
	"Pong": [
		["P1  (W / S)", "Move Left Paddle"],
		["P2  (UP / DOWN)", "Move Right Paddle"],
	],
}

var _pause_layer: CanvasLayer
var _crt_layer: CanvasLayer
var _crt_enabled := true
var _title_label: Label
var _controls_box: VBoxContainer
var _resume_btn: Button
var _crt_btn: Button
var _hub_btn: Button
var _stick_dir := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()
	_build_pause_menu()
	_build_crt_overlay()


func _input(event: InputEvent) -> void:
	var current := get_tree().current_scene
	if current == null or current.scene_file_path == HUB_SCENE:
		return

	var toggle_pause := false
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		toggle_pause = true
	elif event is InputEventJoypadButton and event.pressed and (event.button_index == JOY_BUTTON_START or event.button_index == JOY_BUTTON_BACK):
		toggle_pause = true

	if toggle_pause:
		get_viewport().set_input_as_handled()
		if _pause_layer.visible:
			_resume_game()
		else:
			_open_pause_menu(current)
		return

	if not _pause_layer.visible:
		return

	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
		get_viewport().set_input_as_handled()
		var dir := -1 if event.axis_value < -0.55 else (1 if event.axis_value > 0.55 else 0)
		if dir != 0 and dir != _stick_dir:
			_move_pause_focus(dir)
		if absf(event.axis_value) < 0.3 or dir != 0:
			_stick_dir = dir
		return

	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				_resume_game()
			JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				var focused := get_viewport().gui_get_focus_owner()
				if focused is BaseButton:
					focused.pressed.emit()
			JOY_BUTTON_DPAD_UP:
				get_viewport().set_input_as_handled()
				_move_pause_focus(-1)
			JOY_BUTTON_DPAD_DOWN:
				get_viewport().set_input_as_handled()
				_move_pause_focus(1)


func _open_pause_menu(current_scene: Node) -> void:
	var game_name := current_scene.name
	_title_label.text = "PAUSED  -  %s" % game_name.to_upper()

	for child in _controls_box.get_children():
		child.queue_free()

	var rows: Array = []
	if current_scene.has_method("get_controls_help"):
		rows = current_scene.get_controls_help()
	elif DEFAULT_CONTROLS.has(game_name):
		rows = DEFAULT_CONTROLS[game_name]

	for row in rows:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 18)

		var key_lbl := Label.new()
		key_lbl.text = str(row[0])
		key_lbl.custom_minimum_size = Vector2(150, 0)
		key_lbl.add_theme_color_override("font_color", Color(0.22, 0.96, 1.0))
		key_lbl.add_theme_font_size_override("font_size", 15)

		var desc_lbl := Label.new()
		desc_lbl.text = str(row[1])
		desc_lbl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
		desc_lbl.add_theme_font_size_override("font_size", 15)

		hbox.add_child(key_lbl)
		hbox.add_child(desc_lbl)
		_controls_box.add_child(hbox)

	get_tree().paused = true
	_pause_layer.visible = true
	_resume_btn.grab_focus()


func _resume_game() -> void:
	_pause_layer.visible = false
	get_tree().paused = false


func _return_to_hub() -> void:
	_pause_layer.visible = false
	get_tree().paused = false
	get_tree().change_scene_to_file(HUB_SCENE)


func _move_pause_focus(dir: int) -> void:
	var buttons: Array[Button] = [_resume_btn, _crt_btn, _hub_btn]
	var focused := get_viewport().gui_get_focus_owner()
	var idx := buttons.find(focused)
	if idx == -1:
		buttons[0].grab_focus()
	else:
		buttons[(idx + dir + buttons.size()) % buttons.size()].grab_focus()


func _toggle_crt() -> void:
	_crt_enabled = not _crt_enabled
	_crt_layer.visible = _crt_enabled
	_crt_btn.text = "CRT Filter: %s" % ("ON" if _crt_enabled else "OFF")
	_save_settings()


func _build_crt_overlay() -> void:
	_crt_layer = CanvasLayer.new()
	_crt_layer.layer = 120
	_crt_layer.visible = _crt_enabled
	_crt_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_crt_layer)

	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CRT_SHADER
	rect.material = mat
	_crt_layer.add_child(rect)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_crt_enabled = bool(cfg.get_value("display", "crt_enabled", true))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "crt_enabled", _crt_enabled)
	cfg.save(SETTINGS_PATH)


func _build_pause_menu() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 100
	_pause_layer.visible = false
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.03, 0.08, 0.78)
	_pause_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.06, 0.12, 0.96)
	style.border_color = Color(0.22, 0.96, 1.0, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "PAUSED"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	vbox.add_child(_title_label)

	var controls_header := Label.new()
	controls_header.text = "CONTROLS"
	controls_header.add_theme_font_size_override("font_size", 13)
	controls_header.add_theme_color_override("font_color", Color(1.0, 0.42, 0.88, 0.95))
	vbox.add_child(controls_header)

	_controls_box = VBoxContainer.new()
	_controls_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_controls_box)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_resume_btn = Button.new()
	_resume_btn.text = "Resume"
	_resume_btn.custom_minimum_size = Vector2(0, 40)
	_resume_btn.pressed.connect(_resume_game)
	vbox.add_child(_resume_btn)

	_crt_btn = Button.new()
	_crt_btn.text = "CRT Filter: %s" % ("ON" if _crt_enabled else "OFF")
	_crt_btn.custom_minimum_size = Vector2(0, 40)
	_crt_btn.pressed.connect(_toggle_crt)
	vbox.add_child(_crt_btn)

	_hub_btn = Button.new()
	_hub_btn.text = "Return to Arcade Hub"
	_hub_btn.custom_minimum_size = Vector2(0, 40)
	_hub_btn.pressed.connect(_return_to_hub)
	vbox.add_child(_hub_btn)
