extends ArcadeCabinet
## Space Rocks host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCENE := preload("res://games/spacerocks/spacerocks_world.tscn")


func _ready() -> void:
	mount_world_scene(
		WORLD_SCENE,
		[
			["ARROWS / D-PAD", "Left/Right to Rotate, Up to Thrust"],
			["Z  /  A", "Fire Laser"],
			["X  /  B", "Hyperspace Warp"],
		],
		"ARROWS: STEER & THRUST   •   Z: FIRE   •   X: HYPERSPACE   •   ESC: PAUSE",
		"D-PAD / STICK: STEER & THRUST   •   A: FIRE   •   B: HYPERSPACE   •   START: PAUSE"
	)
