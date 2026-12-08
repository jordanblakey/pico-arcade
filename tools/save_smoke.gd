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
	manager.call("mark_game_played", "pong")
	_check(bool(manager.call("has_played_game", "pong")), "played game persists in active profile")
	manager.call("record_score", "pong", 1234)
	_check(int(manager.call("get_best_score", "pong")) == 1234, "best score persists")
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