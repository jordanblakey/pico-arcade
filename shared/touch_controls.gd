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
var _pillar_layout := false
var _left_panel_origin := Vector2.ZERO
var _right_panel_origin := Vector2.ZERO
var _panel_scale := 1.0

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
		var pillar_width := minf(display_rect.position.x, viewport_size.x - display_rect.end.x)
		_pillar_layout = pillar_width >= 80.0
		if _pillar_layout:
			_panel_scale = clampf(pillar_width / 240.0, 0.45, 0.8)
			var panel_size := Vector2(240.0, 230.0) * _panel_scale
			_left_panel_origin = Vector2(display_rect.position.x - panel_size.x, viewport_size.y - panel_size.y)
			_right_panel_origin = Vector2(display_rect.end.x, viewport_size.y - panel_size.y)
	else:
		_layout_scale = minf(viewport_size.x / 800.0, viewport_size.y / 600.0)
		_layout_origin = (viewport_size - Vector2(800.0, 600.0) * _layout_scale) * 0.5
		_pillar_layout = false
	queue_redraw()

func _press_at(index: int, pos: Vector2) -> void:
	_release_point(index)
	var action := _action_at(pos)
	if action != "":
		_set_action(action, true)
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
		_set_action(old_action, false)
		_touch_actions.erase(index)
		if new_action != "":
			_set_action(new_action, true)
			_touch_actions[index] = new_action
	_active_points[index] = pos
	queue_redraw()

func _release_point(index: int) -> void:
	if _touch_actions.has(index):
		_set_action(_touch_actions[index], false)
		_touch_actions.erase(index)
	_active_points.erase(index)
	queue_redraw()

func _set_action(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)
	var action_event := InputEventAction.new()
	action_event.action = action
	action_event.pressed = pressed
	action_event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(action_event)

func _action_at(pos: Vector2) -> String:
	if _pillar_layout:
		var left_point := (pos - _left_panel_origin) / _panel_scale
		if Rect2(20.0, 92.0, 72.0, 72.0).has_point(left_point):
			return "arcade_left"
		if Rect2(92.0, 56.0, 72.0, 72.0).has_point(left_point):
			return "arcade_up"
		if Rect2(92.0, 128.0, 72.0, 72.0).has_point(left_point):
			return "arcade_down"
		if Rect2(164.0, 92.0, 72.0, 72.0).has_point(left_point):
			return "arcade_right"
		if Rect2(70.0, 0.0, 100.0, 54.0).has_point(left_point):
			return "arcade_start"
		var right_point := (pos - _right_panel_origin) / _panel_scale
		if Rect2(120.0, 20.0, 112.0, 112.0).has_point(right_point):
			return "arcade_a"
		if Rect2(8.0, 108.0, 112.0, 112.0).has_point(right_point):
			return "arcade_b"
		return ""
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
	if _pillar_layout:
		draw_set_transform(_left_panel_origin, 0.0, Vector2(_panel_scale, _panel_scale))
		_draw_button(Vector2(92.0, 56.0), Vector2(72.0, 72.0), "UP", P8_BLUE, "arcade_up")
		_draw_button(Vector2(92.0, 128.0), Vector2(72.0, 72.0), "DN", P8_BLUE, "arcade_down")
		_draw_button(Vector2(20.0, 92.0), Vector2(72.0, 72.0), "LT", P8_BLUE, "arcade_left")
		_draw_button(Vector2(164.0, 92.0), Vector2(72.0, 72.0), "RT", P8_BLUE, "arcade_right")
		_draw_button(Vector2(70.0, 0.0), Vector2(100.0, 54.0), "START", P8_LIGHT_GRAY, "arcade_start")
		draw_set_transform(_right_panel_origin, 0.0, Vector2(_panel_scale, _panel_scale))
		_draw_button(Vector2(120.0, 20.0), Vector2(112.0, 112.0), "A", P8_GREEN, "arcade_a")
		_draw_button(Vector2(8.0, 108.0), Vector2(112.0, 112.0), "B", P8_PINK, "arcade_b")
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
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
