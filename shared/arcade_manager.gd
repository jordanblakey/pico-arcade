extends Node

signal input_mode_changed(is_gamepad: bool)

const HUB_SCENE := "res://hub/arcade_hub.tscn"
const P8 := preload("res://shared/pico8.gd")
const CRT_SHADER := preload("res://shared/crt.gdshader")
const CRT_WEB_SHADER := preload("res://shared/crt_web.gdshader")
const SAVE_PATH := "user://arcade_save.json"
const MAX_PROFILES := 3
const MAX_TOP_SCORES := 3
const SFX_STEPS := [100, 75, 50, 25, 0]
const DEMO_DIR := "res://demos"
const DEMO_FPS := 60.0
const DEMO_COLS := 10
const DEMO_ROWS := 16
const DEMO_FRAMES_PER_PAGE := 160  # 3200x3840 per page (WebGL2-safe < 4096)
const DEMO_PAGES := 3
const DEMO_TOTAL_FRAMES := 480     # 8.0s @ 60 FPS across 3 packed PICO-8 PNG pages

# Per-cartridge musical scales for podium high-score fanfares: [root_hz, semitones]
const GAME_SCALES := {
	"asteroids": [440.00, RetroSFX.SCALE_MINOR],
	"breakout": [523.25, RetroSFX.SCALE_MAJOR],
	"snake": [349.23, RetroSFX.SCALE_LYDIAN],
	"invaders": [523.25, RetroSFX.SCALE_PHRYGIAN],
	"pakku": [523.25, RetroSFX.SCALE_MAJOR],
	"crawler": [392.00, RetroSFX.SCALE_DIMINISHED],
	"toady": [587.33, [0, 2, 4, 7, 9, 12]],
	"skyshield": [369.99, RetroSFX.SCALE_HARMONIC_MINOR],
}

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
var title_dismissed: bool = false
var using_gamepad: bool = false
var active_joy_device: int = 0

var _save_data: Dictionary = {
	"profiles": [null, null, null],
	"leaderboards": {},
	"settings": {"sfx_volume": 100},
}

var _pause_layer: CanvasLayer
var _pause_vp: SubViewport
var _pause_display: TextureRect
var _pause_panel: PanelContainer
var _debug_panel: PanelContainer
var _debug_scroll: ScrollContainer
var _debug_list: GridContainer
var _debug_buttons: Array[Button] = []
var _stick_x_dir := 0
var _gameover_panel: PanelContainer
var _go_style: StyleBoxFlat
var _go_fx_layer: Control
var _go_celebrate_rank := 0
var _go_celebrate_t := 0.0
var _go_confetti: Array[Dictionary] = []
var _go_score_lbl: Label
var _go_rank_row: HBoxContainer
var _go_medal_icon: Control
var _go_rank_lbl: Label
var _go_medal_color: Color = P8.YELLOW
var _go_retry_btn: Button
var _go_hub_btn: Button
var _go_retry_cb: Callable
var _go_pending := false
var _go_delay_timer := 0.0
var _go_pending_data: Dictionary = {}
var _crt_layer: CanvasLayer
var _title_label: Label
var _controls_box: VBoxContainer
var _resume_btn: Button
var _audio_btn: Button
var _debug_stage_btn: Button
var _hub_btn: Button
var _stick_dir := 0
var _ui_sfx: RetroSFX
var _last_game_id := ""

# Demo recording, preview, and non-blocking toast overlay
var _toast_layer: CanvasLayer
var _toast_vp: SubViewport
var _toast_canvas: Control
var _toast_text := ""
var _toast_color: Color = P8.GREEN
var _toast_timer := 0.0

var _rec_active := false
var _rec_game_id := ""
var _rec_accum := 0.0
var _rec_frames: Array[Image] = []
var _rec_save_thread: Thread
var _audio_rec: AudioEffectRecord
var _demo_audio_player: AudioStreamPlayer

var _demo_preview_layer: Control
var _demo_preview_pages: Array[Texture2D] = []
var _demo_preview_t := 0.0
var _demo_page_cache: Dictionary = {}
var _attract_index := -1
var _bezel_label_ref: Label = null
var _bezel_panel: PanelContainer = null
var _bezel_bar: HBoxContainer = null
var _bezel_last_text := ""

# Debug-only live Gamepad Tester overlay (F2 or Debug Menu)
var _pad_test_layer: Control = null
var _pad_last_event := "PRESS ANY BUTTON OR STICK..."


func _exit_tree() -> void:
	if _rec_save_thread != null and _rec_save_thread.is_started():
		_rec_save_thread.wait_to_finish()
		_rec_save_thread = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_arcade_inputs()
	_load_save_data()
	_build_ui_sfx()
	_build_pause_menu()
	_build_toast_overlay()
	_apply_audio_settings()
	_build_crt_overlay()


func _build_ui_sfx() -> void:
	_ui_sfx = RetroSFX.new()
	_ui_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ui_sfx)
	# Crisp C Major Pentatonic (C, D, E, G, A, C) console OS menu SFX
	_ui_sfx.add_arpeggio("ui_move", [783.99], 0.022, 0.22, "pulse25")
	_ui_sfx.add_arpeggio("ui_confirm", [523.25, 783.99], 0.030, 0.28, "pulse25")
	_ui_sfx.add_arpeggio("ui_back", [783.99, 523.25], 0.030, 0.26, "pulse25")
	_ui_sfx.add_arpeggio("ui_launch", [523.25, 659.25, 783.99, 1046.50], 0.042, 0.30, "pulse25")
	_ui_sfx.add_arpeggio("ui_pause", [659.25, 523.25, 783.99], 0.032, 0.26, "square")


func play_ui(kind: String) -> void:
	if _ui_sfx == null:
		return
	var vol := -12.0 if kind == "move" else -8.0
	_ui_sfx.play("ui_" + kind, 0.0, vol)


func _snap_scale_hz(root_hz: float, intervals: Array[int], target_st: int) -> float:
	var best_st := intervals[0]
	var best_dist := 999
	for st in intervals:
		var dist := absi(st - target_st)
		if dist < best_dist:
			best_dist = dist
			best_st = st
	return RetroSFX.note_hz(root_hz, best_st)


