extends Control
## 320x240 (4:3) PICO-8 Arcade Hub running inside LowResViewport with mouse-forwarding.

const P8 := preload("res://shared/pico8.gd")
const GAME_TILE_SCRIPT := preload("res://hub/game_tile.gd")
const PROFILE_OVERLAY_SCRIPT := preload("res://hub/profile_overlay.gd")
const TITLE_OVERLAY_SCRIPT := preload("res://hub/title_overlay.gd")
const COLUMNS := 3
const IDLE_TO_TITLE_SEC := 15.0

const CATALOG := [
	{
		"id": "pong",
		"title": "PING",
		"year": "1972",
		"origin": "ARCADE ERA",
		"subtitle": "Classic 2-player paddle rally.",
		"history": "Inspired by Allan Alcorn's 1972 Atari hit Pong — the first smash arcade game, whose prototype famously jammed when the coin box overflowed with quarters.",
		"scene": "res://games/pong/pong.tscn",
		"icon": "pong",
		"color": P8.BLUE,
	},
	{
		"id": "asteroids",
		"title": "SPACE ROCKS",
		"year": "1979",
		"origin": "ARCADE ERA",
		"subtitle": "Vector ship & splitting rocks.",
		"history": "Inspired by Lyle Rains and Ed Logg's 1979 vector classic, which popularized Newtonian drift, wrap-around space, shooting saucers, and the risky Hyperspace button.",
		"scene": "res://games/asteroids/asteroids.tscn",
		"icon": "asteroids",
		"color": P8.PINK,
	},
	{
		"id": "breakout",
		"title": "BRICKOUT",
		"year": "1976",
		"origin": "ARCADE ERA",
		"subtitle": "Brick-smashing paddle arcade.",
		"history": "Inspired by the 1976 brick-breaker engineered in 4 days by Steve Wozniak and Steve Jobs — later expanded with armored stages and power-ups in 1986's Arkanoid.",
		"scene": "res://games/breakout/breakout.tscn",
		"icon": "breakout",
		"color": P8.ORANGE,
	},
	{
		"id": "snake",
		"title": "SLITHER",
		"year": "1976",
		"origin": "ARCADE ERA",
		"subtitle": "Grid growth & speed combos.",
		"history": "Inspired by 1976's Blockade by Gremlin Industries — the growing-trail concept that later became a global phenomenon on mobile phones.",
		"scene": "res://games/snake/snake.tscn",
		"icon": "snake",
		"color": P8.GREEN,
	},
	{
		"id": "invaders",
		"title": "ASTRO INTRUDERS",
		"year": "1978",
		"origin": "ARCADE ERA",
		"subtitle": "Marching aliens & pixel bunkers.",
		"history": "Inspired by Tomohiro Nishikado's 1978 shooter that sparked the golden age of arcades. Its accelerating heartbeat began as an accidental CPU speedup as aliens vanished.",
		"scene": "res://games/invaders/invaders.tscn",
		"icon": "invaders",
		"color": P8.PINK,
	},
	{
		"id": "pakku",
		"title": "PAKKU",
		"year": "1980",
		"origin": "ARCADE ERA",
		"subtitle": "Maze chomp & 4 ghost AIs.",
		"history": "Named after the Japanese chomping sound paku-paku, inspired by Toru Iwatani's 1980 maze classic that gave each of its four ghosts a distinct pursuit personality.",
		"scene": "res://games/pakku/pakku.tscn",
		"icon": "pakku",
		"color": P8.YELLOW,
	},
	{
		"id": "crawler",
		"title": "CRAWLER",
		"year": "1981",
		"origin": "ARCADE ERA",
		"subtitle": "Splitting crawler & mushroom field.",
		"history": "Inspired by Dona Bailey and Ed Logg's 1981 arcade classic pairing precision blasting with a reactive mushroom field.",
		"scene": "res://games/crawler/crawler.tscn",
		"icon": "crawler",
		"color": P8.RED,
	},
	{
		"id": "toady",
		"title": "TOADY",
		"year": "1981",
		"origin": "ARCADE ERA",
		"subtitle": "Traffic hops & river logs.",
		"history": "Inspired by 1981's arcade hit that traded lasers for pure timing across busy traffic lanes and drifting river logs.",
		"scene": "res://games/toady/toady.tscn",
		"icon": "toady",
		"color": P8.GREEN,
	},
	{
		"id": "skyshield",
		"title": "SKY SHIELD",
		"year": "1980",
		"origin": "ARCADE ERA",
		"subtitle": "Lead warheads & defend cities.",
		"history": "Inspired by Dave Theurer's 1980 cold-war arcade classic forcing players to lead incoming warheads with finite interceptor batteries.",
		"scene": "res://games/skyshield/skyshield.tscn",
		"icon": "skyshield",
		"color": P8.ORANGE,
	},
	{"title": "XALAXA", "year": "1981", "origin": "ARCADE ERA", "history": "Inspired by the 1981 space shooter that introduced swooping formations, Challenging Stages, and tractor-beam ship rescues for double firepower.", "color": P8.BLUE},
	{"title": "MOON DROP", "year": "1979", "origin": "ARCADE ERA", "history": "Inspired by 1979's vector thruster challenge of managing scarce fuel and gravity to touch down softly on jagged terrain.", "color": P8.LIGHT_GRAY},
	{"title": "VORTEX", "year": "1981", "origin": "ARCADE ERA", "history": "Inspired by one of the first color vector arcade games, projecting 3D geometric webs spun at blinding speed.", "color": P8.PINK},
	{"title": "STAR GUARD", "year": "1981", "origin": "ARCADE ERA", "history": "Inspired by Eugene Jarvis's 1981 arcade legend that pioneered the horizontal wrap-around world and top-of-screen scanner radar.", "color": P8.BLUE},
	{"title": "TETROMINO", "year": "1984", "origin": "ARCADE ERA", "history": "Inspired by Alexey Pajitnov's 1984 falling-block puzzle — one of the most timeless game designs ever created.", "color": P8.INDIGO},
	{"title": "TANK DUEL", "year": "1977", "origin": "ARCADE ERA", "history": "Inspired by 1977's head-to-head ricochet tank battles that proved how much tension two-player couch rivalries pack into one screen.", "color": P8.YELLOW},
	{"title": "BLASTMAN", "year": "1983", "origin": "ARCADE ERA", "history": "Inspired by 1983's soft-block maze brawler of chain-reaction blasts and fire-range power-ups.", "color": P8.RED},
	{"title": "BARREL RUN", "year": "1981", "origin": "ARCADE ERA", "history": "Inspired by Shigeru Miyamoto's 1981 single-screen jumping platformer that pioneered arcade storytelling.", "color": P8.ORANGE},
	{"title": "LINE CUT", "year": "1981", "origin": "ARCADE ERA", "history": "Inspired by 1981's abstract territory-claiming classic Qix — drawing risky laser lines to fence off space while dodging bouncing spark polygons.", "color": P8.PINK},
]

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
var _idle_timer := 0.0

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
	var out := {}
	for data in CATALOG:
		if data.has("id") and data.has("title"):
			out[str(data["id"])] = str(data["title"])
	return out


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
	var pad := ArcadeManager.using_gamepad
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
	if _idle_timer >= IDLE_TO_TITLE_SEC:
		_idle_timer = 0.0
		if _info_panel != null and _info_panel.visible:
			_info_panel.visible = false
		if _profile_overlay != null and _profile_overlay.visible:
			_profile_overlay.close()
		_title_overlay.open(_playable_count, _catalog_title_map())


