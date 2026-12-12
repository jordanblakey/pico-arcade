extends Node

signal input_mode_changed(is_gamepad: bool)

const HUB_SCENE := "res://hub/arcade_hub.tscn"
const P8 := preload("res://shared/pico8.gd")
const CRT_SHADER := preload("res://shared/crt.gdshader")
const CRT_WEB_SHADER := preload("res://shared/crt_web.gdshader")
const SAVE_PATH := "user://arcade_save.json"
const STEAM_APP_ID := 5835070
const STEAM_ACHIEVEMENT_PLAY_ALL_GAMES := "PLAY_ALL_GAMES"
const STEAM_ACHIEVEMENT_SDK_TEST := "STEAM_SDK_TEST"
const STEAM_API_INIT_RESULT_OK := 0
const STEAM_RESULT_OK := 1
const MAX_PROFILES := 3
const MAX_TOP_SCORES := 3
const SFX_STEPS := [100, 75, 50, 25, 0]
const DEMO_FPS := DemoManager.DEMO_FPS
const DEMO_TOTAL_FRAMES := DemoManager.DEMO_TOTAL_FRAMES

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
	"settings": {"sfx_volume": 100, "fullscreen": true, "fullscreen_configured": false},
}

var _pause_layer: CanvasLayer
var _pause_vp: SubViewport
var _pause_display: TextureRect
var _pause_panel: PanelContainer
var _options_panel: PanelContainer
var _credits_panel: PanelContainer
var _credits_scroll: ScrollContainer
var _credits_back_btn: Button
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
var _display_btn: Button
var _options_btn: Button
var _options_back_btn: Button
var _credits_btn: Button
var _debug_stage_btn: Button
var _hub_btn: Button
var _stick_dir := 0
var _audio: ArcadeAudio
var _demos: DemoManager
var _steam_api: Object
var _steam_initialized := false
var _steam_play_all_games_synced := false
var _steam_sdk_test_synced := false
var _steam_grant_confirmation := false
var _steam_reset_confirmation := false
var _last_game_id := ""
var _playtime_gid := ""
var _playtime_accum := 0.0

# Demo preview and non-blocking toast / in-CRT bezel hint overlay
var _toast_layer: CanvasLayer
var _toast_vp: SubViewport
var _toast_canvas: Control
var _toast_text := ""
var _toast_color: Color = P8.GREEN
var _toast_timer := 0.0

var _demo_preview_layer: Control
var _demo_preview_pages: Array[Texture2D] = []
var _demo_preview_t := 0.0
var _bezel_label_ref: Label = null
var _bezel_panel: PanelContainer = null
var _bezel_bar: HBoxContainer = null
var _bezel_last_text := ""

# Debug-only live Gamepad Tester overlay (F2 or Debug Menu)
var _pad_test_layer: Control = null
var _pad_last_event := "PRESS ANY BUTTON OR STICK..."


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_arcade_inputs()
	_load_save_data()
	_audio = ArcadeAudio.new()
	add_child(_audio)
	_demos = DemoManager.new()
	_demos.recording_saving.connect(func() -> void: show_toast("SAVING DEMO...", P8.YELLOW, 15.0))
	_demos.recording_finished.connect(func(ok: bool) -> void:
		play_ui("confirm" if ok else "back")
		show_toast("RECORDING COMPLETE" if ok else "RECORDING FAILED", P8.GREEN if ok else P8.RED, 2.4)
	)
	add_child(_demos)
	_build_pause_menu()
	_build_toast_overlay()
	_apply_audio_settings()
	_apply_display_settings()
	_build_crt_overlay()
	_initialize_steam()


func play_ui(kind: String) -> void:
	if _audio != null:
		_audio.play_ui(kind)


func play_podium_fanfare(game_id: String, rank: int) -> void:
	if _audio != null:
		_audio.play_podium_fanfare(game_id, rank)


func play_gameover_jingle(game_id: String) -> void:
	if _audio != null:
		_audio.play_gameover_jingle(game_id)


# --- Universal NES-Style Input Map Registration ---