func play_podium_fanfare(game_id: String, rank: int) -> void:
	if _ui_sfx == null or rank < 1 or rank > 3:
		return
	var spec: Array = GAME_SCALES.get(game_id, [523.25, RetroSFX.SCALE_MAJOR])
	var root_hz: float = float(spec[0])
	var intervals: Array[int] = []
	for iv in spec[1]:
		intervals.append(int(iv))
	# Snap functional melody degrees onto the cartridge's exact scale
	var n1 := _snap_scale_hz(root_hz, intervals, 0)   # Tonic
	var n3 := _snap_scale_hz(root_hz, intervals, 4)   # 3rd (major or minor)
	var n4 := _snap_scale_hz(root_hz, intervals, 5)   # 4th (or #4 Lydian)
	var n5 := _snap_scale_hz(root_hz, intervals, 7)   # 5th (or b5 Diminished)
	var n6 := _snap_scale_hz(root_hz, intervals, 9)   # 6th (or b6)
	var n7 := _snap_scale_hz(root_hz, intervals, 10)  # b7 / 7th (stays below octave even in pentatonic)
	var n8 := _snap_scale_hz(root_hz, intervals, 12)  # Octave tonic
	if is_equal_approx(n6, n7):
		n6 = n5
	var b1 := n1 * 0.5
	var b4 := n4 * 0.5
	var b5 := n5 * 0.5
	var T := -1.0  # Tie / hold previous note smoothly
	# Punchy ~1.05s 80s arcade bugle fanfare ("da-da-da-DAAA, DAA-DAA-DAAAAA!")
	var lead := [
		n5, n5, n5, n8, T, T,
		n6, T, n7, T,
		n8, T, T, T, T,
	]
	var bass := [
		b5, 0.0, b5, b1, T, 0.0,
		b4, T, b5, T,
		b1, T, T, T, T,
	]
	if rank == 1:
		var harmony := [
			n3, n3, n3, n5, T, T,
			n4, T, n5, T,
			n5, n3 * 2.0, n5 * 2.0, n8 * 2.0, T,
		]
		var bass_1 := [
			b5, b5, b5, b1, T, 0.0,
			b4, T, b5, T,
			b1, b5, n1, T, T,
		]
		_ui_sfx.add_jingle("ui_podium_1", lead, bass_1, 0.072, 0.30, harmony)
		_ui_sfx.play("ui_podium_1", 0.0, -3.0)
	else:
		_ui_sfx.add_jingle("ui_podium", lead, bass, 0.072, 0.28)
		_ui_sfx.play("ui_podium", 0.0, -3.5)


func play_gameover_jingle(game_id: String) -> void:
	if _ui_sfx == null:
		return
	var spec: Array = GAME_SCALES.get(game_id, [523.25, RetroSFX.SCALE_MAJOR])
	var root_hz: float = float(spec[0])
	var intervals: Array[int] = []
	for iv in spec[1]:
		intervals.append(int(iv))
	var n1 := _snap_scale_hz(root_hz, intervals, 0)
	var n2 := _snap_scale_hz(root_hz, intervals, 2)
	var n3 := _snap_scale_hz(root_hz, intervals, 4)
	var n4 := _snap_scale_hz(root_hz, intervals, 5)
	var n5 := _snap_scale_hz(root_hz, intervals, 7)
	if is_equal_approx(n4, n3):
		n4 = n5
	var b1 := n1 * 0.5
	var b2 := n2 * 0.5
	var b4 := n4 * 0.5
	var T := -1.0
	# Slow, dejected descending thirds (5-- 3-- 4-- 2-- 1----) with voice-exchange bass (I-I-ii-iv-I)
	var lead := [n5, T, n3, T, n4, T, n2, T, n1, T, T, T]
	var bass := [b1, T, b1, T, b2, T, b4, T, b1, T, T, T]
	_ui_sfx.add_jingle("ui_gameover", lead, bass, 0.120, 0.25)
	_ui_sfx.play("ui_gameover", 0.0, -4.0)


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
		ev.device = -1  # Match ALL connected joypads (not just slot 0!)
		ev.button_index = b
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func get_left_stick() -> Vector2:
	var best := Vector2.ZERO
	var best_len := 0.0
	for dev in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
		var l := v.length()
		if l > best_len:
			best_len = l
			best = v
	return best


func rumble(weak: float, strong: float, duration: float) -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	var dev := active_joy_device if pads.has(active_joy_device) else pads[0]
	Input.start_joy_vibration(dev, weak, strong, duration)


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
	_last_game_id = game_id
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

func show_game_over(score: int, best: int, rank: int, on_retry: Callable, delay: float = 1.0) -> void:
	if delay > 0.0:
		_go_pending = true
		_go_delay_timer = delay
		_go_pending_data = {"score": score, "best": best, "rank": rank, "cb": on_retry, "gid": _last_game_id}
		return
	_go_pending = false
	_go_pending_data.clear()
	_present_game_over(score, best, rank, on_retry, _last_game_id)


func _present_game_over(score: int, best: int, rank: int, on_retry: Callable, game_id: String) -> void:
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
		play_podium_fanfare(game_id, rank)
	else:
		_go_rank_row.visible = false
		play_gameover_jingle(game_id)
	_start_gameover_fx(rank)
	_go_retry_cb = on_retry
	_pause_panel.visible = false
	_gameover_panel.visible = true
	_pause_layer.visible = true
	_go_retry_btn.grab_focus()


func hide_game_over() -> void:
	_go_pending = false
	_go_pending_data.clear()
	_gameover_panel.visible = false
	_clear_gameover_fx()
	if not _pause_panel.visible:
		_pause_layer.visible = false


