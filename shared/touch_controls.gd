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

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process_input(true)

func activate() -> void:
	if _shown:
		return
	_shown = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not _shown:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press_at(event.index, event.position)
		else:
			_release_point(event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		_move_point(event.index, event.position)
		accept_event()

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
	var unit := minf(size.x / 800.0, size.y / 600.0)
	var origin := (size - Vector2(800.0, 600.0) * unit) * 0.5
	var p := (pos - origin) / unit
	if p.x < 0.0 or p.y < 0.0 or p.x > 800.0 or p.y > 600.0:
		return ""
	var dpad_center := Vector2(112.0, 486.0)
	if p.distance_to(dpad_center) <= 78.0:
		var delta := p - dpad_center
		if absf(delta.x) > absf(delta.y):
			return "arcade_right" if delta.x > 0.0 else "arcade_left"
		return "arcade_down" if delta.y > 0.0 else "arcade_up"
	if p.distance_to(Vector2(650.0, 490.0)) <= 58.0:
		return "arcade_b"
	if p.distance_to(Vector2(730.0, 430.0)) <= 58.0:
		return "arcade_a"
	if Rect2(350.0, 510.0, 100.0, 54.0).has_point(p):
		return "arcade_start"
	return ""

func _draw() -> void:
	var unit := minf(size.x / 800.0, size.y / 600.0)
	var origin := (size - Vector2(800.0, 600.0) * unit) * 0.5
	draw_set_transform(origin, 0.0, Vector2(unit, unit))
	_draw_button(Vector2(76.0, 450.0), Vector2(72.0, 72.0), "UP", P8_BLUE)
	_draw_button(Vector2(76.0, 522.0), Vector2(72.0, 72.0), "DN", P8_BLUE)
	_draw_button(Vector2(4.0, 486.0), Vector2(72.0, 72.0), "LT", P8_BLUE)
	_draw_button(Vector2(148.0, 486.0), Vector2(72.0, 72.0), "RT", P8_BLUE)
	_draw_button(Vector2(672.0, 372.0), Vector2(116.0, 116.0), "A", P8_GREEN)
	_draw_button(Vector2(592.0, 448.0), Vector2(116.0, 116.0), "B", P8_PINK)
	_draw_button(Vector2(350.0, 510.0), Vector2(100.0, 54.0), "START", P8_LIGHT_GRAY)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_button(rect_pos: Vector2, rect_size: Vector2, label: String, color: Color) -> void:
	draw_rect(Rect2(rect_pos, rect_size), Color(P8_BLACK, 0.72), true)
	draw_rect(Rect2(rect_pos, rect_size), color, false, 3.0)
	draw_string(get_theme_default_font(), rect_pos + Vector2(rect_size.x * 0.5 - label.length() * 7.0, rect_size.y * 0.5 + 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, P8_WHITE)