func _register_arcade_inputs() -> void:
	_bind_action("arcade_up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP])
	_bind_action("arcade_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN])
	_bind_action("arcade_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT])
	_bind_action("arcade_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT])
	_bind_action("arcade_a", [KEY_Z, KEY_SPACE, KEY_ENTER], [JOY_BUTTON_A])
	_bind_action("arcade_b", [KEY_X, KEY_SHIFT], [JOY_BUTTON_B])
	_bind_action("arcade_start", [KEY_ESCAPE, KEY_P, KEY_TAB], [JOY_BUTTON_START, JOY_BUTTON_BACK])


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
	_try_unlock_play_all_games()


func has_played_all_games() -> bool:
	var playable_ids := ArcadeCatalog.get_playable_ids()
	if playable_ids.is_empty():
		return false

	for profile_value in _save_data["profiles"]:
		if not profile_value is Dictionary:
			continue
		var played: Variant = profile_value.get("played", [])
		if not played is Array:
			continue
		var profile_has_played_all := true
		for game_id in playable_ids:
			if not played.has(game_id):
				profile_has_played_all = false
				break
		if profile_has_played_all:
			return true
	return false


func _initialize_steam() -> void:
	if not Engine.has_singleton("Steam"):
		_steam_debug("GodotSteam extension is unavailable; Steam features are disabled")
		return

	_steam_api = Engine.get_singleton("Steam")
	_steam_debug("GodotSteam %s detected" % _steam_api.call("get_godotsteam_version"))
	if not bool(_steam_api.call("isSteamRunning")):
		_steam_debug("Steam client is not running; achievements are unavailable")
		_steam_api = null
		return

	_steam_debug("Initializing Steamworks for app %d" % STEAM_APP_ID)
	var response_value: Variant = _steam_api.call("steamInitEx", STEAM_APP_ID, true)
	if not response_value is Dictionary:
		push_warning("Steamworks initialization returned an invalid response")
		_steam_debug("steamInitEx returned a non-dictionary response")
		_steam_api = null
		return

	var response: Dictionary = response_value
	var status := int(response.get("status", -1))
	if status != STEAM_API_INIT_RESULT_OK:
		var details := str(response.get("verbal", "No details"))
		push_warning("Steamworks initialization failed (%d): %s" % [status, details])
		_steam_debug("steamInitEx failed: status=%d details=%s" % [status, details])
		_steam_api = null
		return

	_steam_initialized = true
	_steam_debug("Steamworks initialized successfully for app %d" % STEAM_APP_ID)
	if not _steam_api.has_signal("user_stats_stored"):
		push_warning("GodotSteam does not expose the user_stats_stored callback")
	elif _steam_api.connect("user_stats_stored", _on_steam_user_stats_stored) != OK:
		push_warning("Could not connect to the Steam user_stats_stored callback")
	else:
		_steam_debug("Connected to user_stats_stored callback")
	_try_unlock_steam_sdk_test()
	_try_unlock_play_all_games()


func _try_unlock_play_all_games() -> void:
	if not _steam_initialized or _steam_play_all_games_synced or not has_played_all_games():
		return

	_steam_play_all_games_synced = _try_unlock_steam_achievement(STEAM_ACHIEVEMENT_PLAY_ALL_GAMES)


func _try_unlock_steam_sdk_test() -> void:
	if not OS.is_debug_build() or not _steam_initialized or _steam_sdk_test_synced:
		return

	_steam_sdk_test_synced = _try_unlock_steam_achievement(STEAM_ACHIEVEMENT_SDK_TEST)


func _try_unlock_steam_achievement(achievement_id: String) -> bool:
	_steam_debug("Checking achievement %s" % achievement_id)
	var achievement_value: Variant = _steam_api.call("getAchievement", achievement_id)
	if not achievement_value is Dictionary:
		push_warning("Steam returned an invalid response for achievement %s" % achievement_id)
		_steam_debug("getAchievement returned an invalid response for %s" % achievement_id)
		return false

	var achievement: Dictionary = achievement_value
	if not bool(achievement.get("ret", false)):
		push_warning("Steam achievement %s is unavailable; verify its API name, published settings, and app access" % achievement_id)
		_steam_debug("Steam does not recognize %s; verify the API name and publish the app's Stats & Achievements settings" % achievement_id)
		return false

	if bool(achievement.get("achieved", false)):
		_steam_debug("Achievement %s is already unlocked" % achievement_id)
	else:
		if not bool(_steam_api.call("setAchievement", achievement_id)):
			push_warning("Steam failed to set achievement %s" % achievement_id)
			_steam_debug("setAchievement failed for %s" % achievement_id)
			return false
		_steam_debug("setAchievement accepted for %s" % achievement_id)

	if not bool(_steam_api.call("storeStats")):
		push_warning("Steam failed to store achievement %s" % achievement_id)
		_steam_debug("storeStats rejected the request for %s" % achievement_id)
		return false
	_steam_debug("storeStats request accepted for %s; waiting for Steam callback" % achievement_id)

	return true


func _on_steam_user_stats_stored(game_id: int, result: int) -> void:
	_steam_debug("user_stats_stored callback: app_id=%d result=%d" % [game_id, result])
	if result != STEAM_RESULT_OK:
		push_warning("Steamworks failed to store stats for app %d (result %d)" % [game_id, result])


func _steam_debug(message: String) -> void:
	if OS.is_debug_build():
		print("[Steamworks] %s" % message)


func _request_steam_achievement_grant() -> void:
	_steam_grant_confirmation = true
	show_toast("CONFIRM TO GRANT ALL STEAM ACHIEVEMENTS", P8.RED, 3.0)
	_open_debug_menu()


func _cancel_steam_achievement_grant() -> void:
	_steam_grant_confirmation = false
	show_toast("STEAM ACHIEVEMENT GRANT CANCELLED", P8.YELLOW)
	_open_debug_menu()


func _request_steam_achievement_reset() -> void:
	_steam_reset_confirmation = true
	show_toast("CONFIRM TO RESET ALL STEAM ACHIEVEMENTS", P8.RED, 3.0)
	_open_debug_menu()


func _cancel_steam_achievement_reset() -> void:
	_steam_reset_confirmation = false
	show_toast("STEAM ACHIEVEMENT RESET CANCELLED", P8.YELLOW)
	_open_debug_menu()


func _grant_all_steam_achievements() -> void:
	_steam_grant_confirmation = false
	_run_bulk_steam_achievement_update(true)


func _reset_all_steam_achievements() -> void:
	_steam_reset_confirmation = false
	_run_bulk_steam_achievement_update(false)


func _run_bulk_steam_achievement_update(unlocked: bool) -> void:
	if not OS.is_debug_build() or not _steam_initialized or _steam_api == null:
		push_warning("Steam achievements can only be changed in a debug build with Steam initialized")
		show_toast("STEAM ACHIEVEMENTS UNAVAILABLE", P8.RED)
		_open_debug_menu()
		return

	var result := _apply_all_steam_achievements(unlocked)
	var achievement_count := int(_steam_api.call("getNumAchievements"))
	if achievement_count <= 0:
		push_warning("Steam returned no achievements; verify published Stats & Achievements settings and app access")
		_steam_debug("getNumAchievements returned %d" % achievement_count)
		show_toast("NO STEAM ACHIEVEMENTS FOUND", P8.RED)
		_open_debug_menu()
		return

	var changed_count := int(result.get("changed", 0))
	var failed_ids: Array[String] = result.get("failures", [])
	_steam_play_all_games_synced = true
	_steam_sdk_test_synced = true
	if changed_count > 0 and not bool(result.get("store_accepted", false)):
		push_warning("Steam rejected the bulk achievement update")
		_steam_debug("storeStats rejected the bulk achievement update")
		show_toast("STEAM ACHIEVEMENT UPDATE FAILED", P8.RED)
		_open_debug_menu()
		return

	if not failed_ids.is_empty():
		push_warning("Steam could not update these achievements: %s" % ", ".join(PackedStringArray(failed_ids)))
		show_toast("PARTIAL UPDATE - CHECK OUTPUT", P8.RED, 3.0)
	elif changed_count == 0:
		show_toast("ACHIEVEMENTS ALREADY %s" % ("UNLOCKED" if unlocked else "RESET"), P8.YELLOW, 3.0)
	else:
		var action := "GRANTING" if unlocked else "RESETTING"
		show_toast("%s ALL ACHIEVEMENTS" % action, P8.YELLOW, 3.0)
	_open_debug_menu()


func _apply_all_steam_achievements(unlocked: bool) -> Dictionary:
	var achievement_count := int(_steam_api.call("getNumAchievements"))
	var changed_count := 0
	var checked_count := 0
	var failed_ids: Array[String] = []

	for index in achievement_count:
		var achievement_id := str(_steam_api.call("getAchievementName", index))
		if achievement_id.is_empty():
			failed_ids.append("INDEX_%d" % index)
			continue

		var achievement_value: Variant = _steam_api.call("getAchievement", achievement_id)
		if not achievement_value is Dictionary:
			failed_ids.append(achievement_id)
			_steam_debug("getAchievement returned an invalid response for %s" % achievement_id)
			continue

		var achievement: Dictionary = achievement_value
		if not bool(achievement.get("ret", false)):
			failed_ids.append(achievement_id)
			_steam_debug("Steam does not recognize achievement %s" % achievement_id)
			continue

		checked_count += 1
		if bool(achievement.get("achieved", false)) == unlocked:
			_steam_debug("Achievement %s is already %s" % [achievement_id, "unlocked" if unlocked else "reset"])
			continue

		var method_name := "setAchievement" if unlocked else "clearAchievement"
		if bool(_steam_api.call(method_name, achievement_id)):
			changed_count += 1
			_steam_debug("%s accepted for %s" % [method_name, achievement_id])
		else:
			failed_ids.append(achievement_id)
			_steam_debug("%s failed for %s" % [method_name, achievement_id])

	var store_accepted := false
	if changed_count > 0:
		store_accepted = bool(_steam_api.call("storeStats"))
		if store_accepted:
			_steam_debug("storeStats accepted for %d achievement changes; waiting for Steam callback" % changed_count)

	return {
		"total": achievement_count,
		"checked": checked_count,
		"changed": changed_count,
		"failures": failed_ids,
		"store_accepted": store_accepted,
	}


func has_played_game(game_id: String) -> bool:
	if game_id == "" or not has_active_profile():
		return false
	var profile: Dictionary = _save_data["profiles"][active_slot]
	var played: Array = profile.get("played", [])
	return played.has(game_id)


func get_playtime(game_id: String) -> float:
	if game_id == "" or not has_active_profile():
		return 0.0
	var profile: Dictionary = _save_data["profiles"][active_slot]
	var pt: Variant = profile.get("playtime", {})
	if pt is Dictionary:
		return float(pt.get(game_id, 0.0))
	return 0.0


func format_playtime(sec: float) -> String:
	var total := int(floorf(maxf(0.0, sec)))
	if total < 60:
		return "%dS" % total
	var mins := int(floorf(float(total) / 60.0))
	if mins < 60:
		return "%dM" % mins
	var hrs := int(floorf(float(mins) / 60.0))
	return "%dH %02dM" % [hrs, mins % 60]


func flush_playtime() -> void:
	if _playtime_gid == "" or _playtime_accum < 1.0 or not has_active_profile():
		_playtime_accum = 0.0
		return
	var profile: Dictionary = _save_data["profiles"][active_slot]
	if not (profile.get("playtime", null) is Dictionary):
		profile["playtime"] = {}
	var pt: Dictionary = profile["playtime"]
	pt[_playtime_gid] = float(pt.get(_playtime_gid, 0.0)) + _playtime_accum
	_playtime_accum = 0.0
	_write_save_data()


func get_hub_sort() -> String:
	var settings: Dictionary = _save_data.get("settings", {})
	return str(settings.get("hub_sort", "year"))


func set_hub_sort(mode: String) -> void:
	if not (_save_data.get("settings", null) is Dictionary):
		_save_data["settings"] = {"sfx_volume": 100, "fullscreen": true, "fullscreen_configured": false}
	_save_data["settings"]["hub_sort"] = mode
	_write_save_data()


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
	_save_data = {"profiles": [null, null, null], "leaderboards": {}, "settings": {"sfx_volume": 100, "fullscreen": true, "fullscreen_configured": false}}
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
				var settings := {"sfx_volume": 100, "fullscreen": true, "fullscreen_configured": false}
				settings.merge(parsed["settings"], true)
				if not parsed["settings"].has("fullscreen_configured"):
					settings["fullscreen"] = true
				_save_data["settings"] = settings
			_migrate_saved_game_ids()
			_write_save_data()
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
		_save_data["leaderboards"]["spacerocks"] = [{"initials": "ARC", "score": legacy_best}]
	_write_save_data()


func _migrate_saved_game_ids() -> void:
	for profile_value in _save_data["profiles"]:
		if not profile_value is Dictionary:
			continue
		var profile: Dictionary = profile_value
		var played_value: Variant = profile.get("played", [])
		if played_value is Array:
			var migrated_played: Array = []
			for legacy_id in played_value:
				var game_id := ArcadeCatalog.canonical_id(str(legacy_id))
				if not migrated_played.has(game_id):
					migrated_played.append(game_id)
			profile["played"] = migrated_played

		var playtime_value: Variant = profile.get("playtime", {})
		if playtime_value is Dictionary:
			var migrated_playtime: Dictionary = {}
			for legacy_id in playtime_value:
				var game_id := ArcadeCatalog.canonical_id(str(legacy_id))
				migrated_playtime[game_id] = float(migrated_playtime.get(game_id, 0.0)) + float(playtime_value[legacy_id])
			profile["playtime"] = migrated_playtime

	var old_boards: Dictionary = _save_data["leaderboards"]
	var migrated_boards: Dictionary = {}
	for legacy_id in old_boards:
		var game_id := ArcadeCatalog.canonical_id(str(legacy_id))
		var entries: Variant = old_boards[legacy_id]
		if not entries is Array:
			continue
		if not migrated_boards.has(game_id):
			migrated_boards[game_id] = []
		var merged: Array = migrated_boards[game_id]
		for entry in entries:
			if not merged.has(entry):
				merged.append(entry)
	for game_id in migrated_boards:
		var entries: Array = migrated_boards[game_id]
		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("score", 0)) > int(b.get("score", 0))
		)
		migrated_boards[game_id] = entries.slice(0, 3)
	_save_data["leaderboards"] = migrated_boards


func _write_save_data() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_save_data, "\t"))
		f.close()


