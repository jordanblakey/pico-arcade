extends Node

const HUB_SCENE := "res://hub/arcade_hub.tscn"

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if get_tree().current_scene.scene_file_path != HUB_SCENE:
			get_tree().change_scene_to_file(HUB_SCENE)
