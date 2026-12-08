extends ArcadeCabinet
## Slither host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/slither/slither_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Steer Snake (4-Way)"],
			["Z / A  or  X / B", "Hold for Turbo Boost (Uses Hunger)"],
		],
		"ARROWS: STEER   •   HOLD Z/X: TURBO   •   ESC: PAUSE",
		"D-PAD / STICK: STEER   •   HOLD A/B: TURBO   •   START: PAUSE"
	)
