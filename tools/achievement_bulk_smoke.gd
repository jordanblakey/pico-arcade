extends SceneTree

const ARCADE_MANAGER_SCRIPT := preload("res://shared/arcade_manager.gd")

var _failures: Array[String] = []


class FakeSteamApi extends RefCounted:
	var names: Array[String] = ["PLAY_ALL_GAMES", "STEAM_SDK_TEST", "EXTRA_TEST"]
	var achievements: Dictionary = {}
	var store_calls := 0

	func getNumAchievements() -> int:
		return names.size()

	func getAchievementName(index: int) -> String:
		return names[index]

	func getAchievement(achievement_id: String) -> Dictionary:
		return {"ret": names.has(achievement_id), "achieved": bool(achievements.get(achievement_id, false))}

	func setAchievement(achievement_id: String) -> bool:
		if not names.has(achievement_id):
			return false
		achievements[achievement_id] = true
		return true

	func clearAchievement(achievement_id: String) -> bool:
		if not names.has(achievement_id):
			return false
		achievements[achievement_id] = false
		return true

	func storeStats() -> bool:
		store_calls += 1
		return true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var manager: Node = ARCADE_MANAGER_SCRIPT.new()
	var fake := FakeSteamApi.new()
	manager.set("_steam_api", fake)

	var unlock_result: Dictionary = manager.call("_apply_all_steam_achievements", true)
	_check(int(unlock_result.get("total", 0)) == 3, "all Steamworks achievements are enumerated")
	_check(int(unlock_result.get("changed", 0)) == 3, "all locked achievements are unlocked")
	_check(bool(unlock_result.get("store_accepted", false)), "unlock batch is stored once")
	_check(fake.store_calls == 1, "unlock batch makes one storeStats call")

	var unlock_again: Dictionary = manager.call("_apply_all_steam_achievements", true)
	_check(int(unlock_again.get("changed", 0)) == 0, "granting already unlocked achievements is idempotent")
	_check(fake.store_calls == 1, "unchanged unlock batch does not store stats")

	var reset_result: Dictionary = manager.call("_apply_all_steam_achievements", false)
	_check(int(reset_result.get("changed", 0)) == 3, "all unlocked achievements are reset")
	_check(bool(reset_result.get("store_accepted", false)), "reset batch is stored once")
	_check(fake.store_calls == 2, "reset batch makes one storeStats call")

	var reset_again: Dictionary = manager.call("_apply_all_steam_achievements", false)
	_check(int(reset_again.get("changed", 0)) == 0, "resetting already locked achievements is idempotent")
	_check(fake.store_calls == 2, "unchanged reset batch does not store stats")

	manager.free()

	if _failures.is_empty():
		print("Achievement bulk smoke check passed")
		quit(0)
		return

	for failure in _failures:
		push_error(failure)
	quit(1)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failures.append(description)
