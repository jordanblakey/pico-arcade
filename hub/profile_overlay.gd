extends Control
## 320x240 PICO-8 3-slot profile selector + 3-letter initial dial (zero alpha!).

signal profile_chosen(initials: String)

const P8 := preload("res://shared/pico8.gd")
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const SLOT_COLORS := [P8.BLUE, P8.PINK, P8.YELLOW]

var _slot_panel: VBoxContainer
var _edit_panel: VBoxContainer
var _slot_buttons: Array[Button] = []
var _quit_btn: Button
var _last_slot_idx := 0
var _hint_bar: HBoxContainer
var _edit_hint_bar: HBoxContainer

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
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()
	ArcadeManager.input_mode_changed.connect(_on_input_mode_changed)


func _on_input_mode_changed(_is_gamepad: bool) -> void:
	if is_inside_tree():
		_refresh_hints()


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


func handle_input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		get_viewport().set_input_as_handled()
		var st := ArcadeManager.get_left_stick()
		var sx := st.x
		var sy := st.y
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
			elif dir.y > 0 and _quit_btn != null and not _is_quit_focused():
				_last_slot_idx = _focused_slot_index()
				_quit_btn.grab_focus()
			elif dir.y < 0 and _is_quit_focused():
				_slot_buttons[_last_slot_idx].grab_focus()
		if (absf(sx) < 0.3 and absf(sy) < 0.3) or dir != Vector2i.ZERO:
			_stick_dir = dir
		return

	if _editing:
		_handle_edit_input(event)
	else:
		_handle_slot_input(event)


func _handle_slot_input(event: InputEvent) -> void:
	if event.is_action_pressed("arcade_down") and _quit_btn != null and not _is_quit_focused():
		get_viewport().set_input_as_handled()
		_last_slot_idx = _focused_slot_index()
		_quit_btn.grab_focus()
		ArcadeManager.play_ui("move")
	elif event.is_action_pressed("arcade_up") and _is_quit_focused():
		get_viewport().set_input_as_handled()
		_slot_buttons[_last_slot_idx].grab_focus()
		ArcadeManager.play_ui("move")
	elif event.is_action_pressed("arcade_left"):
		get_viewport().set_input_as_handled()
		if not _is_quit_focused():
			_move_slot_focus(-1)
	elif event.is_action_pressed("arcade_right"):
		get_viewport().set_input_as_handled()
		if not _is_quit_focused():
			_move_slot_focus(1)
	elif event.is_action_pressed("arcade_a"):
		get_viewport().set_input_as_handled()
		if _is_quit_focused():
			get_tree().quit()
		else:
			_on_slot_activated(_focused_slot_index())
	elif event.is_action_pressed("arcade_b"):
		get_viewport().set_input_as_handled()
		if not _is_quit_focused():
			_begin_edit_slot(_focused_slot_index())
	elif event.is_action_pressed("arcade_start") and ArcadeManager.has_active_profile():
		get_viewport().set_input_as_handled()
		ArcadeManager.play_ui("back")
		close()
		profile_chosen.emit(ArcadeManager.active_initials)


func _handle_edit_input(event: InputEvent) -> void:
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
		ArcadeManager.play_ui("back")
		_editing = false
		_slot_panel.visible = true
		_edit_panel.visible = false
		_slot_buttons[_edit_slot].grab_focus()


func _is_quit_focused() -> bool:
	return _quit_btn != null and get_viewport().gui_get_focus_owner() == _quit_btn


func _focused_slot_index() -> int:
	var focused := get_viewport().gui_get_focus_owner()
	var idx := _slot_buttons.find(focused)
	return idx if idx != -1 else 0


func _move_slot_focus(delta: int) -> void:
	var idx := _focused_slot_index()
	var next := (idx + delta + _slot_buttons.size()) % _slot_buttons.size()
	_slot_buttons[next].grab_focus()
	ArcadeManager.play_ui("move")


func _on_slot_activated(slot_idx: int) -> void:
	var profiles := ArcadeManager.get_profiles()
	if profiles[slot_idx] == null:
		ArcadeManager.play_ui("confirm")
		_begin_edit_slot(slot_idx)
	else:
		ArcadeManager.play_ui("confirm")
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

	_edit_title.text = "SLOT %d INITIALS" % (slot_idx + 1)
	_slot_panel.visible = false
	_edit_panel.visible = true
	_refresh_edit_ui()


func _cycle_char(delta: int) -> void:
	_edit_chars[_edit_col] = (_edit_chars[_edit_col] + delta + ALPHABET.length()) % ALPHABET.length()
	ArcadeManager.play_ui("move")
	_refresh_edit_ui()


func _move_edit_col(delta: int) -> void:
	_edit_col = clampi(_edit_col + delta, 0, 2)
	ArcadeManager.play_ui("move")
	_refresh_edit_ui()


func _confirm_edit() -> void:
	ArcadeManager.play_ui("confirm")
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
			var marker := "*" if i == ArcadeManager.active_slot else ""
			btn.text = "SLOT %d%s\n\n%s\n\nPLAY" % [i + 1, marker, tag]

	_refresh_hints()


