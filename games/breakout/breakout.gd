extends ArcadeCabinet
## Brickout host scene built on the shared 320x240 ArcadeCabinet wrapper.

const WORLD_SCENE := preload("res://games/breakout/breakout_world.tscn")


func _ready() -> void:
	mount_world_scene(
		WORLD_SCENE,
		[
			["ARROWS / D-PAD", "Move Paddle Left / Right"],
			["Z  /  A", "Launch Ball"],
			["X  /  B", "Hold for Speed Boost"],
		],
		"ARROWS: MOVE   •   Z: LAUNCH   •   X: BOOST   •   ESC: PAUSE",
		"D-PAD / STICK: MOVE   •   A: LAUNCH   •   B: BOOST   •   START: PAUSE"
	)
