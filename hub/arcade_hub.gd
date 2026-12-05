extends Control

@onready var _buttons: Array[Button] = [
	$CenterContainer/VBoxContainer/PongButton,
	$CenterContainer/VBoxContainer/AsteroidsButton,
]

var _stick_nav_cooldown := 0.0


func _ready() -> void:
	_buttons[0].grab_focus()


func _process(delta: float) -> void:
	if _stick_nav_cooldown > 0.0:
		_stick_nav_cooldown = maxf(0.0, _stick_nav_cooldown - delta)
		return

	var stick_y := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if stick_y < -0.55:
		_move_focus(-1)
		_stick_nav_cooldown = 0.22
	elif stick_y > 0.55:
		_move_focus(1)
		_stick_nav_cooldown = 0.22


func _input(event: InputEvent) -> void:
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
