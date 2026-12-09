extends Control
## 320x240 (4:3) PICO-8 Arcade Hub running inside LowResViewport with mouse-forwarding.

const P8 := preload("res://shared/pico8.gd")
const GAME_TILE_SCRIPT := preload("res://hub/game_tile.gd")
const PROFILE_OVERLAY_SCRIPT := preload("res://hub/profile_overlay.gd")
const TITLE_OVERLAY_SCRIPT := preload("res://hub/title_overlay.gd")
const COLUMNS := 3
const IDLE_TO_TITLE_SEC := 15.0
const MENU_REPEAT_DELAY_SEC := 0.35
const MENU_REPEAT_INTERVAL_SEC := 0.12
const CATALOG := ArcadeCatalog.ENTRIES
const SORT_MODES := ["year", "playtime", "status", "alpha"]
const SORT_LABELS := {
	"year": "YEAR",
	"playtime": "PLAYTIME",
	"status": "STATUS",
	"alpha": "A-Z",
}

@onready var low_res_vp: SubViewport = $LowResViewport
@onready var hub_ui: Control = $LowResViewport/HubUI
@onready var screen_display: TextureRect = $Center/Frame/ScreenDisplay
@onready var scroll_container: ScrollContainer = $LowResViewport/HubUI/Margin/VBox/ScrollContainer
@onready var game_grid: GridContainer = $LowResViewport/HubUI/Margin/VBox/ScrollContainer/GridCenter/GameGrid
@onready var subtitle_label: Label = $LowResViewport/HubUI/Margin/VBox/Header/SubtitleLabel
@onready var footer_label: Label = $LowResViewport/HubUI/Margin/VBox/FooterLabel

var _tiles: Array[Button] = []
var _tile_data: Dictionary = {}
var _stick_dir := Vector2i.ZERO
var _selected_tile: Button
var _playable_count := 0

var _profile_overlay: Control
var _title_overlay: Control
var _footer_bar: HBoxContainer
var _sort_btn: Button
var _sort_mode := "year"
var _idle_timer := 0.0
var _menu_repeat_dir := Vector2i.ZERO
var _menu_repeat_timer := 0.0

var _info_panel: Control
var _info_title: Label
var _info_meta: Label
var _info_body: Label
var _info_scores_section: VBoxContainer
var _info_scores_box: VBoxContainer
var _info_play_btn: Button
var _info_close_btn: Button


func _ready() -> void:
	game_grid.columns = COLUMNS
	_playable_count = 0

	for data in CATALOG:
		var tile: Button = GAME_TILE_SCRIPT.new()
		tile.setup(data)
		if tile.playable:
			_playable_count += 1
		tile.pressed.connect(_on_tile_pressed.bind(tile))
		tile.focus_entered.connect(_on_tile_focused.bind(tile))
		tile.mouse_entered.connect(_on_tile_focused.bind(tile))
		game_grid.add_child(tile)
		_tiles.append(tile)
		_tile_data[tile] = data

	footer_label.visible = false
	_sort_mode = ArcadeManager.get_hub_sort()
	if not SORT_MODES.has(_sort_mode):
		_sort_mode = "year"
	_build_sort_button()
	_build_footer_bar()
	ArcadeManager.input_mode_changed.connect(_on_input_mode_changed)
	_build_info_modal()

	_profile_overlay = PROFILE_OVERLAY_SCRIPT.new()
	hub_ui.add_child(_profile_overlay)
	_profile_overlay.profile_chosen.connect(_on_profile_chosen)

	_title_overlay = TITLE_OVERLAY_SCRIPT.new()
	hub_ui.add_child(_title_overlay)
	_title_overlay.start_pressed.connect(_on_title_dismissed)

	screen_display.gui_input.connect(_on_screen_gui_input)
	_apply_sort(false)
	_update_header()

	if _tiles.size() > 0:
		_selected_tile = _tiles[0]

	if not ArcadeManager.title_dismissed:
		_title_overlay.open(_playable_count, _catalog_title_map())
	elif not ArcadeManager.has_active_profile():
		_profile_overlay.open()
	elif _selected_tile != null:
		_selected_tile.grab_focus()


