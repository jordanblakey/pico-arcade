extends ArcadeCabinet
## Robo Rampage host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/roborampage/roborampage_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Run & Climb Ladders"],
			["Z / A", "Jump Over Barrels"],
		],
		"ARROWS: MOVE/CLIMB   •   Z: JUMP   •   ESC: PAUSE",
		"D-PAD/STICK: MOVE/CLIMB   •   A: JUMP   •   START: PAUSE"
	)
