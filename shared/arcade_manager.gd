extends Node

const HUB_SCENE := "res://hub/arcade_hub.tscn"
const CRT_SHADER := preload("res://shared/crt.gdshader")
const CRT_WEB_SHADER := preload("res://shared/crt_web.gdshader")
const SETTINGS_PATH := "user://arcade_settings.cfg"
const SAVE_PATH := "user://arcade_save.json"
const MAX_PROFILES := 3
const MAX_TOP_SCORES := 3

const DEFAULT_CONTROLS := {
	"Asteroids": [
		["ARROWS / D-PAD", "Left/Right to Rotate, Up to Thrust"],
		["Z  /  A", "Fire Laser"],
		["X  /  B", "Hyperspace Warp"],
	],
	"Pong": [
		["P1  (W / S)", "Move Left Paddle"],
		["P2  (UP / DOWN)", "Move Right Paddle"],
	],
}

var active_slot: int = -1
var active_initials: String = ""

var _save_data: Dictionary = {
	"profiles": [null, null, null],
	"leaderboards": {},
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
	_register_arcade_inputs()
	_load_settings()
	_load_save_data()
	_build_pause_menu()
	_build_crt_overlay()


# --- Universal NES-Style Input Map Registration ---

func _register_arcade_inputs() -> void:
	_bind_action("arcade_up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP])
	_bind_action("arcade_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN])
	_bind_action("arcade_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT])
	_bind_action("arcade_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT])
	_bind_action("arcade_a", [KEY_Z, KEY_SPACE, KEY_ENTER], [JOY_BUTTON_A])
	_bind_action("arcade_b", [KEY_X, KEY_SHIFT], [JOY_BUTTON_B])
	_bind_action("arcade_start", [KEY_ESCAPE], [JOY_BUTTON_START, JOY_BUTTON_BACK])


func _bind_action(action_name: String, keys: Array[Key], joy_buttons: Array[JoyButton]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)
	for b in joy_buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


# --- Profiles & Top-3 Cabinet Leaderboards (user://arcade_save.json) ---

func get_profiles() -> Array:
	return _save_data["profiles"]


func has_active_profile() -> bool:
	return active_slot >= 0 and active_initials != ""


func select_profile(slot_idx: int) -> void:
	var profiles: Array = _save_data["profiles"]
	if slot_idx < 0 or slot_idx >= MAX_PROFILES or profiles[slot_idx] == null:
		return
	active_slot = slot_idx
	active_initials = str(profiles[slot_idx].get("initials", "AAA"))


func set_profile(slot_idx: int, initials: String) -> void:
	if slot_idx < 0 or slot_idx >= MAX_PROFILES:
		return
	var clean := initials.strip_edges().to_upper().substr(0, 3)
	while clean.length() < 3:
		clean += "A"
	var existing_played: Array = []
	if _save_data["profiles"][slot_idx] is Dictionary:
		existing_played = _save_data["profiles"][slot_idx].get("played", [])
	_save_data["profiles"][slot_idx] = {
		"initials": clean,
		"played": existing_played,
	}
	active_slot = slot_idx
	active_initials = clean
	_write_save_data()


func mark_game_played(game_id: String) -> void:
	if game_id == "" or not has_active_profile():
		return
	var profile: Dictionary = _save_data["profiles"][active_slot]
	var played: Array = profile.get("played", [])
	if not played.has(game_id):
		played.append(game_id)
		profile["played"] = played
		_write_save_data()


func has_played_game(game_id: String) -> bool:
	if game_id == "" or not has_active_profile():
		return false
	var profile: Dictionary = _save_data["profiles"][active_slot]
	var played: Array = profile.get("played", [])
	return played.has(game_id)


func get_player_rank(game_id: String) -> int:
	if game_id == "" or not has_active_profile():
		return 0
	var top := get_top_scores(game_id)
	for i in top.size():
		if str(top[i].get("initials", "")) == active_initials:
			return i + 1
	return 0


func get_top_scores(game_id: String) -> Array:
	var boards: Dictionary = _save_data["leaderboards"]
	if not boards.has(game_id):
		return []
	return boards[game_id]


func get_best_score(game_id: String) -> int:
	var top := get_top_scores(game_id)
	if top.is_empty():
		return 0
	return int(top[0].get("score", 0))


func record_score(game_id: String, score: int) -> bool:
	if score <= 0:
		return false
	var tag := active_initials if active_initials != "" else "PLY"
	var boards: Dictionary = _save_data["leaderboards"]
	var list: Array = boards.get(game_id, []).duplicate(true)
	var entry := {"initials": tag, "score": score}
	list.append(entry)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("score", 0)) > int(b.get("score", 0))
	)
	if list.size() > MAX_TOP_SCORES:
		list.resize(MAX_TOP_SCORES)
	boards[game_id] = list
	_write_save_data()
	return list.has(entry)


func _load_save_data() -> void:
	_save_data = {"profiles": [null, null, null], "leaderboards": {}}
	if FileAccess.file_exists(SAVE_PATH):
		var raw := FileAccess.get_file_as_string(SAVE_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			if parsed.has("profiles") and parsed["profiles"] is Array:
				var p: Array = parsed["profiles"]
				while p.size() < MAX_PROFILES:
					p.append(null)
				_save_data["profiles"] = p.slice(0, MAX_PROFILES)
			if parsed.has("leaderboards") and parsed["leaderboards"] is Dictionary:
				_save_data["leaderboards"] = parsed["leaderboards"]
			return

	# One-time migration from legacy ConfigFile score if present
	var legacy_best := 0
	for legacy_path in ["user://arcade_scores.cfg", "user://asteroids_best.cfg"]:
		var cfg := ConfigFile.new()
		if cfg.load(legacy_path) == OK:
			if cfg.has_section_key("best_scores", "asteroids"):
				legacy_best = maxi(legacy_best, int(cfg.get_value("best_scores", "asteroids", 0)))
			if cfg.has_section_key("asteroids", "best_score"):
				legacy_best = maxi(legacy_best, int(cfg.get_value("asteroids", "best_score", 0)))
	if legacy_best > 0:
		_save_data["leaderboards"]["asteroids"] = [{"initials": "ARC", "score": legacy_best}]
		_write_save_data()


func _write_save_data() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_save_data, "\t"))
		f.close()


# --- Pause Menu Input Routing ---

func _input(event: InputEvent) -> void:
	var current := get_tree().current_scene
	if current == null or current.scene_file_path == HUB_SCENE:
		return

	if event.is_action_pressed("arcade_start"):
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

	if event.is_action_pressed("arcade_b"):
		get_viewport().set_input_as_handled()
		_resume_game()
	elif event.is_action_pressed("arcade_a"):
		get_viewport().set_input_as_handled()
		var focused := get_viewport().gui_get_focus_owner()
		if focused is BaseButton:
			focused.pressed.emit()
	elif event.is_action_pressed("arcade_up"):
		get_viewport().set_input_as_handled()
		_move_pause_focus(-1)
	elif event.is_action_pressed("arcade_down"):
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
		key_lbl.custom_minimum_size = Vector2(160, 0)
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
	mat.shader = CRT_WEB_SHADER if OS.has_feature("web") else CRT_SHADER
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
	panel.custom_minimum_size = Vector2(480, 0)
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
