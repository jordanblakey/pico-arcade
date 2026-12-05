extends CanvasLayer
## 3-slot arcade profile selector + 3-letter initial dial overlay.

signal profile_chosen(initials: String)

const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const SLOT_COLORS := [
	Color(0.22, 0.96, 1.0),
	Color(1.0, 0.42, 0.88),
	Color(1.0, 0.78, 0.35),
]

var _slot_panel: VBoxContainer
var _edit_panel: VBoxContainer
var _slot_buttons: Array[Button] = []
var _hint_label: Label

var _edit_title: Label
var _letter_labels: Array[Label] = []
var _letter_panels: Array[PanelContainer] = []
var _save_btn: Button

var _editing := false
var _edit_slot := 0
var _edit_col := 0
var _edit_chars: Array[int] = [0, 0, 0]
var _stick_dir := Vector2i.ZERO


func _ready() -> void:
	layer = 95
	visible = false
	_build_ui()


func open() -> void:
	_editing = false
	_slot_panel.visible = true
	_edit_panel.visible = false
	_refresh_slots()
	visible = true
	var start_idx := maxi(ArcadeManager.active_slot, 0)
	_slot_buttons[start_idx].grab_focus()


func close() -> void:
	visible = false


func _input(event: InputEvent) -> void:
	if not visible:
		return

	# Left stick navigation (edge-latched)
	if event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		get_viewport().set_input_as_handled()
		var sx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		var sy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
		var dir := Vector2i(
			-1 if sx < -0.55 else (1 if sx > 0.55 else 0),
			-1 if sy < -0.55 else (1 if sy > 0.55 else 0)
		)
		if dir != Vector2i.ZERO and dir != _stick_dir:
			if _editing:
				if dir.y != 0:
					_cycle_char(-dir.y)
				elif dir.x != 0:
					_move_edit_col(dir.x)
			elif dir.x != 0:
				_move_slot_focus(dir.x)
		if (absf(sx) < 0.3 and absf(sy) < 0.3) or dir != Vector2i.ZERO:
			_stick_dir = dir
		return

	if _editing:
		_handle_edit_input(event)
	else:
		_handle_slot_input(event)


func _handle_slot_input(event: InputEvent) -> void:
	if event.is_action_pressed("arcade_left"):
		get_viewport().set_input_as_handled()
		_move_slot_focus(-1)
	elif event.is_action_pressed("arcade_right"):
		get_viewport().set_input_as_handled()
		_move_slot_focus(1)
	elif event.is_action_pressed("arcade_a"):
		get_viewport().set_input_as_handled()
		var idx := _focused_slot_index()
		_on_slot_activated(idx)
	elif event.is_action_pressed("arcade_b"):
		get_viewport().set_input_as_handled()
		var idx := _focused_slot_index()
		_begin_edit_slot(idx)
	elif event.is_action_pressed("arcade_start") and ArcadeManager.has_active_profile():
		get_viewport().set_input_as_handled()
		close()
		profile_chosen.emit(ArcadeManager.active_initials)


func _handle_edit_input(event: InputEvent) -> void:
	# Allow direct typing of A-Z / 0-9 on a physical keyboard
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_BACKSPACE:
			get_viewport().set_input_as_handled()
			_edit_col = maxi(0, _edit_col - 1)
			_refresh_edit_ui()
			return
		if event.unicode >= 32 and event.unicode < 127:
			var ch := char(event.unicode).to_upper()
			var alpha_idx := ALPHABET.find(ch)
			if alpha_idx != -1:
				get_viewport().set_input_as_handled()
				_edit_chars[_edit_col] = alpha_idx
				if _edit_col < 2:
					_edit_col += 1
				_refresh_edit_ui()
				return

	if event.is_action_pressed("arcade_up"):
		get_viewport().set_input_as_handled()
		_cycle_char(1)
	elif event.is_action_pressed("arcade_down"):
		get_viewport().set_input_as_handled()
		_cycle_char(-1)
	elif event.is_action_pressed("arcade_left"):
		get_viewport().set_input_as_handled()
		_move_edit_col(-1)
	elif event.is_action_pressed("arcade_right"):
		get_viewport().set_input_as_handled()
		_move_edit_col(1)
	elif event.is_action_pressed("arcade_a"):
		get_viewport().set_input_as_handled()
		if _edit_col < 2:
			_edit_col += 1
			_refresh_edit_ui()
		else:
			_confirm_edit()
	elif event.is_action_pressed("arcade_b") or event.is_action_pressed("arcade_start"):
		get_viewport().set_input_as_handled()
		_editing = false
		_slot_panel.visible = true
		_edit_panel.visible = false
		_slot_buttons[_edit_slot].grab_focus()


