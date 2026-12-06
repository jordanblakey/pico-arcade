extends ArcadeCabinet
## Star Guard host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/starguard/starguard_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Fly & Thrust Starfighter"],
			["Z / A", "Fire Streak Laser"],
			["X / B", "Smart Bomb (Clears Screen)"],
		],
		"ARROWS: FLY   •   Z: LASER   •   X: SMART BOMB   •   ESC: PAUSE",
		"D-PAD/STICK: FLY   •   A: LASER   •   B: SMART BOMB   •   START: PAUSE"
	)
