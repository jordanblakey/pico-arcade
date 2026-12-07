extends ArcadeCabinet
## Tetromino host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/tetromino/tetromino_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Move, Soft Drop & Hard Drop"],
			["Z / A", "Rotate Clockwise"],
			["X / B", "Rotate Counter-Clockwise"],
		],
		"ARROWS: MOVE / DROP   •   Z: ROT CW   •   X: ROT CCW   •   ESC: PAUSE",
		"D-PAD/STICK: MOVE / DROP   •   A: ROT CW   •   B: ROT CCW   •   START: PAUSE"
	)
