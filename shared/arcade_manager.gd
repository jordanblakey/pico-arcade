extends Node

const HUB_SCENE := "res://hub/arcade_hub.tscn"

func _unhandled_input(event: InputEvent) -> void:
	var wants_hub := false
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		wants_hub = true
	elif event is InputEventJoypadButton and event.pressed and (event.button_index == JOY_BUTTON_START or event.button_index == JOY_BUTTON_BACK):
		wants_hub = true

	if wants_hub and get_tree().current_scene.scene_file_path != HUB_SCENE:
		get_tree().change_scene_to_file(HUB_SCENE)
