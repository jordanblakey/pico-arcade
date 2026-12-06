extends ArcadeCabinet
## Xalaga host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/xalaga/xalaga_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Fly Starfighter Left / Right"],
			["Z / A", "Fire Twin Laser"],
		],
		"ARROWS: MOVE   •   Z: FIRE   •   ESC: PAUSE",
		"D-PAD / STICK: MOVE   •   A: FIRE   •   START: PAUSE"
	)
