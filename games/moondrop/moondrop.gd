extends ArcadeCabinet
## Moon Drop host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/moondrop/moondrop_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["LEFT / RIGHT", "Rotate Lunar Lander"],
			["Z / A / UP", "Fire Main Thruster"],
			["X / B", "Emergency ABORT Bailout"],
		],
		"LEFT/RIGHT: ROTATE   •   Z/UP: THRUST   •   X: ABORT   •   ESC: PAUSE",
		"D-PAD/STICK: ROTATE   •   A: THRUST   •   B: ABORT   •   START: PAUSE"
	)
