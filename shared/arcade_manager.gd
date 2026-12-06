extends Node

const HUB_SCENE := "res://hub/arcade_hub.tscn"
const P8 := preload("res://shared/pico8.gd")
const CRT_SHADER := preload("res://shared/crt.gdshader")
const CRT_WEB_SHADER := preload("res://shared/crt_web.gdshader")
const SAVE_PATH := "user://arcade_save.json"
const MAX_PROFILES := 3
const MAX_TOP_SCORES := 3
const SFX_STEPS := [100, 75, 50, 25, 0]

const DEFAULT_CONTROLS := {
	"Space Rocks": [
		["ARROWS / D-PAD", "Left/Right to Rotate, Up to Thrust"],
		["Z  /  A", "Fire Laser"],
		["X  /  B", "Hyperspace Warp"],
	],
	"Ping": [
		["P1  (W / S)", "Move Left Paddle"],
		["P2  (UP / DOWN)", "Move Right Paddle"],
	],
}

var active_slot: int = -1
var active_initials: String = ""

var _save_data: Dictionary = {
	"profiles": [null, null, null],
	"leaderboards": {},
	"settings": {"sfx_volume": 100},
}

var _pause_layer: CanvasLayer
var _pause_vp: SubViewport
var _pause_display: TextureRect
var _pause_panel: PanelContainer
var _gameover_panel: PanelContainer
var _go_score_lbl: Label
var _go_rank_row: HBoxContainer
var _go_medal_icon: Control
var _go_rank_lbl: Label
var _go_medal_color: Color = P8.YELLOW
var _go_retry_btn: Button
var _go_hub_btn: Button
var _go_retry_cb: Callable
var _crt_layer: CanvasLayer
var _title_label: Label
var _controls_box: VBoxContainer
var _resume_btn: Button
var _audio_btn: Button
var _debug_stage_btn: Button
var _hub_btn: Button
var _stick_dir := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_arcade_inputs()
	_load_save_data()
	_build_pause_menu()
	_apply_audio_settings()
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


func record_score(game_id: String, score: int) -> int:
	if score <= 0:
		return 0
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
	var idx := list.rfind(entry)
	return idx + 1 if idx >= 0 else 0


func _load_save_data() -> void:
	_save_data = {"profiles": [null, null, null], "leaderboards": {}, "settings": {"sfx_volume": 100}}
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
			if parsed.has("settings") and parsed["settings"] is Dictionary:
				_save_data["settings"] = parsed["settings"]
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


# --- Pause & Game Over Modal Routing ---

func show_game_over(score: int, best: int, rank: int, on_retry: Callable) -> void:
	_go_score_lbl.text = "SCORE %06d  HI %06d" % [score, best]
	if rank >= 1 and rank <= 3:
		match rank:
			1:
				_go_medal_color = P8.YELLOW
				_go_rank_lbl.text = "NEW #1 HIGH SCORE!"
				_go_rank_lbl.add_theme_color_override("font_color", P8.YELLOW)
			2:
				_go_medal_color = P8.LIGHT_GRAY
				_go_rank_lbl.text = "NEW #2 SCORE!"
				_go_rank_lbl.add_theme_color_override("font_color", P8.WHITE)
			3:
				_go_medal_color = P8.ORANGE
				_go_rank_lbl.text = "NEW #3 SCORE!"
				_go_rank_lbl.add_theme_color_override("font_color", P8.ORANGE)
		_go_rank_row.visible = true
		_go_medal_icon.queue_redraw()
	else:
		_go_rank_row.visible = false
	_go_retry_cb = on_retry
	_pause_panel.visible = false
	_gameover_panel.visible = true
	_pause_layer.visible = true
	_go_retry_btn.grab_focus()


func hide_game_over() -> void:
	_gameover_panel.visible = false
	if not _pause_panel.visible:
		_pause_layer.visible = false


