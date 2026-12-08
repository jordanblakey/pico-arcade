extends SceneTree

const SAVE_PATH := "user://arcade_save.json"
const BACKUP_PATH := "user://arcade_save.json.test-backup"

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var had_save := FileAccess.file_exists(SAVE_PATH)
	if had_save:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(BACKUP_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	ArcadeManager.call("_load_save_data")
	_check(ArcadeManager.get_profiles().size() == 3, "default profiles have three slots")
	_check(ArcadeManager.get_hub_sort() == "year", "default hub sort is year")

	ArcadeManager.set_profile(0, " abcd ")
	_check(ArcadeManager.active_initials == "ABC", "profile initials are normalized to three characters")
	ArcadeManager.mark_game_played("pong")
	_check(ArcadeManager.has_played_game("pong"), "played game persists in active profile")
	ArcadeManager.record_score("pong", 1234)
	_check(ArcadeManager.get_best_score("pong") == 1234, "best score persists")
	ArcadeManager.set_hub_sort("score")
	_check(ArcadeManager.get_hub_sort() == "score", "hub sort changes persist")

	FileAccess.open(SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify({
		"profiles": [{"initials": "XYZ"}],
		"leaderboards": {},
		"settings": {"sfx_volume": 50}
	}))
	ArcadeManager.call("_load_save_data")
	_check(ArcadeManager.get_profiles().size() == 3, "legacy profiles are padded to three slots")
	_check(ArcadeManager.get_profiles()[0]["initials"] == "XYZ", "legacy profile data loads")
	_check(ArcadeManager.get_hub_sort() == "year", "missing legacy hub sort uses default")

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