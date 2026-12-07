extends ArcadeCabinet
## Line Cut host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/linecut/linecut_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Ride Border & Draw"],
			["Z / A", "Hold: Fast Cut (1x)"],
			["X / B", "Hold: Slow Cut (2x)"],
		],
		"ARROWS: MOVE   •   Z: FAST CUT   •   X: SLOW 2X   •   ESC: PAUSE",
		"D-PAD/STICK: MOVE   •   A: FAST CUT   •   B: SLOW 2X   •   START: PAUSE"
	)