func _process(delta: float) -> void:
	# 0. Auto-upgrade active cartridge's bottom bezel ControlsLabel with subtle pixel InputIcons
	_sync_bezel_hint_bar()

	# 1. Non-blocking demo recording capture (12 FPS for 8.0s = 96 frames)
	if _rec_active:
		if get_tree().current_scene == null or get_tree().current_scene.scene_file_path == HUB_SCENE:
			_cancel_demo_recording()
		elif not get_tree().paused:
			_rec_accum += delta
			var step := 1.0 / DEMO_FPS
			while _rec_accum >= step and _rec_frames.size() < DEMO_TOTAL_FRAMES:
				_rec_accum -= step
				_capture_demo_frame()
			if _rec_frames.size() >= DEMO_TOTAL_FRAMES:
				_finish_demo_recording()
		if _toast_canvas != null:
			_toast_canvas.queue_redraw()

	# 2. Toast message auto-dismiss
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_timer = 0.0
			_toast_text = ""
		if _toast_canvas != null:
			_toast_canvas.queue_redraw()
	if _toast_layer != null:
		var show_bezel := _bezel_panel != null and _bezel_panel.visible
		_toast_layer.visible = _rec_active or _toast_timer > 0.0 or show_bezel

	# 3. Debug demo preview playback (always advances via delta; syncs to audio only when audio clock moves)
	if _pad_test_layer != null and _pad_test_layer.visible:
		_pad_test_layer.queue_redraw()
		return

	if _demo_preview_layer != null and _demo_preview_layer.visible:
		var dur := float(DEMO_TOTAL_FRAMES) / DEMO_FPS
		_demo_preview_t += delta
		var audio_t := get_demo_audio_time()
		if audio_t > 0.05 and absf(audio_t - _demo_preview_t) < 0.25:
			_demo_preview_t = audio_t
		if _demo_preview_t >= dur:
			_demo_preview_t = fmod(_demo_preview_t, dur)
			if _demo_audio_player != null and _demo_audio_player.stream != null:
				_demo_audio_player.play(0.0)
		_demo_preview_layer.queue_redraw()
		return

	# 3b. Delayed Game Over modal trigger (lets final death/explosion SFX breathe cleanly)
	if _go_pending:
		var cur := get_tree().current_scene
		if cur == null or cur.scene_file_path == HUB_SCENE:
			_go_pending = false
			_go_pending_data.clear()
		elif not get_tree().paused:
			_go_delay_timer -= delta
			if _go_delay_timer <= 0.0:
				var d := _go_pending_data.duplicate()
				_go_pending = false
				_go_pending_data.clear()
				_present_game_over(int(d["score"]), int(d["best"]), int(d["rank"]), d["cb"], str(d["gid"]))

	# 4. #1 Gold Game Over celebration FX
	if not _gameover_panel.visible or _go_celebrate_rank != 1:
		return
	_go_celebrate_t += delta
	var strobe_idx := int(floorf(_go_celebrate_t * 10.0)) % 3
	var border_colors: Array[Color] = [P8.YELLOW, P8.WHITE, P8.ORANGE]
	if _go_style != null:
		_go_style.border_color = border_colors[strobe_idx]
	_go_rank_lbl.add_theme_color_override("font_color", P8.WHITE if strobe_idx == 1 else P8.YELLOW)
	var alive: Array[Dictionary] = []
	for p in _go_confetti:
		var life: float = float(p["life"]) - delta
		if life <= 0.0:
			continue
		p["life"] = life
		p["vy"] = float(p["vy"]) + 115.0 * delta
		p["x"] = float(p["x"]) + float(p["vx"]) * delta
		p["y"] = float(p["y"]) + float(p["vy"]) * delta
		alive.append(p)
	_go_confetti = alive
	if _go_fx_layer != null:
		_go_fx_layer.queue_redraw()


func _start_gameover_fx(rank: int) -> void:
	_go_celebrate_rank = rank
	_go_celebrate_t = 0.0
	_go_confetti.clear()
	if _go_style != null:
		_go_style.border_color = P8.YELLOW if rank == 1 else P8.RED
	if rank == 1:
		var palette: Array[Color] = [P8.YELLOW, P8.WHITE, P8.ORANGE, P8.PINK, P8.BLUE, P8.GREEN]
		for i in 32:
			var angle := (TAU * float(i) / 32.0) + randf_range(-0.18, 0.18)
			var spd := randf_range(55.0, 145.0)
			_go_confetti.append({
				"x": 160.0 + cos(angle) * randf_range(18.0, 48.0),
				"y": 116.0 + sin(angle) * randf_range(12.0, 32.0),
				"vx": cos(angle) * spd,
				"vy": sin(angle) * spd - randf_range(30.0, 75.0),
				"col": palette[i % palette.size()],
				"w": 3 if i % 3 == 0 else 2,
				"h": 2,
				"life": randf_range(0.95, 1.55),
			})
	if _go_fx_layer != null:
		_go_fx_layer.queue_redraw()


func _clear_gameover_fx() -> void:
	_go_celebrate_rank = 0
	_go_celebrate_t = 0.0
	_go_confetti.clear()
	if _go_style != null:
		_go_style.border_color = P8.RED
	if _go_fx_layer != null:
		_go_fx_layer.queue_redraw()