func _catalog_title_map() -> Dictionary:
	return ArcadeCatalog.get_title_map()


func _build_sort_button() -> void:
	# Replace subtitle row with an HBox holding PLAYER status + clickable SORT pill
	var parent := subtitle_label.get_parent()
	var idx := subtitle_label.get_index()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.remove_child(subtitle_label)
	var sub_pad := StyleBoxEmpty.new()
	sub_pad.content_margin_bottom = 2
	subtitle_label.add_theme_stylebox_override("normal", sub_pad)
	row.add_child(subtitle_label)

	_sort_btn = Button.new()
	_sort_btn.focus_mode = Control.FOCUS_NONE
	_sort_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sort_btn.add_theme_font_size_override("font_size", 8)
	_sort_btn.add_theme_color_override("font_color", P8.YELLOW)
	_sort_btn.add_theme_color_override("font_hover_color", P8.WHITE)
	var st_n := StyleBoxFlat.new()
	st_n.bg_color = P8.DARK_BLUE
	st_n.border_color = P8.BLUE
	st_n.set_border_width_all(1)
	st_n.content_margin_left = 4
	st_n.content_margin_right = 4
	st_n.content_margin_top = 0
	st_n.content_margin_bottom = 2
	var st_h := st_n.duplicate() as StyleBoxFlat
	st_h.border_color = P8.WHITE
	_sort_btn.add_theme_stylebox_override("normal", st_n)
	_sort_btn.add_theme_stylebox_override("hover", st_h)
	_sort_btn.add_theme_stylebox_override("pressed", st_h)
	_sort_btn.pressed.connect(_cycle_sort_mode)
	row.add_child(_sort_btn)

	parent.add_child(row)
	parent.move_child(row, idx)


func _cycle_sort_mode() -> void:
	var cur_i := SORT_MODES.find(_sort_mode)
	_sort_mode = SORT_MODES[(cur_i + 1) % SORT_MODES.size()]
	ArcadeManager.set_hub_sort(_sort_mode)
	ArcadeManager.play_ui("move")
	_apply_sort(true)
	_update_header()


func _apply_sort(keep_focus: bool) -> void:
	var prev_tile := _selected_tile
	_tiles.sort_custom(func(a: Button, b: Button) -> bool:
		var da: Dictionary = _tile_data[a]
		var db: Dictionary = _tile_data[b]
		var ya := int(str(da.get("year", "9999")))
		var yb := int(str(db.get("year", "9999")))
		var ta := str(da.get("title", ""))
		var tb := str(db.get("title", ""))
		match _sort_mode:
			"playtime":
				var pa: float = ArcadeManager.get_playtime(a.game_id) if a.playable else -1.0
				var pb: float = ArcadeManager.get_playtime(b.game_id) if b.playable else -1.0
				if not is_equal_approx(pa, pb):
					return pa > pb
				if a.playable != b.playable:
					return a.playable
				return ya < yb if ya != yb else ta < tb
			"status":
				var sa := _tile_status_rank(a)
				var sb := _tile_status_rank(b)
				if sa != sb:
					return sa < sb
				return ya < yb if ya != yb else ta < tb
			"alpha":
				return ta < tb
			_:  # "year" — authentic 1972 -> 1984 museum timeline
				if ya != yb:
					return ya < yb
				if a.playable != b.playable:
					return a.playable
				return ta < tb
	)
	for i in _tiles.size():
		game_grid.move_child(_tiles[i], i)
	if keep_focus and prev_tile != null and _tiles.has(prev_tile):
		prev_tile.grab_focus()
		scroll_container.ensure_control_visible(prev_tile)


func _tile_status_rank(tile: Button) -> int:
	if not tile.playable:
		return 50
	var r: int = ArcadeManager.get_player_rank(tile.game_id)
	if r >= 1 and r <= 3:
		return r          # 1 = Gold, 2 = Silver, 3 = Bronze
	if ArcadeManager.has_played_game(tile.game_id):
		return 10         # Played (no podium yet)
	return 20             # New / Unplayed