func _on_screen_gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and is_inside_tree() and low_res_vp.is_inside_tree():
		_idle_timer = 0.0
		var scaled: InputEventMouse = event.duplicate()
		var scale_v := Vector2(320.0, 240.0) / screen_display.size
		scaled.position = event.position * scale_v
		scaled.global_position = scaled.position
		low_res_vp.push_input(scaled)


func _update_header() -> void:
	var player_tag := ArcadeManager.active_initials if ArcadeManager.has_active_profile() else "---"
	subtitle_label.text = "PLAYER:%s   %d/%d PLAYABLE" % [player_tag, _playable_count, CATALOG.size()]
	_refresh_tile_badges()


func _refresh_tile_badges() -> void:
	for tile in _tiles:
		if tile.playable and tile.game_id != "":
			var played := ArcadeManager.has_played_game(tile.game_id)
			var rank := ArcadeManager.get_player_rank(tile.game_id)
			tile.refresh_status(played, rank)


func _on_title_dismissed() -> void:
	ArcadeManager.title_dismissed = true
	if not ArcadeManager.has_active_profile():
		_profile_overlay.open()
	elif _selected_tile != null:
		_selected_tile.grab_focus()


func _on_profile_chosen(_initials: String) -> void:
	_update_header()
	if _selected_tile != null:
		_selected_tile.grab_focus()


func _input(event: InputEvent) -> void:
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
			var st := ArcadeManager.get_left_stick()
			var sx := st.x
			var sy := st.y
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
		var st := ArcadeManager.get_left_stick()
		var sx := st.x
		var sy := st.y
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
		_move_grid_focus(Vector2i(-1, 0))
	elif event.is_action_pressed("arcade_right"):
		get_viewport().set_input_as_handled()
		_move_grid_focus(Vector2i(1, 0))
	elif event.is_action_pressed("arcade_up"):
		get_viewport().set_input_as_handled()
		_move_grid_focus(Vector2i(0, -1))
	elif event.is_action_pressed("arcade_down"):
		get_viewport().set_input_as_handled()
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
	_info_meta.text = "%s  -  %s" % [data.get("year", "198X"), data.get("origin", "ARCADE")]
	_info_body.text = data.get("history", data.get("subtitle", ""))

	for child in _info_scores_box.get_children():
		child.queue_free()
	var game_id: String = data.get("id", "")
	if game_id != "":
		_info_scores_section.visible = true
		var top := ArcadeManager.get_top_scores(game_id)
		var rank_colors := [P8.YELLOW, P8.WHITE, P8.ORANGE]
		for rank in 3:
			var tag := "---"
			var pts_str := "000000"
			var col: Color = P8.DARK_GRAY
			if rank < top.size():
				tag = str(top[rank].get("initials", "---"))
				pts_str = "%06d" % int(top[rank].get("score", 0))
				col = rank_colors[rank]
			var lbl := Label.new()
			lbl.text = "%d. %s %s" % [rank + 1, tag, pts_str]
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
