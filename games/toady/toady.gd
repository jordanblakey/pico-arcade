extends ArcadeCabinet
## Toady host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCRIPT := preload("res://games/toady/toady_world.gd")


func _ready() -> void:
	mount_world(
		WORLD_SCRIPT,
		[
			["ARROWS / D-PAD", "Hop Across Traffic & River"],
			["TIMING", "Ride Logs & Diving Turtles Home"],
		],
		"ARROWS / WASD: HOP   •   ESC: PAUSE",
		"D-PAD / STICK: HOP   •   START: PAUSE"
	)