func _input(event: InputEvent) -> void:
	var current := get_tree().current_scene
	if current == null or current.scene_file_path == HUB_SCENE:
		return

	# Game Over modal owns input when visible
	if _gameover_panel.visible:
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
			get_viewport().set_input_as_handled()
			var dir := -1 if event.axis_value < -0.55 else (1 if event.axis_value > 0.55 else 0)
			if dir != 0 and dir != _stick_dir:
				_move_gameover_focus(dir)
			if absf(event.axis_value) < 0.3 or dir != 0:
				_stick_dir = dir
			return
		if event.is_action_pressed("arcade_start"):
			get_viewport().set_input_as_handled()
			_return_to_hub()
		elif event.is_action_pressed("arcade_a"):
			get_viewport().set_input_as_handled()
			var focused := _pause_vp.gui_get_focus_owner()
			if focused is BaseButton:
				focused.pressed.emit()
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
			get_viewport().set_input_as_handled()
			_retry_from_gameover()
		elif event.is_action_pressed("arcade_up"):
			get_viewport().set_input_as_handled()
			_move_gameover_focus(-1)
		elif event.is_action_pressed("arcade_down"):
			get_viewport().set_input_as_handled()
			_move_gameover_focus(1)
		return

	if event.is_action_pressed("arcade_start"):
		get_viewport().set_input_as_handled()
		if _pause_panel.visible:
			_resume_game()
		else:
			_open_pause_menu(current)
		return

	if not _pause_panel.visible:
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
		var focused := _pause_vp.gui_get_focus_owner()
		if focused is BaseButton:
			focused.pressed.emit()
	elif event.is_action_pressed("arcade_up"):
		get_viewport().set_input_as_handled()
		_move_pause_focus(-1)
	elif event.is_action_pressed("arcade_down"):
		get_viewport().set_input_as_handled()
		_move_pause_focus(1)
	elif (event.is_action_pressed("arcade_left") or event.is_action_pressed("arcade_right")) and _pause_vp.gui_get_focus_owner() == _audio_btn:
		get_viewport().set_input_as_handled()
		_cycle_sfx_volume(-1 if event.is_action_pressed("arcade_left") else 1)
	elif (event.is_action_pressed("arcade_left") or event.is_action_pressed("arcade_right")) and _debug_stage_btn != null and _pause_vp.gui_get_focus_owner() == _debug_stage_btn:
		get_viewport().set_input_as_handled()
		_trigger_debug_stage(-1 if event.is_action_pressed("arcade_left") else 1)


func _open_pause_menu(current_scene: Node) -> void:
	var game_name := current_scene.name
	_title_label.text = "PAUSED - %s" % game_name.to_upper()

	for child in _controls_box.get_children():
		child.queue_free()

	var rows: Array = []
	if current_scene.has_method("get_controls_help"):
		rows = current_scene.get_controls_help()
	elif DEFAULT_CONTROLS.has(game_name):
		rows = DEFAULT_CONTROLS[game_name]

	for row in rows:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)

		var key_lbl := Label.new()
		key_lbl.text = str(row[0])
		key_lbl.custom_minimum_size = Vector2(96, 0)
		key_lbl.add_theme_color_override("font_color", P8.BLUE)
		key_lbl.add_theme_font_size_override("font_size", 8)

		var desc_lbl := Label.new()
		desc_lbl.text = str(row[1])
		desc_lbl.add_theme_color_override("font_color", P8.WHITE)
		desc_lbl.add_theme_font_size_override("font_size", 8)

		hbox.add_child(key_lbl)
		hbox.add_child(desc_lbl)
		_controls_box.add_child(hbox)

	if _debug_stage_btn != null:
		var w := _find_active_world(current_scene)
		_debug_stage_btn.visible = OS.is_debug_build() and w != null and w.has_method("debug_jump_stage")

	get_tree().paused = true
	_gameover_panel.visible = false
	_pause_panel.visible = true
	_pause_layer.visible = true
	_resume_btn.grab_focus()


func _resume_game() -> void:
	_pause_panel.visible = false
	_pause_layer.visible = false
	get_tree().paused = false


func _return_to_hub() -> void:
	_pause_panel.visible = false
	_gameover_panel.visible = false
	_pause_layer.visible = false
	get_tree().paused = false
	get_tree().change_scene_to_file(HUB_SCENE)


func _retry_from_gameover() -> void:
	_gameover_panel.visible = false
	_pause_layer.visible = false
	if _go_retry_cb.is_valid():
		_go_retry_cb.call()


