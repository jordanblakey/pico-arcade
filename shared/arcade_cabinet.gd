class_name ArcadeCabinet
extends Control
## Shared 320x240 (4:3) PICO-8 cabinet wrapper for Pico Arcade cartridges.
## Handles SubViewport scaling, RetroSFX, Pause controls help, Game Over modal,
## and automatic 320x240 mouse coordinate forwarding for trackball/aiming games.

@onready var low_res_vp: SubViewport = $LowResViewport
@onready var screen_display: TextureRect = $Center/Frame/ScreenDisplay
@onready var sfx: Node = $RetroSFX
@onready var controls_label: Label = $ControlsLabel
@onready var touch_controls: Control = $TouchControlsLayer/TouchControls

var world: Node2D
var _pause_controls: Array = []
var _controls_kb := ""
var _controls_pad := ""
var _game_over := false
var _controls_faded := false


func get_controls_help() -> Array:
	return _pause_controls


func mount_world(world_script: Script, pause_controls: Array, kb_hint: String, pad_hint: String) -> void:
	_attach_world(world_script.new(), pause_controls, kb_hint, pad_hint)


func mount_world_scene(world_scene: PackedScene, pause_controls: Array, kb_hint: String, pad_hint: String) -> void:
	_attach_world(world_scene.instantiate(), pause_controls, kb_hint, pad_hint)


func _attach_world(world_node: Node2D, pause_controls: Array, kb_hint: String, pad_hint: String) -> void:
	randomize()
	_pause_controls = pause_controls
	_controls_kb = kb_hint
	_controls_pad = pad_hint
	_sync_controls_hint(ArcadeManager.using_gamepad)
	if not ArcadeManager.input_mode_changed.is_connected(_sync_controls_hint):
		ArcadeManager.input_mode_changed.connect(_sync_controls_hint)

	screen_display.gui_input.connect(_on_screen_gui_input)

	world = world_node
	world.set("sfx", sfx)
	low_res_vp.add_child(world)
	if world.has_signal("game_over_triggered"):
		world.connect("game_over_triggered", _on_game_over)
	if world.has_signal("player_acted"):
		world.connect("player_acted", _on_player_acted)

	_start_game()


func _start_game() -> void:
	_game_over = false
	ArcadeManager.hide_game_over()
	if world and world.has_method("start_new_game"):
		world.call("start_new_game")


func _on_screen_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventMouseMotion:
		touch_controls.activate()
		touch_controls.handle_pointer_event(event, screen_display)
		return
	if _game_over or world == null or not low_res_vp.is_inside_tree():
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var scale_v := Vector2(320.0, 240.0) / screen_display.size
		var vp_pos: Vector2 = event.position * scale_v
		if world.has_method("handle_mouse_input"):
			world.call("handle_mouse_input", event, vp_pos)


func _exit_tree() -> void:
	if ArcadeManager.input_mode_changed.is_connected(_sync_controls_hint):
		ArcadeManager.input_mode_changed.disconnect(_sync_controls_hint)


func _sync_controls_hint(is_gamepad: bool) -> void:
	if controls_label == null:
		return
	var txt := _controls_pad if (is_gamepad and _controls_pad != "") else _controls_kb
	if txt != "":
		controls_label.text = txt


func _unhandled_input(event: InputEvent) -> void:
	if _game_over:
		if event.is_action_pressed("arcade_a") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R):
			_start_game()
		return

	if world and world.has_method("handle_input"):
		world.call("handle_input", event)


func _on_game_over(score: int, best: int, rank: int) -> void:
	_game_over = true
	ArcadeManager.show_game_over(score, best, rank, _start_game)


func _on_player_acted() -> void:
	if _controls_faded:
		return
	_controls_faded = true
	controls_label.visible = false