func _build_footer_bar() -> void:
	_footer_bar = HBoxContainer.new()
	_footer_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_footer_bar.add_theme_constant_override("separation", 4)
	footer_label.get_parent().add_child(_footer_bar)
	_refresh_footer_bar()


func _on_input_mode_changed(_is_gamepad: bool) -> void:
	if is_inside_tree():
		_refresh_footer_bar()


func _refresh_footer_bar() -> void:
	if _footer_bar == null:
		return
	for c in _footer_bar.get_children():
		c.queue_free()
	var pad: bool = ArcadeManager.using_gamepad
	if pad:
		_add_footer_hint(InputIcon.make("a"), "PLAY")
		_add_footer_spacer()
		_add_footer_hint(InputIcon.make("b"), "INFO")
		_add_footer_spacer()
		_add_footer_hint(InputIcon.make("start"), "PLAYER")
	else:
		_add_footer_hint(InputIcon.make_key("Z"), "PLAY")
		_add_footer_spacer()
		_add_footer_hint(InputIcon.make_key("X"), "INFO")
		_add_footer_spacer()
		_add_footer_hint(InputIcon.make_key("ESC"), "PLAYER")


func _add_footer_hint(icon: Control, txt: String) -> void:
	_footer_bar.add_child(icon)
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", P8.LIGHT_GRAY)
	_footer_bar.add_child(lbl)


func _add_footer_spacer() -> void:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(6, 1)
	_footer_bar.add_child(sp)


func _process(delta: float) -> void:
	if _title_overlay == null or _title_overlay.visible:
		_idle_timer = 0.0
		return
	_idle_timer += delta
	_update_menu_repeat(delta)
	if _idle_timer >= IDLE_TO_TITLE_SEC:
		_idle_timer = 0.0
		if _info_panel != null and _info_panel.visible:
			_info_panel.visible = false
		if _profile_overlay != null and _profile_overlay.visible:
			_profile_overlay.close()
		_title_overlay.open(_playable_count, _catalog_title_map())


func _update_menu_repeat(delta: float) -> void:
	if _info_panel.visible or (_profile_overlay != null and _profile_overlay.visible):
		_menu_repeat_dir = Vector2i.ZERO
		_menu_repeat_timer = 0.0
		return
	var held_dir := Vector2i(
		-1 if Input.is_action_pressed("arcade_left") else (1 if Input.is_action_pressed("arcade_right") else 0),
		-1 if Input.is_action_pressed("arcade_up") else (1 if Input.is_action_pressed("arcade_down") else 0)
	)
	if held_dir == Vector2i.ZERO:
		_menu_repeat_dir = Vector2i.ZERO
		_menu_repeat_timer = 0.0
		return
	if held_dir != _menu_repeat_dir:
		_menu_repeat_dir = held_dir
		_menu_repeat_timer = 0.0
		return
	_menu_repeat_timer += delta
	var repeat_period := MENU_REPEAT_DELAY_SEC if _menu_repeat_timer < MENU_REPEAT_DELAY_SEC else MENU_REPEAT_INTERVAL_SEC
	if _menu_repeat_timer >= repeat_period:
		_menu_repeat_timer -= repeat_period
		_move_grid_focus(_menu_repeat_dir)


func _on_screen_gui_input(event: InputEvent) -> void:
	var is_touch: bool = event is InputEventScreenTouch or event is InputEventScreenDrag
	var is_mouse: bool = event is InputEventMouse and not ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false)
	if (is_touch or is_mouse) and is_inside_tree() and low_res_vp.is_inside_tree():
		_idle_timer = 0.0
		var scaled: InputEvent = event.duplicate()
		var scale_v := Vector2(320.0, 240.0) / screen_display.size
		var event_position: Vector2 = event.get("position")
		scaled.set("position", event_position * scale_v)
		scaled.set("global_position", event_position * scale_v)
		low_res_vp.push_input(scaled)


func _update_header() -> void:
	var player_tag: String = ArcadeManager.active_initials if ArcadeManager.has_active_profile() else "---"
	subtitle_label.text = "PLAYER:%s  %d/%d" % [player_tag, _playable_count, CATALOG.size()]
	if _sort_btn != null:
		_sort_btn.text = "SORT:%s" % str(SORT_LABELS.get(_sort_mode, "YEAR"))
	_refresh_tile_badges()


