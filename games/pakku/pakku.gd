extends ArcadeCabinet
## Pakku host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/pakku/pakku_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Steer Through Maze"],
			["PRE-TURN", "Hold Next Direction Before Corners"],
		],
		"ARROWS / WASD: MOVE   •   ESC: PAUSE",
		"D-PAD / STICK: MOVE   •   START: PAUSE"
	)
