extends SceneTree


func _init() -> void:
	if not Engine.has_singleton("Steam"):
		push_error("GodotSteam GDExtension did not register the Steam singleton")
		quit(1)
		return

	print("GodotSteam GDExtension loaded")
	quit(0)
