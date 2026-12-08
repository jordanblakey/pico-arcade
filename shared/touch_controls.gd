class_name TouchControls
extends Control
## Shared touch controls for the 4:3 cabinet. Hidden until a touch is detected.

const P8_BLACK := Color("#000000")
const P8_DARK_BLUE := Color("#1d2b53")
const P8_LIGHT_GRAY := Color("#c2c3c7")
const P8_WHITE := Color("#fff1e8")
const P8_BLUE := Color("#29adff")
const P8_GREEN := Color("#00e436")
const P8_PINK := Color("#ff77a8")

var _touch_actions: Dictionary = {}
var _active_points: Dictionary = {}
var _shown := false
var _layout_scale := 1.0
var _layout_origin := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process_input(true)
	_resolve_layout()
	get_viewport().size_changed.connect(_resolve_layout)
	call_deferred("activate")
	call_deferred("_resolve_layout")

func activate() -> void:
	if _shown:
		return
	_shown = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resolve_layout()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not _shown:
		if not _is_pointer_event(event):
			return
		activate()
	handle_pointer_event(event)

func _is_pointer_event(event: InputEvent) -> bool:
	return event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventMouseMotion

func handle_pointer_event(event: InputEvent, source: Control = null) -> void:
	if not _shown:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press_at(event.index, _event_to_local(event.position, source))
		else:
			_release_point(event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		_move_point(event.index, _event_to_local(event.position, source))
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at(0, _event_to_local(event.position, source))
		else:
			_release_point(0)
		accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_move_point(0, _event_to_local(event.position, source))
		accept_event()

func _event_to_local(screen_point: Vector2, source: Control) -> Vector2:
	var overlay_point := screen_point
	if source:
		overlay_point = source.get_global_transform_with_canvas() * screen_point
	return get_global_transform_with_canvas().affine_inverse() * overlay_point

func _resolve_layout() -> void:
	var viewport_size := get_viewport_rect().size
	var cabinet := get_parent().get_parent() as Node
	var screen_display := cabinet.get_node_or_null("Center/Frame/ScreenDisplay") as Control if cabinet else null
	if screen_display:
		var display_rect := screen_display.get_global_rect()
		_layout_scale = display_rect.size.x / 800.0
		_layout_origin = display_rect.position
	else:
		_layout_scale = minf(viewport_size.x / 800.0, viewport_size.y / 600.0)
		_layout_origin = (viewport_size - Vector2(800.0, 600.0) * _layout_scale) * 0.5
	queue_redraw()

func _press_at(index: int, pos: Vector2) -> void:
	_release_point(index)
	var action := _action_at(pos)
	if action != "":
		Input.action_press(action)
		_touch_actions[index] = action
	_active_points[index] = pos
	queue_redraw()

func _move_point(index: int, pos: Vector2) -> void:
	if not _touch_actions.has(index):
		_press_at(index, pos)
		return
	var old_action: String = _touch_actions[index]
	var new_action := _action_at(pos)
	if old_action != new_action:
		Input.action_release(old_action)
		_touch_actions.erase(index)
		if new_action != "":
			Input.action_press(new_action)
			_touch_actions[index] = new_action
	_active_points[index] = pos
	queue_redraw()

func _release_point(index: int) -> void:
	if _touch_actions.has(index):
		Input.action_release(_touch_actions[index])
		_touch_actions.erase(index)
	_active_points.erase(index)
	queue_redraw()

func _action_at(pos: Vector2) -> String:
	var p := (pos - _layout_origin) / _layout_scale
	if p.x < 0.0 or p.y < 0.0 or p.x > 800.0 or p.y > 600.0:
		return ""
	var dpad_center := Vector2(124.0, 486.0)
	if p.distance_to(dpad_center) <= 78.0:
		var delta := p - dpad_center
		if absf(delta.x) > absf(delta.y):
			return "arcade_right" if delta.x > 0.0 else "arcade_left"
		return "arcade_down" if delta.y > 0.0 else "arcade_up"
	if p.distance_to(Vector2(632.0, 504.0)) <= 56.0:
		return "arcade_b"
	if p.distance_to(Vector2(728.0, 428.0)) <= 56.0:
		return "arcade_a"
	if Rect2(350.0, 510.0, 100.0, 54.0).has_point(p):
		return "arcade_start"
	return ""

func _draw() -> void:
	draw_set_transform(_layout_origin, 0.0, Vector2(_layout_scale, _layout_scale))
	_draw_button(Vector2(88.0, 450.0), Vector2(72.0, 72.0), "UP", P8_BLUE, "arcade_up")
	_draw_button(Vector2(88.0, 522.0), Vector2(72.0, 72.0), "DN", P8_BLUE, "arcade_down")
	_draw_button(Vector2(16.0, 486.0), Vector2(72.0, 72.0), "LT", P8_BLUE, "arcade_left")
	_draw_button(Vector2(160.0, 486.0), Vector2(72.0, 72.0), "RT", P8_BLUE, "arcade_right")
	_draw_button(Vector2(672.0, 372.0), Vector2(112.0, 112.0), "A", P8_GREEN, "arcade_a")
	_draw_button(Vector2(576.0, 448.0), Vector2(112.0, 112.0), "B", P8_PINK, "arcade_b")
	_draw_button(Vector2(350.0, 510.0), Vector2(100.0, 54.0), "START", P8_LIGHT_GRAY, "arcade_start")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_button(rect_pos: Vector2, rect_size: Vector2, label: String, color: Color, action: String) -> void:
	var pressed := _touch_actions.values().has(action)
	var fill := Color(color, 0.65) if pressed else Color(P8_BLACK, 0.72)
	var border := P8_WHITE if pressed else color
	draw_rect(Rect2(rect_pos, rect_size), fill, true)
	draw_rect(Rect2(rect_pos, rect_size), border, false, 3.0)
	draw_string(get_theme_default_font(), rect_pos + Vector2(rect_size.x * 0.5 - label.length() * 7.0, rect_size.y * 0.5 + 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, P8_WHITE)