func _draw_gameover_fx() -> void:
	if _go_fx_layer == null or _go_celebrate_rank != 1:
		return
	# Crisp 3-pulse cabinet border flash on #1 high score (zero alpha)
	if _go_celebrate_t < 0.24:
		var pulse := int(floorf(_go_celebrate_t * 24.0)) % 2
		var flash_col := P8.WHITE if pulse == 0 else P8.YELLOW
		_go_fx_layer.draw_rect(Rect2(0, 0, 320, 4), flash_col, true)
		_go_fx_layer.draw_rect(Rect2(0, 236, 320, 4), flash_col, true)
		_go_fx_layer.draw_rect(Rect2(0, 0, 4, 240), flash_col, true)
		_go_fx_layer.draw_rect(Rect2(316, 0, 4, 240), flash_col, true)
	for p in _go_confetti:
		var px := roundf(float(p["x"]))
		var py := roundf(float(p["y"]))
		var blink := int(floorf(_go_celebrate_t * 18.0 + px)) % 5 == 0
		var col: Color = P8.WHITE if blink else p["col"]
		_go_fx_layer.draw_rect(Rect2(px, py, float(p["w"]), float(p["h"])), col, true)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		active_joy_device = event.device
		if not using_gamepad:
			using_gamepad = true
			input_mode_changed.emit(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.4:
		active_joy_device = event.device
		if not using_gamepad:
			using_gamepad = true
			input_mode_changed.emit(true)
	elif event is InputEventKey and event.pressed:
		if using_gamepad:
			using_gamepad = false
			input_mode_changed.emit(false)

	# Debug-only F2 hotkey toggles live Gamepad Tester anywhere (even on Hub / Title Screen)
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F2:
		get_viewport().set_input_as_handled()
		if _pad_test_layer != null and _pad_test_layer.visible:
			_close_pad_tester()
		else:
			_open_pad_tester()
		return

	# Live Gamepad Tester captures all inputs to display raw device/button/axis diagnostics
	if _pad_test_layer != null and _pad_test_layer.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close_pad_tester()
			return
		if event is InputEventJoypadButton and event.pressed:
			_pad_last_event = "DEV %d  BTN %d  (%s)" % [event.device, event.button_index, "KNOWN" if Input.is_joy_known(event.device) else "RAW/UNMAPPED"]
			_pad_test_layer.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.25:
			_pad_last_event = "DEV %d  AXIS %d = %.2f" % [event.device, event.axis, event.axis_value]
			_pad_test_layer.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		return

	var current := get_tree().current_scene
	if current == null or current.scene_file_path == HUB_SCENE:
		return

	# Demo Preview owns input when visible (any press exits back to Debug Menu)
	if _demo_preview_layer != null and _demo_preview_layer.visible:
		var exit_demo := false
		if event.is_action_pressed("arcade_start") or event.is_action_pressed("arcade_a") or event.is_action_pressed("arcade_b"):
			exit_demo = true
		elif event is InputEventKey and event.pressed and not event.echo:
			exit_demo = true
		elif event is InputEventJoypadButton and event.pressed:
			exit_demo = true
		elif event is InputEventMouseButton and event.pressed:
			exit_demo = true
		if exit_demo:
			get_viewport().set_input_as_handled()
			_close_demo_preview()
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
		if _debug_panel != null and _debug_panel.visible:
			_close_debug_menu()
		elif _pause_panel.visible:
			_resume_game()
		else:
			_open_pause_menu(current)
		return

	# Scrollable 2-Column Debug Submenu owns input when visible
	if _debug_panel != null and _debug_panel.visible:
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
			get_viewport().set_input_as_handled()
			var dir := -1 if event.axis_value < -0.55 else (1 if event.axis_value > 0.55 else 0)
			if dir != 0 and dir != _stick_dir:
				_move_debug_focus(dir * 2)
			if absf(event.axis_value) < 0.3 or dir != 0:
				_stick_dir = dir
			return
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X:
			get_viewport().set_input_as_handled()
			var dir_x := -1 if event.axis_value < -0.55 else (1 if event.axis_value > 0.55 else 0)
			if dir_x != 0 and dir_x != _stick_x_dir:
				_move_debug_focus(dir_x)
			if absf(event.axis_value) < 0.3 or dir_x != 0:
				_stick_x_dir = dir_x
			return
		if event.is_action_pressed("arcade_b"):
			get_viewport().set_input_as_handled()
			_close_debug_menu()
		elif event.is_action_pressed("arcade_a"):
			get_viewport().set_input_as_handled()
			var focused := _pause_vp.gui_get_focus_owner()
			if focused is BaseButton:
				focused.pressed.emit()
		elif event.is_action_pressed("arcade_up"):
			get_viewport().set_input_as_handled()
			_move_debug_focus(-2)
		elif event.is_action_pressed("arcade_down"):
			get_viewport().set_input_as_handled()
			_move_debug_focus(2)
		elif event.is_action_pressed("arcade_left"):
			get_viewport().set_input_as_handled()
			_move_debug_focus(-1)
		elif event.is_action_pressed("arcade_right"):
			get_viewport().set_input_as_handled()
			_move_debug_focus(1)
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
		hbox.add_theme_constant_override("separation", 6)

		var keys_box := HBoxContainer.new()
		keys_box.custom_minimum_size = Vector2(118, 0)
		keys_box.add_theme_constant_override("separation", 3)
		InputIcon.populate_control_row(keys_box, str(row[0]))

		var desc_lbl := Label.new()
		desc_lbl.text = str(row[1])
		desc_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		desc_lbl.add_theme_color_override("font_color", P8.WHITE)
		desc_lbl.add_theme_font_size_override("font_size", 8)

		hbox.add_child(keys_box)
		hbox.add_child(desc_lbl)
		_controls_box.add_child(hbox)

	if _debug_stage_btn != null:
		_debug_stage_btn.visible = OS.is_debug_build()
	if _debug_panel != null:
		_debug_panel.visible = false

	get_tree().paused = true
	_gameover_panel.visible = false
	_pause_panel.visible = true
	_pause_layer.visible = true
	_resume_btn.grab_focus()
	play_ui("pause")


func _resume_game() -> void:
	play_ui("back")
	_pause_panel.visible = false
	if _debug_panel != null:
		_debug_panel.visible = false
	_pause_layer.visible = false
	get_tree().paused = false


func _return_to_hub() -> void:
	play_ui("back")
	_go_pending = false
	_go_pending_data.clear()
	_pause_panel.visible = false
	if _debug_panel != null:
		_debug_panel.visible = false
	_gameover_panel.visible = false
	_clear_gameover_fx()
	_pause_layer.visible = false
	get_tree().paused = false
	get_tree().change_scene_to_file(HUB_SCENE)


func _retry_from_gameover() -> void:
	play_ui("confirm")
	_gameover_panel.visible = false
	_clear_gameover_fx()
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
		play_ui("move")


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
		play_ui("move")


func _find_active_world(scene: Node) -> Node:
	if scene == null:
		return null
	if "world" in scene and scene.get("world") is Node:
		return scene.get("world")
	return null


func _active_game_id() -> String:
	var scene := get_tree().current_scene
	var w := _find_active_world(scene)
	if w != null and "GAME_ID" in w:
		return str(w.get("GAME_ID"))
	if scene != null and scene.scene_file_path != "":
		var parts := scene.scene_file_path.split("/")
		if parts.size() >= 2:
			return parts[parts.size() - 2]
	return _last_game_id


func _open_debug_menu() -> void:
	if _debug_panel == null:
		return
	play_ui("confirm")
	for c in _debug_list.get_children():
		c.queue_free()
	_debug_buttons.clear()

	var w := _find_active_world(get_tree().current_scene)
	var gid := _active_game_id()

	if w != null and w.has_method("debug_jump_stage"):
		_add_debug_btn("STAGE +1", _trigger_debug_stage.bind(1))
		_add_debug_btn("STAGE -1", _trigger_debug_stage.bind(-1))

	_add_debug_btn("GO: #1 GOLD", func() -> void:
		_last_game_id = gid
		_debug_panel.visible = false
		get_tree().paused = false
		show_game_over(99990, 99990, 1, func() -> void:
			if w != null and w.has_method("start_new_game"):
				w.call("start_new_game")
		, 0.0)
	)
	_add_debug_btn("GO: #2 / #3", func() -> void:
		_last_game_id = gid
		_debug_panel.visible = false
		get_tree().paused = false
		show_game_over(50000, 99990, 2, func() -> void:
			if w != null and w.has_method("start_new_game"):
				w.call("start_new_game")
		, 0.0)
	)
	_add_debug_btn("GO: NO PLACE", func() -> void:
		_last_game_id = gid
		_debug_panel.visible = false
		get_tree().paused = false
		show_game_over(1200, 99990, 0, func() -> void:
			if w != null and w.has_method("start_new_game"):
				w.call("start_new_game")
		, 0.0)
	)
	if gid != "":
		_add_debug_btn("RECORD 8s DEMO", func() -> void: start_demo_recording(gid))
		if has_demo(gid):
			_add_debug_btn("PLAY DEMO", func() -> void: start_demo_preview(gid))
	_add_debug_btn("GAMEPAD TEST", _open_pad_tester)
	_add_debug_btn("BACK", _close_debug_menu)

	_pause_panel.visible = false
	_debug_panel.visible = true
	if _debug_buttons.size() > 0:
		_debug_buttons[0].grab_focus()


func _add_debug_btn(label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(0, 20)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	_debug_list.add_child(b)
	_debug_buttons.append(b)


func _close_debug_menu() -> void:
	play_ui("back")
	if _debug_panel != null:
		_debug_panel.visible = false
	_pause_panel.visible = true
	if _debug_stage_btn != null and _debug_stage_btn.visible:
		_debug_stage_btn.grab_focus()
	else:
		_resume_btn.grab_focus()


func _move_debug_focus(dir: int) -> void:
	if _debug_buttons.is_empty():
		return
	var focused := _pause_vp.gui_get_focus_owner()
	var idx := _debug_buttons.find(focused)
	var next := 0 if idx == -1 else (idx + dir + _debug_buttons.size()) % _debug_buttons.size()
	_debug_buttons[next].grab_focus()
	_debug_scroll.ensure_control_visible(_debug_buttons[next])
	play_ui("move")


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
	play_ui("confirm")


func _apply_audio_settings() -> void:
	var settings: Dictionary = _save_data.get("settings", {"sfx_volume": 100})
	var vol := int(settings.get("sfx_volume", 100))
	AudioServer.set_bus_mute(0, vol <= 0)
	if vol > 0:
		AudioServer.set_bus_volume_db(0, linear_to_db(float(vol) / 100.0))
	if _audio_btn != null:
		_audio_btn.text = "SFX: MUTE" if vol <= 0 else "SFX: %d%%" % vol


func _sync_bezel_hint_bar() -> void:
	var cur := get_tree().current_scene
	if cur == null or cur.scene_file_path == HUB_SCENE:
		_bezel_label_ref = null
		_bezel_last_text = ""
		if _bezel_panel != null:
			_bezel_panel.visible = false
		return
	var lbl := cur.get_node_or_null("ControlsLabel") as Label
	if lbl == null:
		if _bezel_panel != null:
			_bezel_panel.visible = false
		return
	if lbl != _bezel_label_ref:
		_bezel_label_ref = lbl
		_bezel_last_text = ""
		# Keep outer-window ControlsLabel invisible so nothing breaks the 320x240 CRT pixel grid
		lbl.add_theme_color_override("font_color", Color(0.0, 0.0, 0.0, 0.0))
	var should_show := lbl.visible and lbl.text != "" and not _pause_layer.visible and not _rec_active and _toast_timer <= 0.0
	if _bezel_panel != null:
		_bezel_panel.visible = should_show
	if should_show and lbl.text != _bezel_last_text and _bezel_bar != null:
		_bezel_last_text = lbl.text
		InputIcon.populate_bezel_bar(_bezel_bar, lbl.text)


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
		_debug_stage_btn.text = "DEBUG MENU >"
		_debug_stage_btn.custom_minimum_size = Vector2(0, 20)
		_debug_stage_btn.visible = false
		_debug_stage_btn.pressed.connect(_open_debug_menu)
		vbox.add_child(_debug_stage_btn)

	_hub_btn = Button.new()
	_hub_btn.text = "RETURN TO HUB"
	_hub_btn.custom_minimum_size = Vector2(0, 20)
	_hub_btn.pressed.connect(_return_to_hub)
	vbox.add_child(_hub_btn)

	# --- Scrollable 2-Column Debug Submenu (Debug builds only) ---
	if OS.is_debug_build():
		_debug_panel = PanelContainer.new()
		_debug_panel.custom_minimum_size = Vector2(268, 138)
		_debug_panel.visible = false
		var dbg_style := StyleBoxFlat.new()
		dbg_style.bg_color = P8.BLACK
		dbg_style.border_color = P8.YELLOW
		dbg_style.set_border_width_all(2)
		dbg_style.content_margin_left = 10
		dbg_style.content_margin_right = 10
		dbg_style.content_margin_top = 10
		dbg_style.content_margin_bottom = 10
		_debug_panel.add_theme_stylebox_override("panel", dbg_style)
		center.add_child(_debug_panel)

		var dbg_vbox := VBoxContainer.new()
		dbg_vbox.add_theme_constant_override("separation", 6)
		_debug_panel.add_child(dbg_vbox)

		var dbg_title := Label.new()
		dbg_title.text = "DEBUG MENU"
		dbg_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dbg_title.add_theme_font_size_override("font_size", 16)
		dbg_title.add_theme_color_override("font_color", P8.YELLOW)
		dbg_vbox.add_child(dbg_title)

		_debug_scroll = ScrollContainer.new()
		_debug_scroll.custom_minimum_size = Vector2(0, 92)
		_debug_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_debug_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		dbg_vbox.add_child(_debug_scroll)

		_debug_list = GridContainer.new()
		_debug_list.columns = 2
		_debug_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_debug_list.add_theme_constant_override("h_separation", 6)
		_debug_list.add_theme_constant_override("v_separation", 5)
		_debug_scroll.add_child(_debug_list)

	# --- Shared 320x240 PICO-8 Game Over Panel ---
	_gameover_panel = PanelContainer.new()
	_gameover_panel.custom_minimum_size = Vector2(268, 0)
	_gameover_panel.visible = false
	_go_style = StyleBoxFlat.new()
	_go_style.bg_color = P8.BLACK
	_go_style.border_color = P8.RED
	_go_style.set_border_width_all(2)
	_go_style.content_margin_left = 12
	_go_style.content_margin_right = 12
	_go_style.content_margin_top = 12
	_go_style.content_margin_bottom = 12
	_gameover_panel.add_theme_stylebox_override("panel", _go_style)
	center.add_child(_gameover_panel)

	# Crisp 320x240 PICO-8 celebration overlay (border flash + pixel confetti for #1)
	_go_fx_layer = Control.new()
	_go_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_go_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_go_fx_layer.draw.connect(_draw_gameover_fx)
	vp_root.add_child(_go_fx_layer)

	# Fullscreen 320x240 Demo Preview canvas (used by Debug Menu -> PLAY DEMO)
	_demo_preview_layer = Control.new()
	_demo_preview_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_demo_preview_layer.visible = false
	_demo_preview_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_demo_preview_layer.draw.connect(_draw_demo_preview)
	vp_root.add_child(_demo_preview_layer)

	if OS.is_debug_build():
		_pad_test_layer = Control.new()
		_pad_test_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_pad_test_layer.visible = false
		_pad_test_layer.mouse_filter = Control.MOUSE_FILTER_STOP
		_pad_test_layer.draw.connect(_draw_pad_tester)
		vp_root.add_child(_pad_test_layer)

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


# --- Demo Recording, Playback & Non-Blocking PICO-8 Toast Overlay ---

func _build_toast_overlay() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 110
	_toast_layer.visible = false
	_toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_toast_layer)

	_toast_vp = SubViewport.new()
	_toast_vp.size = Vector2i(320, 240)
	_toast_vp.transparent_bg = true
	_toast_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_toast_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_toast_layer.add_child(_toast_vp)

	var outer := CenterContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(outer)

	var disp := TextureRect.new()
	disp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	disp.custom_minimum_size = Vector2(800, 600)
	disp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	disp.texture = _toast_vp.get_texture()
	disp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(disp)

	_toast_canvas = Control.new()
	_toast_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_canvas.draw.connect(_draw_toast_overlay)
	_toast_vp.add_child(_toast_canvas)

	# Ephemeral 320x240 PICO-8 controls strip (100% locked to CRT pixel grid, vanishes on first input)
	var bezel_anchor := CenterContainer.new()
	bezel_anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bezel_anchor.offset_top = -18.0
	bezel_anchor.offset_bottom = -3.0
	bezel_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_vp.add_child(bezel_anchor)

	_bezel_panel = PanelContainer.new()
	_bezel_panel.visible = false
	_bezel_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bz_style := StyleBoxFlat.new()
	bz_style.bg_color = P8.BLACK
	bz_style.border_color = P8.DARK_BLUE
	bz_style.set_border_width_all(1)
	bz_style.content_margin_left = 5
	bz_style.content_margin_right = 5
	bz_style.content_margin_top = 2
	bz_style.content_margin_bottom = 2
	_bezel_panel.add_theme_stylebox_override("panel", bz_style)
	bezel_anchor.add_child(_bezel_panel)

	_bezel_bar = HBoxContainer.new()
	_bezel_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bezel_bar.add_theme_constant_override("separation", 3)
	_bezel_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bezel_panel.add_child(_bezel_bar)

	_demo_audio_player = AudioStreamPlayer.new()
	_demo_audio_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_demo_audio_player)


