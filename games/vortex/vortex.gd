extends ArcadeCabinet
## Vortex host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/vortex/vortex_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["MOUSE / ARROWS", "Spin Ship Around Web"],
			["CLICK / Z / A", "Fire Plasma Bolt"],
			["R-CLICK / X / B", "Superzapper (2x / Stage)"],
		],
		"MOUSE / ARROWS: SPIN   •   CLICK / Z: FIRE   •   X: ZAPPER   •   ESC: PAUSE",
		"D-PAD/STICK: SPIN   •   A: FIRE   •   B: ZAPPER   •   START: PAUSE"
	)