func _move_gameover_focus(dir: int) -> void:
	var buttons: Array[Button] = [_go_retry_btn, _go_hub_btn]
	var focused := _pause_vp.gui_get_focus_owner()
	var idx := buttons.find(focused)
	if idx == -1:
		buttons[0].grab_focus()
	else:
		buttons[(idx + dir + buttons.size()) % buttons.size()].grab_focus()


func _move_pause_focus(dir: int) -> void:
	var buttons: Array[Button] = [_resume_btn, _audio_btn]
	if _debug_stage_btn != null and _debug_stage_btn.visible:
		buttons.append(_debug_stage_btn)
	buttons.append(_hub_btn)
	var focused := _pause_vp.gui_get_focus_owner()
	var idx := buttons.find(focused)
	if idx == -1:
		buttons[0].grab_focus()
	else:
		buttons[(idx + dir + buttons.size()) % buttons.size()].grab_focus()


func _find_active_world(scene: Node) -> Node:
	if scene == null:
		return null
	if "world" in scene and scene.get("world") is Node:
		return scene.get("world")
	return null


func _trigger_debug_stage(delta: int = 1) -> void:
	var w := _find_active_world(get_tree().current_scene)
	if w != null and w.has_method("debug_jump_stage"):
		w.call("debug_jump_stage", delta)
		_resume_game()


func _cycle_sfx_volume(step_dir: int = 1) -> void:
	var settings: Dictionary = _save_data.get("settings", {"sfx_volume": 100})
	var cur := int(settings.get("sfx_volume", 100))
	var idx := SFX_STEPS.find(cur)
	if idx == -1:
		idx = 0
	var next_idx := (idx + step_dir + SFX_STEPS.size()) % SFX_STEPS.size()
	settings["sfx_volume"] = SFX_STEPS[next_idx]
	_save_data["settings"] = settings
	_apply_audio_settings()
	_write_save_data()


func _apply_audio_settings() -> void:
	var settings: Dictionary = _save_data.get("settings", {"sfx_volume": 100})
	var vol := int(settings.get("sfx_volume", 100))
	AudioServer.set_bus_mute(0, vol <= 0)
	if vol > 0:
		AudioServer.set_bus_volume_db(0, linear_to_db(float(vol) / 100.0))
	if _audio_btn != null:
		_audio_btn.text = "SFX: MUTE" if vol <= 0 else "SFX: %d%%" % vol


func _on_pause_gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and _pause_layer.visible and _pause_vp.is_inside_tree():
		var scaled: InputEventMouse = event.duplicate()
		var scale_v := Vector2(320.0, 240.0) / _pause_display.size
		scaled.position = event.position * scale_v
		scaled.global_position = scaled.position
		_pause_vp.push_input(scaled)


func _build_crt_overlay() -> void:
	_crt_layer = CanvasLayer.new()
	_crt_layer.layer = 120
	_crt_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_crt_layer)

	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CRT_WEB_SHADER if OS.has_feature("web") else CRT_SHADER
	rect.material = mat
	_crt_layer.add_child(rect)