func show_toast(msg: String, border_col: Color = P8.GREEN, duration: float = 2.4) -> void:
	_toast_text = msg
	_toast_color = border_col
	_toast_timer = duration
	if _toast_layer != null:
		_toast_layer.visible = true
	if _toast_canvas != null:
		_toast_canvas.queue_redraw()


func _demo_page_path(game_id: String, page: int) -> String:
	return "%s/%s_%d.png" % [DEMO_DIR, game_id, page]


func _demo_ogg_path(game_id: String) -> String:
	return "%s/%s.ogg" % [DEMO_DIR, game_id]


func _demo_wav_path(game_id: String) -> String:
	return "%s/%s.wav" % [DEMO_DIR, game_id]


func load_demo_audio(game_id: String) -> AudioStream:
	if game_id == "":
		return null
	var rp_ogg := _demo_ogg_path(game_id)
	if OS.is_debug_build():
		var abs_ogg := ProjectSettings.globalize_path(rp_ogg)
		if FileAccess.file_exists(abs_ogg):
			var ogg := AudioStreamOggVorbis.load_from_file(abs_ogg)
			if ogg != null:
				return ogg
	if ResourceLoader.exists(rp_ogg):
		var res := ResourceLoader.load(rp_ogg)
		if res is AudioStream:
			return res
	var rp_wav := _demo_wav_path(game_id)
	if OS.is_debug_build():
		var abs_wav := ProjectSettings.globalize_path(rp_wav)
		if FileAccess.file_exists(abs_wav):
			var wav := AudioStreamWAV.load_from_file(abs_wav)
			if wav != null:
				return wav
	if ResourceLoader.exists(rp_wav):
		var res_w := ResourceLoader.load(rp_wav)
		if res_w is AudioStream:
			return res_w
	return null