func _refresh_hints() -> void:
	var pad := ArcadeManager.using_gamepad
	if _hint_bar != null:
		for c in _hint_bar.get_children():
			c.queue_free()
		_add_hint(_hint_bar, InputIcon.make("a") if pad else InputIcon.make_key("Z"), "OK" if ArcadeManager.has_active_profile() else "SELECT")
		_add_hint_gap(_hint_bar)
		_add_hint(_hint_bar, InputIcon.make("b") if pad else InputIcon.make_key("X"), "EDIT")
		if ArcadeManager.has_active_profile():
			_add_hint_gap(_hint_bar)
			_add_hint(_hint_bar, InputIcon.make("start") if pad else InputIcon.make_key("ESC"), "BACK")
	if _edit_hint_bar != null:
		for c in _edit_hint_bar.get_children():
			c.queue_free()
		_add_hint(_edit_hint_bar, InputIcon.make("dpad") if pad else InputIcon.make("arrows"), "CHAR/POS")
		_add_hint_gap(_edit_hint_bar)
		_add_hint(_edit_hint_bar, InputIcon.make("a") if pad else InputIcon.make_key("Z"), "OK")
		_add_hint_gap(_edit_hint_bar)
		_add_hint(_edit_hint_bar, InputIcon.make("b") if pad else InputIcon.make_key("X"), "BACK")


func _add_hint(bar: HBoxContainer, icon: Control, txt: String) -> void:
	bar.add_child(icon)
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", P8.INDIGO)
	bar.add_child(lbl)


func _add_hint_gap(bar: HBoxContainer) -> void:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(6, 1)
	bar.add_child(sp)


func _refresh_edit_ui() -> void:
	var col_accent: Color = SLOT_COLORS[_edit_slot]
	for i in 3:
		_letter_labels[i].text = ALPHABET[_edit_chars[i]]
		var style := StyleBoxFlat.new()
		style.bg_color = P8.DARK_BLUE
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		if i == _edit_col:
			style.border_color = col_accent
			style.set_border_width_all(2)
			_letter_labels[i].add_theme_color_override("font_color", col_accent)
		else:
			style.border_color = P8.INDIGO
			style.set_border_width_all(1)
			_letter_labels[i].add_theme_color_override("font_color", P8.WHITE)
		_letter_panels[i].add_theme_stylebox_override("panel", style)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = P8.BLACK
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 8)
	center.add_child(stack)

	# Marquee header inside 320x240
	var brand := Label.new()
	brand.text = "PICO ARCADE"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 16)
	brand.add_theme_color_override("font_color", P8.BLUE)
	stack.add_child(brand)

	var tagline := Label.new()
	tagline.text = "CLASSIC COLLECTION"
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 8)
	tagline.add_theme_color_override("font_color", P8.PINK)
	stack.add_child(tagline)

	var outer := PanelContainer.new()
	outer.custom_minimum_size = Vector2(292, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = P8.BLACK
	style.border_color = P8.BLUE
	style.set_border_width_all(1)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	outer.add_theme_stylebox_override("panel", style)
	stack.add_child(outer)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 8)
	outer.add_child(root_box)

	# --- Slot Selection Panel ---
	_slot_panel = VBoxContainer.new()
	_slot_panel.add_theme_constant_override("separation", 8)
	root_box.add_child(_slot_panel)

	var title := Label.new()
	title.text = "SELECT PROFILE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 8)
	title.add_theme_color_override("font_color", P8.WHITE)
	_slot_panel.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	_slot_panel.add_child(row)

	for i in 3:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(82, 68)
		btn.add_theme_font_size_override("font_size", 8)
		btn.pressed.connect(_on_slot_activated.bind(i))
		row.add_child(btn)
		_slot_buttons.append(btn)

	_hint_bar = HBoxContainer.new()
	_hint_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_hint_bar.add_theme_constant_override("separation", 4)
	_slot_panel.add_child(_hint_bar)

	if not OS.has_feature("web"):
		_quit_btn = Button.new()
		_quit_btn.text = "QUIT GAME"
		_quit_btn.custom_minimum_size = Vector2(0, 20)
		_quit_btn.add_theme_font_size_override("font_size", 8)
		_quit_btn.pressed.connect(func() -> void:
			ArcadeManager.play_ui("confirm")
			get_tree().quit()
		)
		_slot_panel.add_child(_quit_btn)

	# --- 3-Letter Initial Editor Panel ---
	_edit_panel = VBoxContainer.new()
	_edit_panel.visible = false
	_edit_panel.add_theme_constant_override("separation", 10)
	root_box.add_child(_edit_panel)

	_edit_title = Label.new()
	_edit_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit_title.add_theme_font_size_override("font_size", 8)
	_edit_title.add_theme_color_override("font_color", P8.PINK)
	_edit_panel.add_child(_edit_title)

	var letter_row := HBoxContainer.new()
	letter_row.alignment = BoxContainer.ALIGNMENT_CENTER
	letter_row.add_theme_constant_override("separation", 10)
	_edit_panel.add_child(letter_row)

	for i in 3:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(40, 42)
		var lbl := Label.new()
		lbl.text = "A"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 16)
		p.add_child(lbl)
		letter_row.add_child(p)
		_letter_panels.append(p)
		_letter_labels.append(lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 8)
	_edit_panel.add_child(btn_row)

	_save_btn = Button.new()
	_save_btn.text = "SAVE"
	_save_btn.custom_minimum_size = Vector2(88, 22)
	_save_btn.pressed.connect(_confirm_edit)
	btn_row.add_child(_save_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "BACK"
	cancel_btn.custom_minimum_size = Vector2(72, 22)
	cancel_btn.pressed.connect(func() -> void:
		ArcadeManager.play_ui("back")
		_editing = false
		_slot_panel.visible = true
		_edit_panel.visible = false
		_slot_buttons[_edit_slot].grab_focus()
	)
	btn_row.add_child(cancel_btn)

	_edit_hint_bar = HBoxContainer.new()
	_edit_hint_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_edit_hint_bar.add_theme_constant_override("separation", 4)
	_edit_panel.add_child(_edit_hint_bar)
	_refresh_hints()
