extends SceneTree

const HUB_SCENE := "res://hub/arcade_hub.tscn"

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var watchdog := create_timer(30.0, true, false, true)
	watchdog.timeout.connect(_watchdog_expired)
	for entry in ArcadeCatalog.ENTRIES:
		await _test_cabinet(entry)

	if _failures.is_empty():
		print("Integration smoke check passed: %d cabinets" % ArcadeCatalog.ENTRIES.size())
		quit(0)
		return

	for failure in _failures:
		push_error(failure)
	quit(1)


func _watchdog_expired() -> void:
	push_error("Integration smoke check timed out")
	quit(1)


func _test_cabinet(entry: Dictionary) -> void:
	var manager: Node = get_node("/root/ArcadeManager")
	var game_id := str(entry.get("id", ""))
	var scene_path := str(entry.get("scene", ""))
	print("Testing cabinet: %s" % game_id)
	var packed_scene := ResourceLoader.load(scene_path) as PackedScene
	if packed_scene == null:
		_failures.append("%s: unable to load %s" % [game_id, scene_path])
		return

	change_scene_to_packed(packed_scene)
	if not await _wait_for_scene(scene_path):
		_failures.append("%s: scene did not become current" % game_id)
		return

	_inject_action("arcade_a")
	_inject_action("arcade_b")
	await process_frame

	_inject_action("arcade_start")
	await process_frame
	var pause_panel: Control = manager.get("_pause_panel")
	if pause_panel == null or not pause_panel.visible:
		_failures.append("%s: START did not open pause menu" % game_id)
		return

	_inject_action("arcade_b")
	await process_frame
	if pause_panel.visible:
		_failures.append("%s: B did not resume from pause menu" % game_id)
		return

	_inject_action("arcade_start")
	await process_frame
	if not pause_panel.visible:
		_failures.append("%s: START did not reopen pause menu" % game_id)
		return

	manager.call("_return_to_hub")
	if not await _wait_for_scene(HUB_SCENE):
		_failures.append("%s: hub return did not load main menu" % game_id)


func _inject_action(action_name: String) -> void:
	var event := InputEventAction.new()
	event.action = action_name
	event.pressed = true
	Input.parse_input_event(event)
	event = InputEventAction.new()
	event.action = action_name
	event.pressed = false
	Input.parse_input_event(event)


func _wait_for_scene(scene_path: String) -> bool:
	for _frame in 30:
		if current_scene != null and current_scene.scene_file_path == scene_path:
			return true
		await process_frame
	return false