func play_demo_audio(game_id: String) -> void:
	if _demo_audio_player == null:
		return
	var stream := load_demo_audio(game_id)
	_demo_audio_player.stop()
	_demo_audio_player.stream = stream
	if stream != null:
		_demo_audio_player.play(0.0)


func stop_demo_audio() -> void:
	if _demo_audio_player != null:
		_demo_audio_player.stop()
		_demo_audio_player.stream = null


func get_demo_audio_time() -> float:
	if _demo_audio_player != null and _demo_audio_player.playing:
		return _demo_audio_player.get_playback_position() + AudioServer.get_time_since_last_mix()
	return -1.0


func _ensure_audio_recorder() -> AudioEffectRecord:
	if _audio_rec == null:
		_audio_rec = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, _audio_rec)
	return _audio_rec


func has_demo(game_id: String) -> bool:
	if game_id == "":
		return false
	var rp := _demo_page_path(game_id, 0)
	if ResourceLoader.exists(rp):
		return true
	if OS.is_debug_build():
		return FileAccess.file_exists(ProjectSettings.globalize_path(rp))
	return false


func load_demo_pages(game_id: String) -> Array[Texture2D]:
	var pages: Array[Texture2D] = []
	if game_id == "":
		return pages
	if not OS.is_debug_build() and _demo_page_cache.has(game_id):
		return _demo_page_cache[game_id]
	for p in DEMO_PAGES:
		var rp := _demo_page_path(game_id, p)
		var tex: Texture2D = null
		if OS.is_debug_build():
			var abs_p := ProjectSettings.globalize_path(rp)
			if FileAccess.file_exists(abs_p):
				var img := Image.load_from_file(abs_p)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		if tex == null and ResourceLoader.exists(rp):
			var res := ResourceLoader.load(rp)
			if res is Texture2D:
				tex = res
		if tex == null:
			return []
		pages.append(tex)
	if not OS.is_debug_build():
		_demo_page_cache[game_id] = pages
	return pages


