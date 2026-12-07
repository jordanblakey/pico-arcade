extends ArcadeCabinet
## Tank Duel host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/tankduel/tankduel_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "8-Way Drive & Strafe"],
			["MOUSE / R-STICK", "Aim Turret 360"],
			["CLICK / RT / Z", "Fire Ricochet Shell"],
		],
		"WASD / ARROWS: DRIVE   •   MOUSE: AIM   •   CLICK / Z: FIRE   •   ESC: PAUSE",
		"L-STICK: DRIVE   •   R-STICK: AIM   •   RT / RB: FIRE   •   START: PAUSE"
	)
