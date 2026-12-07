extends ArcadeCabinet
## Ping host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/ping/ping_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / W S", "Move Paddle (2P: W/S & UP/DN)"],
			["Z / A", "Timed Power Smash"],
		],
		"W/S or ARROWS: MOVE   •   Z: SMASH   •   ESC: PAUSE",
		"D-PAD/STICK: MOVE   •   A: SMASH   •   START: PAUSE"
	)
