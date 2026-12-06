extends SceneTree
## Automated screenshot generator for Pico Arcade marketing assets.
## Dynamically discovers every playable cartridge from hub/arcade_hub.gd CATALOG
## and saves PNG captures to marketing/screenshots/.
## Run via: .\marketing\capture.ps1 (windowed, NOT --headless, so the GPU renders).

func _initialize() -> void:
	call_deferred("_run_captures")


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame


func _snap(out_dir: String, filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(out_dir.path_join(filename))
	print("SAVED: %s (err=%d)" % [filename, err])


func _run_captures() -> void:
	var out_dir := ProjectSettings.globalize_path("res://marketing/screenshots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var am := root.get_node("ArcadeManager")
	var idx := 1

	# 1. Title / Attract Screen (cold boot)
	change_scene_to_file("res://hub/arcade_hub.tscn")
	await _wait_frames(8)
	await _snap(out_dir, "%02d_title_screen.png" % idx)
	idx += 1

	# 2. Profile Menu (after pressing Start on Title Screen)
	var hub := current_scene
	if hub._title_overlay != null:
		hub._title_overlay.close()
	hub._on_title_dismissed()
	await _wait_frames(8)
	await _snap(out_dir, "%02d_profile_menu.png" % idx)
	idx += 1

	# 3. Arcade Hub (Games Menu)
	var profiles: Array = am.get_profiles()
	if profiles.size() > 0 and profiles[0] != null:
		am.select_profile(0)
	hub._profile_overlay.close()
	hub._on_profile_chosen(am.active_initials if am.active_initials != "" else "ARC")
	await _wait_frames(8)
	await _snap(out_dir, "%02d_arcade_hub.png" % idx)
	idx += 1

	# 3. Info Modal inside Hub (Space Rocks cartridge)
	if hub._tiles.size() > 1:
		hub._open_info_modal(hub._tiles[1])
		await _wait_frames(6)
		await _snap(out_dir, "%02d_hub_info_panel.png" % idx)
		idx += 1
		hub._close_info_modal()
		await _wait_frames(2)

	# 4+. Dynamically capture every playable cartridge in ArcadeCatalog + its Pause Menu
	var catalog: Array = ArcadeCatalog.ENTRIES
	for entry in catalog:
		var scene_path: String = str(entry.get("scene", ""))
		var game_id: String = str(entry.get("id", ""))
		if scene_path == "" or game_id == "":
			continue

		change_scene_to_file(scene_path)
		await _wait_frames(15)
		await _snap(out_dir, "%02d_%s.png" % [idx, game_id])
		idx += 1

		am._open_pause_menu(current_scene)
		await _wait_frames(6)
		await _snap(out_dir, "%02d_%s_pause.png" % [idx, game_id])
		idx += 1

		am._resume_game()
		await _wait_frames(2)

	print("CAPTURE_ALL_DONE")
	quit()
