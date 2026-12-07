extends ArcadeCabinet
## Astro Intruders host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/astrointruders/astrointruders_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Move Cannon Left / Right"],
			["Z  /  A", "Fire Laser"],
		],
		"ARROWS: MOVE   •   Z: FIRE   •   ESC: PAUSE",
		"D-PAD / STICK: MOVE   •   A: FIRE   •   START: PAUSE"
	)