# --- Pause & Game Over Modal Routing ---

func show_game_over(score: int, best: int, rank: int, on_retry: Callable, delay: float = 0.7) -> void:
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
	# 0. Track active unpaused cartridge playtime (flushes every 15s or on scene exit/pause)
	var active_gid := ""
	var cur_sc := get_tree().current_scene
	if cur_sc != null and cur_sc.scene_file_path != HUB_SCENE and not get_tree().paused and not _gameover_panel.visible:
		active_gid = _active_game_id()
	if active_gid != _playtime_gid:
		flush_playtime()
		_playtime_gid = active_gid
	elif active_gid != "":
		_playtime_accum += delta
		if _playtime_accum >= 15.0:
			flush_playtime()

	# 0b. Auto-upgrade active cartridge's bottom bezel ControlsLabel with subtle pixel InputIcons
	_sync_bezel_hint_bar()

	# 1. Non-blocking 60 FPS demo recording capture
	var is_rec := _demos != null and _demos.rec_active
	if is_rec:
		_demos.step_recording(delta, HUB_SCENE)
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
		_toast_layer.visible = (_demos != null and _demos.rec_active) or _toast_timer > 0.0 or show_bezel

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
			if _demos != null:
				_demos.restart_audio()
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


func notify_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		active_joy_device = event.device
		if not using_gamepad:
			using_gamepad = true
			input_mode_changed.emit(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.28:
		active_joy_device = event.device
		if not using_gamepad:
			using_gamepad = true
			input_mode_changed.emit(true)
	elif (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventMouseMotion and event.relative.length() > 3.0):
		if using_gamepad:
			using_gamepad = false
			input_mode_changed.emit(false)


func _input(event: InputEvent) -> void:
	notify_input(event)

	# Debug-only F2 hotkey toggles live Gamepad Tester anywhere (even on Hub / Title Screen)
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F2:
		get_viewport().set_input_as_handled()
		if _pad_test_layer != null and _pad_test_layer.visible:
			_close_pad_tester()
		else:
			_open_pad_tester()
		return

	# Toggle Fullscreen on F11 (works on Desktop & WebGL inside user gesture)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		get_viewport().set_input_as_handled()
		_toggle_fullscreen(false)
		return

	# Live Gamepad Tester captures all inputs to display raw device/button/axis diagnostics
	if _pad_test_layer != null and _pad_test_layer.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_P, KEY_TAB]:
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

	if _credits_panel != null and _credits_panel.visible:
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
			get_viewport().set_input_as_handled()
			var dir := -1 if event.axis_value < -0.55 else (1 if event.axis_value > 0.55 else 0)
			if dir != 0 and dir != _stick_dir:
				_scroll_credits(dir)
			if absf(event.axis_value) < 0.3 or dir != 0:
				_stick_dir = dir
			return
		if event.is_action_pressed("arcade_b") or event.is_action_pressed("arcade_start"):
			get_viewport().set_input_as_handled()
			_close_credits()
		elif event.is_action_pressed("arcade_a"):
			get_viewport().set_input_as_handled()
			var focused := _pause_vp.gui_get_focus_owner()
			if focused is BaseButton:
				focused.pressed.emit()
		elif event.is_action_pressed("arcade_up"):
			get_viewport().set_input_as_handled()
			_scroll_credits(-1)
		elif event.is_action_pressed("arcade_down"):
			get_viewport().set_input_as_handled()
			_scroll_credits(1)
		return

	if _options_panel != null and _options_panel.visible:
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
			get_viewport().set_input_as_handled()
			var dir := -1 if event.axis_value < -0.55 else (1 if event.axis_value > 0.55 else 0)
			if dir != 0 and dir != _stick_dir:
				_move_options_focus(dir)
			if absf(event.axis_value) < 0.3 or dir != 0:
				_stick_dir = dir
			return
		if event.is_action_pressed("arcade_b") or event.is_action_pressed("arcade_start"):
			get_viewport().set_input_as_handled()
			_close_options()
		elif event.is_action_pressed("arcade_a"):
			get_viewport().set_input_as_handled()
			var focused := _pause_vp.gui_get_focus_owner()
			if focused is BaseButton:
				focused.pressed.emit()
		elif event.is_action_pressed("arcade_up"):
			get_viewport().set_input_as_handled()
			_move_options_focus(-1)
		elif event.is_action_pressed("arcade_down"):
			get_viewport().set_input_as_handled()
			_move_options_focus(1)
		elif event.is_action_pressed("arcade_left") or event.is_action_pressed("arcade_right"):
			get_viewport().set_input_as_handled()
			var step_dir := -1 if event.is_action_pressed("arcade_left") else 1
			var focused := _pause_vp.gui_get_focus_owner()
			if focused == _audio_btn:
				_cycle_sfx_volume(step_dir)
			elif focused == _display_btn:
				_toggle_fullscreen()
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
	if _options_panel != null:
		_options_panel.visible = false
	if _credits_panel != null:
		_credits_panel.visible = false

	get_tree().paused = true
	_gameover_panel.visible = false
	_pause_panel.visible = true
	_pause_layer.visible = true
	_resume_btn.grab_focus()
	play_ui("pause")