func _build_pause_menu() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 100
	_pause_layer.visible = false
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)

	_pause_vp = SubViewport.new()
	_pause_vp.size = Vector2i(320, 240)
	_pause_vp.transparent_bg = true
	_pause_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_pause_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_pause_layer.add_child(_pause_vp)

	var outer_center := CenterContainer.new()
	outer_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(outer_center)

	_pause_display = TextureRect.new()
	_pause_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pause_display.custom_minimum_size = Vector2(800, 600)
	_pause_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pause_display.texture = _pause_vp.get_texture()
	_pause_display.gui_input.connect(_on_pause_gui_input)
	outer_center.add_child(_pause_display)

	var vp_root := Control.new()
	vp_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_vp.add_child(vp_root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp_root.add_child(center)

	_pause_panel = PanelContainer.new()
	_pause_panel.custom_minimum_size = Vector2(276, 0)
	_pause_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = P8.BLACK
	style.border_color = P8.BLUE
	style.set_border_width_all(2)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_pause_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_pause_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	_pause_panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "PAUSED"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 16)
	_title_label.add_theme_color_override("font_color", P8.WHITE)
	vbox.add_child(_title_label)

	var controls_header := Label.new()
	controls_header.text = "CONTROLS"
	controls_header.add_theme_font_size_override("font_size", 8)
	controls_header.add_theme_color_override("font_color", P8.PINK)
	vbox.add_child(controls_header)

	_controls_box = VBoxContainer.new()
	_controls_box.add_theme_constant_override("separation", 3)
	vbox.add_child(_controls_box)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_resume_btn = Button.new()
	_resume_btn.text = "RESUME"
	_resume_btn.custom_minimum_size = Vector2(0, 20)
	_resume_btn.pressed.connect(_resume_game)
	vbox.add_child(_resume_btn)

	_audio_btn = Button.new()
	_audio_btn.text = "SFX: 100%"
	_audio_btn.custom_minimum_size = Vector2(0, 20)
	_audio_btn.pressed.connect(_cycle_sfx_volume.bind(1))
	vbox.add_child(_audio_btn)

	if OS.is_debug_build():
		_debug_stage_btn = Button.new()
		_debug_stage_btn.text = "DEBUG: NEXT STAGE"
		_debug_stage_btn.custom_minimum_size = Vector2(0, 20)
		_debug_stage_btn.visible = false
		_debug_stage_btn.pressed.connect(_trigger_debug_stage.bind(1))
		vbox.add_child(_debug_stage_btn)

	_hub_btn = Button.new()
	_hub_btn.text = "RETURN TO HUB"
	_hub_btn.custom_minimum_size = Vector2(0, 20)
	_hub_btn.pressed.connect(_return_to_hub)
	vbox.add_child(_hub_btn)

	# --- Shared 320x240 PICO-8 Game Over Panel ---
	_gameover_panel = PanelContainer.new()
	_gameover_panel.custom_minimum_size = Vector2(268, 0)
	_gameover_panel.visible = false
	var go_style := StyleBoxFlat.new()
	go_style.bg_color = P8.BLACK
	go_style.border_color = P8.RED
	go_style.set_border_width_all(2)
	go_style.content_margin_left = 12
	go_style.content_margin_right = 12
	go_style.content_margin_top = 12
	go_style.content_margin_bottom = 12
	_gameover_panel.add_theme_stylebox_override("panel", go_style)
	center.add_child(_gameover_panel)

	var go_vbox := VBoxContainer.new()
	go_vbox.add_theme_constant_override("separation", 8)
	_gameover_panel.add_child(go_vbox)

	var go_title := Label.new()
	go_title.text = "GAME OVER"
	go_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_title.add_theme_font_size_override("font_size", 16)
	go_title.add_theme_color_override("font_color", P8.RED)
	go_vbox.add_child(go_title)

	_go_score_lbl = Label.new()
	_go_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_go_score_lbl.add_theme_font_size_override("font_size", 8)
	_go_score_lbl.add_theme_color_override("font_color", P8.WHITE)
	go_vbox.add_child(_go_score_lbl)

	_go_rank_row = HBoxContainer.new()
	_go_rank_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_go_rank_row.add_theme_constant_override("separation", 4)
	_go_rank_row.visible = false
	go_vbox.add_child(_go_rank_row)

	_go_medal_icon = Control.new()
	_go_medal_icon.custom_minimum_size = Vector2(5, 9)
	_go_medal_icon.draw.connect(func() -> void:
		_go_medal_icon.draw_rect(Rect2(0, 2, 4, 4), _go_medal_color, true)
		_go_medal_icon.draw_rect(Rect2(1, 3, 1, 1), P8.WHITE, true)
	)
	_go_rank_row.add_child(_go_medal_icon)

	_go_rank_lbl = Label.new()
	_go_rank_lbl.add_theme_font_size_override("font_size", 8)
	_go_rank_lbl.add_theme_color_override("font_color", P8.YELLOW)
	_go_rank_row.add_child(_go_rank_lbl)

	_go_retry_btn = Button.new()
	_go_retry_btn.text = "PLAY AGAIN"
	_go_retry_btn.custom_minimum_size = Vector2(0, 22)
	_go_retry_btn.pressed.connect(_retry_from_gameover)
	go_vbox.add_child(_go_retry_btn)

	_go_hub_btn = Button.new()
	_go_hub_btn.text = "RETURN TO HUB"
	_go_hub_btn.custom_minimum_size = Vector2(0, 22)
	_go_hub_btn.pressed.connect(_return_to_hub)
	go_vbox.add_child(_go_hub_btn)