func _focused_slot_index() -> int:
	var focused := get_viewport().gui_get_focus_owner()
	var idx := _slot_buttons.find(focused)
	return idx if idx != -1 else 0


func _move_slot_focus(delta: int) -> void:
	var idx := _focused_slot_index()
	var next := (idx + delta + _slot_buttons.size()) % _slot_buttons.size()
	_slot_buttons[next].grab_focus()


func _on_slot_activated(slot_idx: int) -> void:
	var profiles := ArcadeManager.get_profiles()
	if profiles[slot_idx] == null:
		_begin_edit_slot(slot_idx)
	else:
		ArcadeManager.select_profile(slot_idx)
		close()
		profile_chosen.emit(ArcadeManager.active_initials)


func _begin_edit_slot(slot_idx: int) -> void:
	_editing = true
	_edit_slot = slot_idx
	_edit_col = 0
	var profiles := ArcadeManager.get_profiles()
	var existing := "AAA"
	if profiles[slot_idx] != null:
		existing = str(profiles[slot_idx].get("initials", "AAA"))
	for i in 3:
		var ch := existing.substr(i, 1) if i < existing.length() else "A"
		_edit_chars[i] = maxi(0, ALPHABET.find(ch))

	_edit_title.text = "SLOT %d  -  ENTER INITIALS" % (slot_idx + 1)
	_slot_panel.visible = false
	_edit_panel.visible = true
	_refresh_edit_ui()


func _cycle_char(delta: int) -> void:
	_edit_chars[_edit_col] = (_edit_chars[_edit_col] + delta + ALPHABET.length()) % ALPHABET.length()
	_refresh_edit_ui()


func _move_edit_col(delta: int) -> void:
	_edit_col = clampi(_edit_col + delta, 0, 2)
	_refresh_edit_ui()


func _confirm_edit() -> void:
	var tag := ""
	for idx in _edit_chars:
		tag += ALPHABET[idx]
	ArcadeManager.set_profile(_edit_slot, tag)
	_editing = false
	close()
	profile_chosen.emit(ArcadeManager.active_initials)


func _refresh_slots() -> void:
	var profiles := ArcadeManager.get_profiles()
	for i in 3:
		var btn := _slot_buttons[i]
		if profiles[i] == null:
			btn.text = "SLOT %d\n\n---\n\nNEW" % (i + 1)
		else:
			var tag: String = str(profiles[i].get("initials", "AAA"))
			var marker := " (ACTIVE)" if i == ArcadeManager.active_slot else ""
			btn.text = "SLOT %d%s\n\n%s\n\nSELECT" % [i + 1, marker, tag]

	if ArcadeManager.has_active_profile():
		_hint_label.text = "Z / A: SELECT   •   X / B: EDIT INITIALS   •   ESC / START: BACK"
	else:
		_hint_label.text = "Z / A: SELECT OR CREATE   •   X / B: EDIT INITIALS"


