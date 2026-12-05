extends Control
## Space Invaders host scene: embeds the 320x240 PICO-8 SubViewport at 4:3 Nearest-Neighbor.

@onready var world: Node2D = $LowResViewport/InvadersWorld
@onready var sfx: Node = $RetroSFX
@onready var game_over_box: Control = $GameOverCenter/GameOverPanel
@onready var final_score_label: Label = $GameOverCenter/GameOverPanel/GameOverBox/FinalScoreLabel
@onready var controls_label: Label = $ControlsLabel

var _game_over := false
var _controls_faded := false


func get_controls_help() -> Array:
	return [
		["ARROWS / D-PAD", "Move Cannon Left / Right"],
		["Z  /  A", "Fire Laser"],
	]


func _ready() -> void:
	randomize()
	world.sfx = sfx
	world.game_over_triggered.connect(_on_game_over)
	world.player_acted.connect(_on_player_acted)
	_start_game()


func _start_game() -> void:
	_game_over = false
	game_over_box.visible = false
	ArcadeManager.hide_game_over()
	world.start_new_game()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35):
		controls_label.text = "D-PAD / STICK: MOVE   •   A: FIRE   •   START: PAUSE"
	elif event is InputEventKey and event.pressed:
		controls_label.text = "ARROWS: MOVE   •   Z: FIRE   •   ESC: PAUSE"

	if _game_over:
		if event.is_action_pressed("arcade_a") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R):
			_start_game()


func _on_game_over(score: int, best: int, made_top3: bool) -> void:
	_game_over = true
	ArcadeManager.show_game_over(score, best, made_top3, _start_game)


func _on_player_acted() -> void:
	if _controls_faded:
		return
	_controls_faded = true
	controls_label.visible = false