func _clear_modal_actions() -> void:
	Input.action_release("arcade_a")
	Input.action_release("arcade_b")
	Input.action_release("arcade_start")


func _resume_game() -> void:
	play_ui("back")
	_clear_modal_actions()
	_pause_panel.visible = false
	if _options_panel != null:
		_options_panel.visible = false
	if _credits_panel != null:
		_credits_panel.visible = false
	if _debug_panel != null:
		_debug_panel.visible = false
	_pause_layer.visible = false
	await get_tree().process_frame
	_clear_modal_actions()
	get_tree().paused = false


func _return_to_hub() -> void:
	play_ui("back")
	_clear_modal_actions()
	_go_pending = false
	_go_pending_data.clear()
	_pause_panel.visible = false
	if _options_panel != null:
		_options_panel.visible = false
	if _credits_panel != null:
		_credits_panel.visible = false
	if _debug_panel != null:
		_debug_panel.visible = false
	_gameover_panel.visible = false
	_clear_gameover_fx()
	_pause_layer.visible = false
	get_tree().paused = false
	get_tree().change_scene_to_file(HUB_SCENE)


func _retry_from_gameover() -> void:
	play_ui("confirm")
	_clear_modal_actions()
	_gameover_panel.visible = false
	_clear_gameover_fx()
	_pause_layer.visible = false
	await get_tree().process_frame
	_clear_modal_actions()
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
	var buttons: Array[Button] = [_resume_btn, _options_btn]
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


