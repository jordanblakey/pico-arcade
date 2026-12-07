extends ArcadeCabinet
## Blastman host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/blastman/blastman_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Move Through Maze"],
			["Z / A", "Drop Time Bomb"],
			["X / B", "Hold for 2x Speed"],
		],
		"ARROWS: MOVE   •   Z: BOMB   •   X: 2X SPEED   •   ESC: PAUSE",
		"D-PAD/STICK: MOVE   •   A: BOMB   •   B: 2X SPEED   •   START: PAUSE"
	)
