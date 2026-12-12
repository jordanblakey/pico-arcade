extends SceneTree

const SAVE_PATH := "user://arcade_save.json"
const BACKUP_PATH := "user://arcade_save.json.test-backup"
const ARCADE_MANAGER_SCRIPT := preload("res://shared/arcade_manager.gd")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var manager: Node = ARCADE_MANAGER_SCRIPT.new()
	var had_save := FileAccess.file_exists(SAVE_PATH)
	if had_save:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(BACKUP_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	manager.call("_load_save_data")
	_check((manager.call("get_profiles") as Array).size() == 3, "default profiles have three slots")
	_check(str(manager.call("get_hub_sort")) == "year", "default hub sort is year")

	manager.call("set_profile", 0, " abcd ")
	_check(str(manager.get("active_initials")) == "ABC", "profile initials are normalized to three characters")
	manager.call("mark_game_played", "ping")
	_check(bool(manager.call("has_played_game", "ping")), "played game persists in active profile")
	_check(not bool(manager.call("has_played_all_games")), "all-games achievement stays locked until every cabinet is played")
	manager.call("set_profile", 1, "BBB")
	var playable_ids := ArcadeCatalog.get_playable_ids()
	for i in playable_ids.size():
		manager.call("select_profile", i % 2)
		var game_id: String = playable_ids[i]
		manager.call("mark_game_played", game_id)
	_check(not bool(manager.call("has_played_all_games")), "played cabinets split across profiles do not complete the achievement")
	manager.call("select_profile", 0)
	for game_id in playable_ids:
		manager.call("mark_game_played", game_id)
	_check(bool(manager.call("has_played_all_games")), "one profile playing all playable cabinets completes the achievement")
	manager.call("record_score", "ping", 1234)
	_check(int(manager.call("get_best_score", "ping")) == 1234, "best score persists")
	manager.call("set_hub_sort", "score")
	_check(str(manager.call("get_hub_sort")) == "score", "hub sort changes persist")

	FileAccess.open(SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify({
		"profiles": [{"initials": "XYZ"}],
		"leaderboards": {},
		"settings": {"sfx_volume": 50}
	}))
	manager.call("_load_save_data")
	var legacy_profiles: Array = manager.call("get_profiles")
	_check(legacy_profiles.size() == 3, "legacy profiles are padded to three slots")
	_check(legacy_profiles[0]["initials"] == "XYZ", "legacy profile data loads")
	_check(str(manager.call("get_hub_sort")) == "year", "missing legacy hub sort uses default")

	FileAccess.open(SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify({
		"profiles": [{
			"initials": "XYZ",
			"played": ["pong", "blastman", "asteroids", "pong", "breakout", "snake", "invaders", "xalaga", "barrelrun"],
			"playtime": {"pong": 10.0, "ping": 3.0, "blastman": 15.0}
		}],
		"leaderboards": {
			"pong": [{"initials": "AAA", "score": 100}],
			"ping": [{"initials": "BBB", "score": 200}]
		},
		"settings": {}
	}))
	manager.call("_load_save_data")
	legacy_profiles = manager.call("get_profiles")
	_check(legacy_profiles[0]["played"] == ["ping", "fusefall", "spacerocks", "brickout", "slither", "astrointruders", "zalaxa", "roborampage"], "legacy played IDs migrate and deduplicate")
	_check(float(legacy_profiles[0]["playtime"]["ping"]) == 13.0, "legacy playtime merges with canonical IDs")
	var legacy_board: Array = manager.call("get_top_scores", "pong")
	_check(legacy_board.is_empty(), "legacy leaderboard ID is no longer exposed")
	_check(manager.call("get_best_score", "ping") == 200, "legacy and canonical leaderboard entries merge")
	_check(str(ArcadeCatalog.get_entry("blastman").get("id", "")) == "fusefall", "catalog resolves legacy IDs")

	_cleanup(had_save)
	if _failures.is_empty():
		print("Save smoke check passed")
		quit(0)
		return

	for failure in _failures:
		push_error(failure)
	quit(1)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures.append(description)


func _cleanup(had_save: bool) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	if had_save:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(BACKUP_PATH), ProjectSettings.globalize_path(SAVE_PATH))
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BACKUP_PATH))