func _open_options() -> void:
	play_ui("confirm")
	_pause_panel.visible = false
	_options_panel.visible = true
	_audio_btn.grab_focus()


func _close_options() -> void:
	play_ui("back")
	_options_panel.visible = false
	_pause_panel.visible = true
	_options_btn.grab_focus()


func _move_options_focus(dir: int) -> void:
	var buttons: Array[Button] = [_audio_btn]
	if _display_btn.visible:
		buttons.append(_display_btn)
	buttons.append(_credits_btn)
	buttons.append(_options_back_btn)
	var focused := _pause_vp.gui_get_focus_owner()
	var idx := buttons.find(focused)
	if idx == -1:
		buttons[0].grab_focus()
	else:
		buttons[(idx + dir + buttons.size()) % buttons.size()].grab_focus()
		play_ui("move")


func _open_credits() -> void:
	play_ui("confirm")
	_options_panel.visible = false
	_credits_panel.visible = true
	_credits_scroll.scroll_vertical = 0
	_credits_back_btn.grab_focus()


func _close_credits() -> void:
	play_ui("back")
	_credits_panel.visible = false
	_options_panel.visible = true
	_credits_btn.grab_focus()


func _scroll_credits(direction: int) -> void:
	_credits_scroll.scroll_vertical = maxi(0, _credits_scroll.scroll_vertical + direction * 16)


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
	if _steam_initialized:
		if _steam_reset_confirmation:
			_add_debug_btn("RESET ALL?", _reset_all_steam_achievements)
			_add_debug_btn("CANCEL", _cancel_steam_achievement_reset)
		elif _steam_grant_confirmation:
			_add_debug_btn("GRANT ALL?", _grant_all_steam_achievements)
			_add_debug_btn("CANCEL", _cancel_steam_achievement_grant)
		else:
			_add_debug_btn("GRANT ALL STEAM", _request_steam_achievement_grant)
			_add_debug_btn("RESET ACHIEVEMENTS", _request_steam_achievement_reset)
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
	_steam_grant_confirmation = false
	_steam_reset_confirmation = false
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
	var settings: Dictionary = _save_data.get("settings", {"sfx_volume": 100, "fullscreen": true})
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
	var settings: Dictionary = _save_data.get("settings", {"sfx_volume": 100, "fullscreen": true})
	var vol := int(settings.get("sfx_volume", 100))
	AudioServer.set_bus_mute(0, vol <= 0)
	if vol > 0:
		AudioServer.set_bus_volume_db(0, linear_to_db(float(vol) / 100.0))
	if _audio_btn != null:
		_audio_btn.text = "SFX: MUTE" if vol <= 0 else "SFX: %d%%" % vol