func _refresh_tile_badges() -> void:
	for tile in _tiles:
		if tile.playable and tile.game_id != "":
			var played: bool = ArcadeManager.has_played_game(tile.game_id)
			var rank: int = ArcadeManager.get_player_rank(tile.game_id)
			tile.refresh_status(played, rank)


func _on_title_dismissed() -> void:
	ArcadeManager.title_dismissed = true
	if not ArcadeManager.has_active_profile():
		_profile_overlay.open()
	elif _selected_tile != null:
		_selected_tile.grab_focus()


func _on_profile_chosen(_initials: String) -> void:
	_apply_sort(false)
	_update_header()
	if _selected_tile != null:
		_selected_tile.grab_focus()


func _input(event: InputEvent) -> void:
	ArcadeManager.notify_input(event)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventMouseMotion:
		_idle_timer = 0.0
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.35:
		_idle_timer = 0.0

	if _title_overlay != null and _title_overlay.visible:
		_title_overlay.handle_input(event)
		return

	if _profile_overlay != null and _profile_overlay.visible:
		_profile_overlay.handle_input(event)
		return

	if _info_panel.visible:
		if event.is_action_pressed("arcade_b") or event.is_action_pressed("arcade_start") or (event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_I or event.physical_keycode == KEY_BACKSPACE)):
			get_viewport().set_input_as_handled()
			_close_info_modal()
		elif event.is_action_pressed("arcade_a"):
			get_viewport().set_input_as_handled()
			var focused := low_res_vp.gui_get_focus_owner()
			if focused is BaseButton:
				focused.pressed.emit()
		elif event.is_action_pressed("arcade_up") or event.is_action_pressed("arcade_left"):
			get_viewport().set_input_as_handled()
			_move_modal_focus(-1)
		elif event.is_action_pressed("arcade_down") or event.is_action_pressed("arcade_right"):
			get_viewport().set_input_as_handled()
			_move_modal_focus(1)
		elif event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_Y or event.axis == JOY_AXIS_LEFT_X):
			get_viewport().set_input_as_handled()
			var st: Vector2 = ArcadeManager.get_left_stick()
			var sx: float = st.x
			var sy: float = st.y
			var dir := Vector2i(
				-1 if sx < -0.55 else (1 if sx > 0.55 else 0),
				-1 if sy < -0.55 else (1 if sy > 0.55 else 0)
			)
			if dir != Vector2i.ZERO and dir != _stick_dir:
				_move_modal_focus(dir.y if dir.y != 0 else dir.x)
			if (absf(sx) < 0.3 and absf(sy) < 0.3) or dir != Vector2i.ZERO:
				_stick_dir = dir
		return

	if event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		get_viewport().set_input_as_handled()
		var st: Vector2 = ArcadeManager.get_left_stick()
		var sx: float = st.x
		var sy: float = st.y
		var dir := Vector2i(
			-1 if sx < -0.55 else (1 if sx > 0.55 else 0),
			-1 if sy < -0.55 else (1 if sy > 0.55 else 0)
		)
		if dir != Vector2i.ZERO and dir != _stick_dir:
			_move_grid_focus(dir)
		if (absf(sx) < 0.3 and absf(sy) < 0.3) or dir != Vector2i.ZERO:
			_stick_dir = dir
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		var hovered := _tile_at_screen_pos(event.position)
		if hovered != null:
			hovered.grab_focus()
			_open_info_modal(hovered)
		else:
			_open_info_for_current()
		return

	if (event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_TAB or event.physical_keycode == KEY_F)) or (event is InputEventJoypadButton and event.pressed and (event.button_index == JOY_BUTTON_Y or event.button_index == JOY_BUTTON_RIGHT_SHOULDER)):
		get_viewport().set_input_as_handled()
		_cycle_sort_mode()
		return

	if event.is_action_pressed("arcade_start"):
		get_viewport().set_input_as_handled()
		ArcadeManager.play_ui("pause")
		_profile_overlay.open()
		return

	if event.is_action_pressed("arcade_a"):
		get_viewport().set_input_as_handled()
		var focused := low_res_vp.gui_get_focus_owner()
		if focused is BaseButton:
			focused.pressed.emit()
		elif _tiles.size() > 0:
			_tiles[0].grab_focus()
	elif event.is_action_pressed("arcade_b") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_I):
		get_viewport().set_input_as_handled()
		_open_info_for_current()
	elif event.is_action_pressed("arcade_left"):
		get_viewport().set_input_as_handled()
		_menu_repeat_dir = Vector2i(-1, 0)
		_menu_repeat_timer = 0.0
		_move_grid_focus(Vector2i(-1, 0))
	elif event.is_action_pressed("arcade_right"):
		get_viewport().set_input_as_handled()
		_menu_repeat_dir = Vector2i(1, 0)
		_menu_repeat_timer = 0.0
		_move_grid_focus(Vector2i(1, 0))
	elif event.is_action_pressed("arcade_up"):
		get_viewport().set_input_as_handled()
		_menu_repeat_dir = Vector2i(0, -1)
		_menu_repeat_timer = 0.0
		_move_grid_focus(Vector2i(0, -1))
	elif event.is_action_pressed("arcade_down"):
		get_viewport().set_input_as_handled()
		_menu_repeat_dir = Vector2i(0, 1)
		_menu_repeat_timer = 0.0
		_move_grid_focus(Vector2i(0, 1))