func _refresh_edit_ui() -> void:
	var col_accent: Color = SLOT_COLORS[_edit_slot]
	for i in 3:
		_letter_labels[i].text = ALPHABET[_edit_chars[i]]
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.10, 0.18, 0.96)
		style.set_corner_radius_all(6)
		style.content_margin_left = 18
		style.content_margin_right = 18
		style.content_margin_top = 12
		style.content_margin_bottom = 12
		if i == _edit_col:
			style.border_color = col_accent
			style.set_border_width_all(3)
			_letter_labels[i].add_theme_color_override("font_color", col_accent)
		else:
			style.border_color = Color(0.32, 0.42, 0.55, 0.65)
			style.set_border_width_all(2)
			_letter_labels[i].add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
		_letter_panels[i].add_theme_stylebox_override("panel", style)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.025, 0.025, 0.065, 0.94)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var screen_stack := VBoxContainer.new()
	screen_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	screen_stack.add_theme_constant_override("separation", 22)
	center.add_child(screen_stack)

	# Bold arcade marquee header above the profile box
	var marquee := VBoxContainer.new()
	marquee.add_theme_constant_override("separation", 4)
	screen_stack.add_child(marquee)

	var brand := Label.new()
	brand.text = "GODOT ARCADE"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 52)
	brand.add_theme_color_override("font_color", Color(0.22, 0.96, 1.0))
	marquee.add_child(brand)

	var tagline := Label.new()
	tagline.text = "CLASSIC ARCADE COLLECTION"
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 14)
	tagline.add_theme_color_override("font_color", Color(1.0, 0.42, 0.88, 0.95))
	marquee.add_child(tagline)

	var outer := PanelContainer.new()
	outer.custom_minimum_size = Vector2(680, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.06, 0.12, 0.98)
	style.border_color = Color(0.22, 0.96, 1.0, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 34
	style.content_margin_right = 34
	style.content_margin_top = 26
	style.content_margin_bottom = 24
	outer.add_theme_stylebox_override("panel", style)
	screen_stack.add_child(outer)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 18)
	outer.add_child(root_box)

	# --- Slot Selection Panel ---
	_slot_panel = VBoxContainer.new()
	_slot_panel.add_theme_constant_override("separation", 18)
	root_box.add_child(_slot_panel)

	var title := Label.new()
	title.text = "SELECT PLAYER PROFILE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.22, 0.96, 1.0))
	_slot_panel.add_child(title)

	var sub := Label.new()
	sub.text = "YOUR INITIALS AUTOMATICALLY TAG TOP-3 CABINET HIGH SCORES"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.65, 0.76, 0.88, 0.9))
	_slot_panel.add_child(sub)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_slot_panel.add_child(row)

	for i in 3:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(188, 150)
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(_on_slot_activated.bind(i))
		row.add_child(btn)
		_slot_buttons.append(btn)

	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95, 0.85))
	_slot_panel.add_child(_hint_label)

	# --- 3-Letter Initial Editor Panel ---
	_edit_panel = VBoxContainer.new()
	_edit_panel.visible = false
	_edit_panel.add_theme_constant_override("separation", 18)
	root_box.add_child(_edit_panel)

	_edit_title = Label.new()
	_edit_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit_title.add_theme_font_size_override("font_size", 26)
	_edit_title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.88))
	_edit_panel.add_child(_edit_title)

	var letter_row := HBoxContainer.new()
	letter_row.alignment = BoxContainer.ALIGNMENT_CENTER
	letter_row.add_theme_constant_override("separation", 18)
	_edit_panel.add_child(letter_row)

	for i in 3:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(92, 100)
		var lbl := Label.new()
		lbl.text = "A"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 46)
		p.add_child(lbl)
		letter_row.add_child(p)
		_letter_panels.append(p)
		_letter_labels.append(lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	_edit_panel.add_child(btn_row)

	_save_btn = Button.new()
	_save_btn.text = "SAVE INITIALS"
	_save_btn.custom_minimum_size = Vector2(200, 42)
	_save_btn.pressed.connect(_confirm_edit)
	btn_row.add_child(_save_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "BACK (X / B)"
	cancel_btn.custom_minimum_size = Vector2(160, 42)
	cancel_btn.pressed.connect(func() -> void:
		_editing = false
		_slot_panel.visible = true
		_edit_panel.visible = false
		_slot_buttons[_edit_slot].grab_focus()
	)
	btn_row.add_child(cancel_btn)

	var edit_hint := Label.new()
	edit_hint.text = "UP/DOWN OR TYPE A-Z: LETTER   •   LEFT/RIGHT: COLUMN   •   Z / A: CONFIRM"
	edit_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit_hint.add_theme_font_size_override("font_size", 12)
	edit_hint.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95, 0.85))
	_edit_panel.add_child(edit_hint)