func _apply_display_settings() -> void:
	var settings: Dictionary = _save_data.get("settings", {})
	if settings.has("fullscreen") and DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(settings["fullscreen"]) else DisplayServer.WINDOW_MODE_WINDOWED
		DisplayServer.window_set_mode(mode)
	_update_display_btn()


func _update_display_btn() -> void:
	if _display_btn == null:
		return
	var is_fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	_display_btn.text = "FULLSCREEN: ON" if is_fullscreen else "FULLSCREEN: OFF"


func _toggle_fullscreen(play_sound: bool = true) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var is_fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	var next_fullscreen := not is_fullscreen
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if next_fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)
	var settings: Dictionary = _save_data.get("settings", {"sfx_volume": 100, "fullscreen": true, "fullscreen_configured": false})
	settings["fullscreen"] = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	settings["fullscreen_configured"] = true
	_save_data["settings"] = settings
	_write_save_data()
	_update_display_btn()
	if play_sound:
		play_ui("confirm")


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
	var is_rec := _demos != null and _demos.rec_active
	var should_show := lbl.visible and lbl.text != "" and not _pause_layer.visible and not is_rec and _toast_timer <= 0.0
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

	_options_panel = PanelContainer.new()
	_options_panel.custom_minimum_size = Vector2(276, 176)
	_options_panel.visible = false
	var options_style := StyleBoxFlat.new()
	options_style.bg_color = P8.BLACK
	options_style.border_color = P8.PINK
	options_style.set_border_width_all(2)
	options_style.content_margin_left = 10
	options_style.content_margin_right = 10
	options_style.content_margin_top = 10
	options_style.content_margin_bottom = 10
	_options_panel.add_theme_stylebox_override("panel", options_style)
	center.add_child(_options_panel)

	var options_vbox := VBoxContainer.new()
	options_vbox.add_theme_constant_override("separation", 6)
	_options_panel.add_child(options_vbox)

	var options_title := Label.new()
	options_title.text = "OPTIONS"
	options_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	options_title.add_theme_font_size_override("font_size", 16)
	options_title.add_theme_color_override("font_color", P8.PINK)
	options_vbox.add_child(options_title)

	_audio_btn = Button.new()
	_audio_btn.text = "SFX: 100%"
	_audio_btn.custom_minimum_size = Vector2(0, 20)
	_audio_btn.pressed.connect(_cycle_sfx_volume.bind(1))
	options_vbox.add_child(_audio_btn)

	_display_btn = Button.new()
	_display_btn.custom_minimum_size = Vector2(0, 20)
	_display_btn.pressed.connect(_toggle_fullscreen)
	options_vbox.add_child(_display_btn)

	_credits_btn = Button.new()
	_credits_btn.text = "CREDITS & LICENSES"
	_credits_btn.custom_minimum_size = Vector2(0, 20)
	_credits_btn.pressed.connect(_open_credits)
	options_vbox.add_child(_credits_btn)

	_options_back_btn = Button.new()
	_options_back_btn.text = "BACK TO PAUSE"
	_options_back_btn.custom_minimum_size = Vector2(0, 18)
	_options_back_btn.pressed.connect(_close_options)
	options_vbox.add_child(_options_back_btn)
	_update_display_btn()

	_credits_panel = PanelContainer.new()
	_credits_panel.custom_minimum_size = Vector2(300, 218)
	_credits_panel.visible = false
	var credits_style := StyleBoxFlat.new()
	credits_style.bg_color = P8.BLACK
	credits_style.border_color = P8.GREEN
	credits_style.set_border_width_all(2)
	credits_style.content_margin_left = 8
	credits_style.content_margin_right = 8
	credits_style.content_margin_top = 8
	credits_style.content_margin_bottom = 8
	_credits_panel.add_theme_stylebox_override("panel", credits_style)
	center.add_child(_credits_panel)

	var credits_vbox := VBoxContainer.new()
	credits_vbox.add_theme_constant_override("separation", 4)
	_credits_panel.add_child(credits_vbox)

	var credits_title := Label.new()
	credits_title.text = "CREDITS & LICENSES"
	credits_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits_title.add_theme_font_size_override("font_size", 16)
	credits_title.add_theme_color_override("font_color", P8.GREEN)
	credits_vbox.add_child(credits_title)

	_credits_scroll = ScrollContainer.new()
	_credits_scroll.custom_minimum_size = Vector2(278, 156)
	_credits_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	credits_vbox.add_child(_credits_scroll)

	var credits_text := RichTextLabel.new()
	credits_text.fit_content = true
	credits_text.scroll_active = false
	credits_text.custom_minimum_size.x = 270
	credits_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credits_text.add_theme_font_size_override("normal_font_size", 8)
	credits_text.add_theme_color_override("default_color", P8.WHITE)
	credits_text.text = "PICO ARCADE\nCopyright (c) 2026 Jordan Blakey\nAll Rights Reserved.\n\nGODOT ENGINE\nCopyright (c) 2014-present Godot Engine contributors.\nCopyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.\nLicensed under the MIT License.\n\nSILKSCREEN FONT\nSilkscreen by Jason Kottke (2022).\nSIL Open Font License 1.1.\n\nMUSIC\nMenuet in B Minor, BWV 814 by Johann Sebastian Bach (c. 1722).\nPublic domain.\n\nFull license terms are included in LICENSE and THIRD_PARTY_LICENSES.md."
	_credits_scroll.add_child(credits_text)

	_credits_back_btn = Button.new()
	_credits_back_btn.text = "BACK TO OPTIONS"
	_credits_back_btn.custom_minimum_size = Vector2(0, 18)
	_credits_back_btn.pressed.connect(_close_credits)
	credits_vbox.add_child(_credits_back_btn)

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

	_options_btn = Button.new()
	_options_btn.text = "OPTIONS >"
	_options_btn.custom_minimum_size = Vector2(0, 20)
	_options_btn.pressed.connect(_open_options)
	vbox.add_child(_options_btn)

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