func _move_grid_focus(delta: Vector2i) -> void:
	if _tiles.is_empty():
		return
	var focused := low_res_vp.gui_get_focus_owner()
	var idx := _tiles.find(focused)
	if idx == -1:
		_tiles[0].grab_focus()
		return

	var col := idx % COLUMNS
	var row := floori(float(idx) / float(COLUMNS))
	var total_rows := ceili(float(_tiles.size()) / float(COLUMNS))

	col = clampi(col + delta.x, 0, COLUMNS - 1)
	row = clampi(row + delta.y, 0, total_rows - 1)
	var next_idx := mini(row * COLUMNS + col, _tiles.size() - 1)
	if next_idx != idx:
		ArcadeManager.play_ui("move")
	_tiles[next_idx].grab_focus()
	scroll_container.ensure_control_visible(_tiles[next_idx])


func _on_tile_focused(tile: Button) -> void:
	_selected_tile = tile


func _on_tile_pressed(tile: Button) -> void:
	_selected_tile = tile
	if tile.playable:
		ArcadeManager.play_ui("launch")
		ArcadeManager.mark_game_played(tile.game_id)
		get_tree().call_deferred("change_scene_to_file", tile.scene_path)
	else:
		_open_info_modal(tile)


func _tile_at_screen_pos(screen_pos: Vector2) -> Button:
	if screen_display == null or screen_display.size.x <= 0.0 or screen_display.size.y <= 0.0:
		return null
	var local := screen_pos - screen_display.global_position
	var vp_pos := local * (Vector2(320.0, 240.0) / screen_display.size)
	if not scroll_container.get_global_rect().has_point(vp_pos):
		return null
	for tile in _tiles:
		if tile.get_global_rect().has_point(vp_pos):
			return tile
	return null


func _open_info_for_current() -> void:
	var focused := low_res_vp.gui_get_focus_owner()
	if focused is Button and _tile_data.has(focused):
		_open_info_modal(focused)
	elif _selected_tile != null:
		_open_info_modal(_selected_tile)