func get_available_demos() -> Array[String]:
	var out: Array[String] = []
	var ids: Array[String] = ["pong"]
	for k in GAME_SCALES.keys():
		ids.append(str(k))
	for gid in ids:
		if has_demo(gid):
			out.append(gid)
	return out


func next_attract_demo() -> String:
	var demos := get_available_demos()
	if demos.is_empty():
		return ""
	if _attract_index < 0:
		_attract_index = randi() % demos.size()
	else:
		_attract_index = (_attract_index + 1) % demos.size()
	return demos[_attract_index]


func start_demo_recording(game_id: String) -> void:
	if game_id == "":
		return
	_rec_active = true
	_rec_game_id = game_id
	_rec_accum = 0.0
	_rec_frames.clear()
	_resume_game()
	var rec := _ensure_audio_recorder()
	rec.set_recording_active(true)
	if _toast_layer != null:
		_toast_layer.visible = true
	if _toast_canvas != null:
		_toast_canvas.queue_redraw()


func _cancel_demo_recording() -> void:
	if _audio_rec != null and _audio_rec.is_recording_active():
		_audio_rec.set_recording_active(false)
	_rec_active = false
	_rec_game_id = ""
	_rec_frames.clear()


func _find_game_viewport(node: Node) -> SubViewport:
	if node == null:
		return null
	if node is SubViewport and node.size == Vector2i(320, 240):
		return node
	for child in node.get_children():
		var found := _find_game_viewport(child)
		if found != null:
			return found
	return null


func _capture_demo_frame() -> void:
	var vp := _find_game_viewport(get_tree().current_scene)
	var img: Image = null
	if vp != null:
		img = vp.get_texture().get_image()
	else:
		img = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	if img.get_width() != 320 or img.get_height() != 240:
		img.resize(320, 240, Image.INTERPOLATE_NEAREST)
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	_rec_frames.append(img)


func _finish_demo_recording() -> void:
	var gid := _rec_game_id
	var frames := _rec_frames.duplicate()
	var raw_audio: AudioStreamWAV = null
	if _audio_rec != null and _audio_rec.is_recording_active():
		_audio_rec.set_recording_active(false)
		raw_audio = _audio_rec.get_recording()
	_rec_active = false
	_rec_game_id = ""
	_rec_frames.clear()
	if frames.is_empty():
		return
	var abs_dir := ProjectSettings.globalize_path(DEMO_DIR)
	var abs_pages: Array[String] = []
	for p in DEMO_PAGES:
		abs_pages.append(ProjectSettings.globalize_path(_demo_page_path(gid, p)))
	var abs_ogg := ProjectSettings.globalize_path(_demo_ogg_path(gid))
	var abs_wav := ProjectSettings.globalize_path(_demo_wav_path(gid))
	if _rec_save_thread != null and _rec_save_thread.is_started():
		_rec_save_thread.wait_to_finish()
	show_toast("SAVING DEMO...", P8.YELLOW, 15.0)
	_rec_save_thread = Thread.new()
	_rec_save_thread.start(_save_demo_worker.bind(frames, raw_audio, abs_dir, abs_pages, abs_ogg, abs_wav))


func _save_demo_worker(frames: Array, raw_audio: AudioStreamWAV, abs_dir: String, abs_pages: Array[String], abs_ogg: String, abs_wav: String) -> void:
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var err := OK
	for p in DEMO_PAGES:
		var sheet := Image.create(320 * DEMO_COLS, 240 * DEMO_ROWS, false, Image.FORMAT_RGB8)
		sheet.fill(P8.BLACK)
		var base_idx := p * DEMO_FRAMES_PER_PAGE
		for local_i in DEMO_FRAMES_PER_PAGE:
			var fi := base_idx + local_i
			if fi >= frames.size():
				break
			var col := local_i % DEMO_COLS
			var row := int(float(local_i) / float(DEMO_COLS))
			sheet.blit_rect(frames[fi], Rect2i(0, 0, 320, 240), Vector2i(col * 320, row * 240))
		var page_err := sheet.save_png(abs_pages[p])
		if page_err != OK:
			err = page_err
	if raw_audio != null and raw_audio.data.size() > 0:
		var tmp_wav := abs_ogg + ".tmp.wav"
		if raw_audio.save_to_wav(tmp_wav) == OK:
			var out := []
			var code := OS.execute("ffmpeg", ["-y", "-i", tmp_wav, "-ac", "1", "-ar", "22050", "-c:a", "libvorbis", "-q:a", "3", abs_ogg], out, true)
			if code == 0 and FileAccess.file_exists(abs_ogg):
				DirAccess.remove_absolute(tmp_wav)
				if FileAccess.file_exists(abs_wav):
					DirAccess.remove_absolute(abs_wav)
			else:
				# Fallback to WAV if ffmpeg is unavailable
				DirAccess.rename_absolute(tmp_wav, abs_wav)
	call_deferred("_on_demo_saved", err)


func _on_demo_saved(err: int) -> void:
	if _rec_save_thread != null and _rec_save_thread.is_started():
		_rec_save_thread.wait_to_finish()
		_rec_save_thread = null
	if err == OK:
		play_ui("confirm")
		show_toast("RECORDING COMPLETE", P8.GREEN, 2.4)
	else:
		play_ui("back")
		show_toast("RECORDING FAILED", P8.RED, 2.4)


func start_demo_preview(game_id: String) -> void:
	var pages := load_demo_pages(game_id)
	if pages.is_empty():
		show_toast("NO DEMO FOUND", P8.RED, 1.8)
		return
	play_ui("confirm")
	_demo_preview_pages = pages
	_demo_preview_t = 0.0
	if _debug_panel != null:
		_debug_panel.visible = false
	_pause_panel.visible = false
	_demo_preview_layer.visible = true
	play_demo_audio(game_id)
	_demo_preview_layer.queue_redraw()


func _close_demo_preview() -> void:
	stop_demo_audio()
	play_ui("back")
	_demo_preview_layer.visible = false
	_demo_preview_pages.clear()
	if _debug_panel != null:
		_debug_panel.visible = true
		if _debug_buttons.size() > 0:
			_debug_buttons[0].grab_focus()


