extends Control

@onready var _buttons: Array[Button] = [
	$CenterContainer/VBoxContainer/PongButton,
	$CenterContainer/VBoxContainer/AsteroidsButton,
]

var _stick_dir := 0


func _ready() -> void:
	_buttons[0].grab_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
		# Consume Left Stick Y so Godot's built-in ui_up/ui_down doesn't double-toggle a 2-button menu
		get_viewport().set_input_as_handled()
		var dir := -1 if event.axis_value < -0.55 else (1 if event.axis_value > 0.55 else 0)
		if dir != 0 and dir != _stick_dir:
			_move_focus(dir)
		if absf(event.axis_value) < 0.3 or dir != 0:
			_stick_dir = dir
		return

	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				var focused := get_viewport().gui_get_focus_owner()
				if focused is BaseButton:
					focused.pressed.emit()
				else:
					_buttons[0].grab_focus()
			JOY_BUTTON_DPAD_UP:
				get_viewport().set_input_as_handled()
				_move_focus(-1)
			JOY_BUTTON_DPAD_DOWN:
				get_viewport().set_input_as_handled()
				_move_focus(1)


func _move_focus(dir: int) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var idx := _buttons.find(focused)
	if idx == -1:
		_buttons[0].grab_focus()
	else:
		_buttons[(idx + dir + _buttons.size()) % _buttons.size()].grab_focus()


func _on_pong_button_pressed() -> void:
	get_tree().change_scene_to_file("res://games/pong/pong.tscn")


func _on_asteroids_button_pressed() -> void:
	get_tree().change_scene_to_file("res://games/asteroids/asteroids.tscn")