func _open_info_modal(tile: Button) -> void:
	_selected_tile = tile
	var data: Dictionary = _tile_data[tile]
	var accent: Color = data.get("color", P8.BLUE)

	_info_title.text = data.get("title", "UNTITLED")
	_info_title.add_theme_color_override("font_color", accent)
	var game_id: String = data.get("id", "")
	var pt: float = ArcadeManager.get_playtime(game_id)
	if pt >= 1.0:
		_info_meta.text = "%s  -  PLAYED %s" % [data.get("year", "198X"), ArcadeManager.format_playtime(pt)]
	else:
		_info_meta.text = "%s  -  %s" % [data.get("year", "198X"), data.get("origin", "ARCADE")]
	_info_body.text = data.get("history", data.get("subtitle", ""))

	for child in _info_scores_box.get_children():
		child.queue_free()
	if game_id != "":
		_info_scores_section.visible = true
		var top: Array = ArcadeManager.get_top_scores(game_id)
		var rank_colors := [P8.YELLOW, P8.WHITE, P8.ORANGE]
		for rank_index in 3:
			var tag: String = "---"
			var pts_str := "000000"
			var col: Color = P8.DARK_GRAY
			if rank_index < top.size():
				tag = str(top[rank_index].get("initials", "---"))
				pts_str = "%06d" % int(top[rank_index].get("score", 0))
				col = rank_colors[rank_index]
			var lbl := Label.new()
			lbl.text = "%d. %s %s" % [rank_index + 1, tag, pts_str]
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", 8)
			lbl.add_theme_color_override("font_color", col)
			_info_scores_box.add_child(lbl)
	else:
		_info_scores_section.visible = false

	_info_play_btn.visible = tile.playable
	_info_panel.visible = true
	ArcadeManager.play_ui("confirm")
	if tile.playable:
		_info_play_btn.grab_focus()
	else:
		_info_close_btn.grab_focus()


func _close_info_modal() -> void:
	ArcadeManager.play_ui("back")
	_info_panel.visible = false
	if _selected_tile != null:
		_selected_tile.grab_focus()


func _move_modal_focus(dir: int) -> void:
	var btns: Array[Button] = []
	if _info_play_btn.visible:
		btns.append(_info_play_btn)
	btns.append(_info_close_btn)
	if btns.size() <= 1:
		btns[0].grab_focus()
		return
	var focused := low_res_vp.gui_get_focus_owner()
	var idx := btns.find(focused)
	if idx == -1:
		btns[0].grab_focus()
	else:
		btns[(idx + dir + btns.size()) % btns.size()].grab_focus()


func _build_info_modal() -> void:
	_info_panel = Control.new()
	_info_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_info_panel.visible = false
	hub_ui.add_child(_info_panel)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = P8.BLACK
	_info_panel.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_info_panel.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(292, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = P8.DARK_BLUE
	style.border_color = P8.BLUE
	style.set_border_width_all(1)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	_info_title = Label.new()
	_info_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_title.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_info_title)

	_info_meta = Label.new()
	_info_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_meta.add_theme_font_size_override("font_size", 8)
	_info_meta.add_theme_color_override("font_color", P8.LIGHT_GRAY)
	vbox.add_child(_info_meta)

	_info_body = Label.new()
	_info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_body.custom_minimum_size = Vector2(268, 0)
	_info_body.add_theme_font_size_override("font_size", 8)
	_info_body.add_theme_color_override("font_color", P8.WHITE)
	vbox.add_child(_info_body)

	_info_scores_section = VBoxContainer.new()
	_info_scores_section.add_theme_constant_override("separation", 3)
	vbox.add_child(_info_scores_section)

	var score_hdr := Label.new()
	score_hdr.text = "- TOP 3 SCORES -"
	score_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_hdr.add_theme_font_size_override("font_size", 8)
	score_hdr.add_theme_color_override("font_color", P8.PINK)
	_info_scores_section.add_child(score_hdr)

	_info_scores_box = VBoxContainer.new()
	_info_scores_box.add_theme_constant_override("separation", 2)
	_info_scores_section.add_child(_info_scores_box)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	_info_play_btn = Button.new()
	_info_play_btn.text = "PLAY"
	_info_play_btn.custom_minimum_size = Vector2(88, 22)
	_info_play_btn.pressed.connect(func() -> void:
		if _selected_tile != null and _selected_tile.playable:
			ArcadeManager.mark_game_played(_selected_tile.game_id)
			get_tree().change_scene_to_file(_selected_tile.scene_path)
	)
	btn_row.add_child(_info_play_btn)

	_info_close_btn = Button.new()
	_info_close_btn.text = "BACK"
	_info_close_btn.custom_minimum_size = Vector2(76, 22)
	_info_close_btn.pressed.connect(_close_info_modal)
	btn_row.add_child(_info_close_btn)
