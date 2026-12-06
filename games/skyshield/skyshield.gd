extends ArcadeCabinet
## Sky Shield host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/skyshield/skyshield_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["MOUSE / ARROWS", "Aim Defense Crosshair"],
			["CLICK / Z / A", "Launch Nearest Interceptor"],
		],
		"MOUSE OR ARROWS: AIM   •   CLICK / Z: LAUNCH   •   ESC: PAUSE",
		"D-PAD / STICK: AIM   •   A: LAUNCH   •   START: PAUSE"
	)
