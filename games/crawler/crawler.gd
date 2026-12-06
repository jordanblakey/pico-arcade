extends ArcadeCabinet
## Crawler host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/crawler/crawler_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["MOUSE / ARROWS", "Move Blaster in Zone"],
			["CLICK / Z / A", "Fire Rapid Darts"],
		],
		"MOUSE OR ARROWS: MOVE   •   CLICK / Z: FIRE   •   ESC: PAUSE",
		"D-PAD / STICK: MOVE   •   A: FIRE   •   START: PAUSE"
	)