func draw_demo_frame(canvas: CanvasItem, pages: Array[Texture2D], t: float) -> void:
	if pages.is_empty():
		return
	var frame := clampi(int(floorf(t * DEMO_FPS)), 0, DEMO_TOTAL_FRAMES - 1)
	var page_idx := clampi(int(float(frame) / float(DEMO_FRAMES_PER_PAGE)), 0, pages.size() - 1)
	var local_i := frame % DEMO_FRAMES_PER_PAGE
	var col := local_i % DEMO_COLS
	var row := int(float(local_i) / float(DEMO_COLS))
	var src := Rect2(col * 320, row * 240, 320, 240)
	canvas.draw_texture_rect_region(pages[page_idx], Rect2(0, 0, 320, 240), src)


func _draw_demo_preview() -> void:
	if _demo_preview_layer == null or _demo_preview_pages.is_empty():
		return
	draw_demo_frame(_demo_preview_layer, _demo_preview_pages, _demo_preview_t)


func _draw_toast_overlay() -> void:
	if _toast_canvas == null:
		return
	var font := _toast_canvas.get_theme_default_font()
	if _rec_active:
		var rem := maxf(0.0, float(DEMO_TOTAL_FRAMES - _rec_frames.size()) / DEMO_FPS)
		var box := Rect2(242, 4, 74, 14)
		_toast_canvas.draw_rect(box, P8.BLACK, true)
		_toast_canvas.draw_rect(box, P8.RED, false, 1.0)
		var dot_on := int(floorf(Time.get_ticks_msec() / 250.0)) % 2 == 0
		if dot_on:
			_toast_canvas.draw_rect(Rect2(246, 9, 4, 4), P8.RED, true)
		_toast_canvas.draw_string(font, Vector2(253, 14), "REC %.1f" % rem, HORIZONTAL_ALIGNMENT_LEFT, 60, 8, P8.WHITE)
	if _toast_timer > 0.0 and _toast_text != "":
		var tw := clampf(float(_toast_text.length() * 8 + 24), 120.0, 280.0)
		var tx := roundf((320.0 - tw) * 0.5)
		var box := Rect2(tx, 210, tw, 20)
		_toast_canvas.draw_rect(box, P8.BLACK, true)
		_toast_canvas.draw_rect(box, _toast_color, false, 2.0)
		_toast_canvas.draw_string(font, Vector2(tx, 223), _toast_text, HORIZONTAL_ALIGNMENT_CENTER, tw, 8, P8.WHITE)


# --- Debug-Only Live Gamepad Tester (F2 or Debug Menu) ---

func _open_pad_tester() -> void:
	if _pad_test_layer == null:
		return
	_pad_last_event = "PRESS ANY BUTTON OR STICK..."
	if _debug_panel != null:
		_debug_panel.visible = false
	_pause_panel.visible = false
	_pad_test_layer.visible = true
	_pause_layer.visible = true
	_pad_test_layer.queue_redraw()


func _close_pad_tester() -> void:
	if _pad_test_layer == null:
		return
	_pad_test_layer.visible = false
	if get_tree().paused and _debug_panel != null:
		_debug_panel.visible = true
		if _debug_buttons.size() > 0:
			_debug_buttons[0].grab_focus()
	else:
		_pause_layer.visible = false


func _draw_pad_tester() -> void:
	if _pad_test_layer == null:
		return
	var font := _pad_test_layer.get_theme_default_font()
	var box := Rect2(8, 8, 304, 224)
	_pad_test_layer.draw_rect(box, P8.BLACK, true)
	_pad_test_layer.draw_rect(box, P8.YELLOW, false, 2.0)
	_pad_test_layer.draw_string(font, Vector2(14, 24), "GAMEPAD DIAGNOSTICS (ESC/F2:EXIT)", HORIZONTAL_ALIGNMENT_LEFT, 292, 8, P8.YELLOW)

	var pads := Input.get_connected_joypads()
	var y := 40.0
	if pads.is_empty():
		_pad_test_layer.draw_string(font, Vector2(14, y), "NO JOYPADS DETECTED BY GODOT", HORIZONTAL_ALIGNMENT_LEFT, 292, 8, P8.RED)
		y += 14.0
	else:
		for dev in pads:
			var jname := Input.get_joy_name(dev).substr(0, 26)
			var known := "MAPPED" if Input.is_joy_known(dev) else "UNMAPPED!"
			var guid := Input.get_joy_guid(dev)
			_pad_test_layer.draw_string(font, Vector2(14, y), "#%d %s [%s]" % [dev, jname, known], HORIZONTAL_ALIGNMENT_LEFT, 292, 8, P8.GREEN if Input.is_joy_known(dev) else P8.ORANGE)
			y += 10.0
			_pad_test_layer.draw_string(font, Vector2(20, y), "GUID: %s" % guid, HORIZONTAL_ALIGNMENT_LEFT, 286, 8, P8.LIGHT_GRAY)
			y += 12.0
			if y > 140.0:
				break

	_pad_test_layer.draw_line(Vector2(14, 152), Vector2(306, 152), P8.DARK_BLUE, 1.0)
	_pad_test_layer.draw_string(font, Vector2(14, 166), "LAST INPUT:", HORIZONTAL_ALIGNMENT_LEFT, 292, 8, P8.PINK)
	_pad_test_layer.draw_string(font, Vector2(14, 178), _pad_last_event, HORIZONTAL_ALIGNMENT_LEFT, 292, 8, P8.WHITE)

	var st := get_left_stick()
	var acts := ""
	if Input.is_action_pressed("arcade_a"): acts += "A "
	if Input.is_action_pressed("arcade_b"): acts += "B "
	if Input.is_action_pressed("arcade_start"): acts += "START "
	if Input.is_action_pressed("arcade_up"): acts += "UP "
	if Input.is_action_pressed("arcade_down"): acts += "DN "
	if Input.is_action_pressed("arcade_left"): acts += "LT "
	if Input.is_action_pressed("arcade_right"): acts += "RT "
	_pad_test_layer.draw_string(font, Vector2(14, 198), "L-STICK: %.2f, %.2f" % [st.x, st.y], HORIZONTAL_ALIGNMENT_LEFT, 292, 8, P8.BLUE)
	_pad_test_layer.draw_string(font, Vector2(14, 212), "ACTIONS: %s" % (acts if acts != "" else "(NONE)"), HORIZONTAL_ALIGNMENT_LEFT, 292, 8, P8.GREEN)