func show_toast(msg: String, border_col: Color = P8.GREEN, duration: float = 2.4) -> void:
	_toast_text = msg
	_toast_color = border_col
	_toast_timer = duration
	if _toast_layer != null:
		_toast_layer.visible = true
	if _toast_canvas != null:
		_toast_canvas.queue_redraw()


# --- Demo Manager Delegation (preserves public ArcadeManager API) ---

func play_demo_audio(game_id: String) -> void:
	if _demos != null:
		_demos.play_audio(game_id)


func stop_demo_audio() -> void:
	if _demos != null:
		_demos.stop_audio()


func get_demo_audio_time() -> float:
	return _demos.get_audio_time() if _demos != null else -1.0


func has_demo(game_id: String) -> bool:
	return _demos.has_demo(game_id) if _demos != null else false


func load_demo_pages(game_id: String) -> Array[Texture2D]:
	return _demos.load_demo_pages(game_id) if _demos != null else []


func get_available_demos() -> Array[String]:
	return _demos.get_available_demos() if _demos != null else []


func next_attract_demo() -> String:
	return _demos.next_attract_demo() if _demos != null else ""


func start_demo_recording(game_id: String) -> void:
	if game_id == "" or _demos == null:
		return
	_resume_game()
	_demos.start_recording(game_id)
	if _toast_layer != null:
		_toast_layer.visible = true
	if _toast_canvas != null:
		_toast_canvas.queue_redraw()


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
	DemoManager.draw_frame(canvas, pages, t)


func _draw_demo_preview() -> void:
	if _demo_preview_layer == null or _demo_preview_pages.is_empty():
		return
	draw_demo_frame(_demo_preview_layer, _demo_preview_pages, _demo_preview_t)


func _draw_toast_overlay() -> void:
	if _toast_canvas == null:
		return
	var font := _toast_canvas.get_theme_default_font()
	if _demos != null and _demos.rec_active:
		var rem := _demos.remaining_record_seconds()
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
