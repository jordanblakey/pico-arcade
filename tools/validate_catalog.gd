extends SceneTree

func _init() -> void:
	call_deferred("_validate_catalog")


func _validate_catalog() -> void:
	var failures: Array[String] = []
	for entry in ArcadeCatalog.ENTRIES:
		var game_id := str(entry.get("id", ""))
		var scene_path := str(entry.get("scene", ""))
		var packed_scene := ResourceLoader.load(scene_path) as PackedScene
		if packed_scene == null:
			failures.append("%s: unable to load %s" % [game_id, scene_path])
			continue

		var instance := packed_scene.instantiate()
		if instance == null:
			failures.append("%s: unable to instantiate %s" % [game_id, scene_path])
			continue
		root.add_child(instance)
		await process_frame
		instance.queue_free()
		await process_frame

	if failures.is_empty():
		print("Catalog smoke check passed: %d scenes" % ArcadeCatalog.ENTRIES.size())
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)