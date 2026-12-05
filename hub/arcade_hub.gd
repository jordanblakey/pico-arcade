extends Control

const GAME_TILE_SCRIPT := preload("res://hub/game_tile.gd")
const PROFILE_OVERLAY_SCRIPT := preload("res://hub/profile_overlay.gd")
const COLUMNS := 3

const CATALOG := [
	{
		"id": "pong",
		"title": "PONG",
		"year": "1972",
		"origin": "ATARI",
		"subtitle": "Classic 2-player paddle rally.",
		"history": "Created by Allan Alcorn as a training exercise for Atari co-founder Nolan Bushnell, Pong became the first commercially successful video game. Its coin-op prototype famously jammed at a Sunnyvale tavern because the coin box overflowed with quarters.",
		"scene": "res://games/pong/pong.tscn",
		"icon": "pong",
		"color": Color(0.22, 0.96, 1.0),
	},
	{
		"id": "asteroids",
		"title": "ASTEROIDS",
		"year": "1979",
		"origin": "ATARI",
		"subtitle": "Neon vector ship, splitting rocks & hyperspace.",
		"history": "Designed by Lyle Rains and Ed Logg, Asteroids popularized crisp vector-monitor graphics and Newtonian thrust physics. Players mastered screen-wrapping and the risky Hyperspace button while dodging splitting boulders and ruthless UFOs.",
		"scene": "res://games/asteroids/asteroids.tscn",
		"icon": "asteroids",
		"color": Color(1.0, 0.42, 0.88),
	},
	{
		"id": "breakout",
		"title": "BREAKOUT",
		"year": "1976",
		"origin": "ATARI",
		"subtitle": "Brick-smashing paddle arcade.",
		"history": "Conceptualized by Nolan Bushnell and Steve Bristow as a single-player evolution of Pong, Breakout was famously engineered in four days by Steve Wozniak (with Steve Jobs). It later inspired Apple II hardware design and the entire brick-breaker genre.",
		"scene": "res://games/breakout/breakout.tscn",
		"icon": "breakout",
		"color": Color(1.0, 0.78, 0.35),
	},
	{
		"title": "SNAKE",
		"year": "1976",
		"origin": "GREMLIN",
		"subtitle": "Neon grid growth & speed combos.",
		"history": "Born in arcades as Blockade by Gremlin Industries, the growing-trail concept became a global phenomenon two decades later when Nokia pre-installed Snake on hundreds of millions of mobile phones.",
		"color": Color(0.45, 1.0, 0.55),
	},
	{
		"title": "INVADERS",
		"year": "1978",
		"origin": "TAITO",
		"subtitle": "Marching alien waves & bunkers.",
		"history": "Tomohiro Nishikado's Space Invaders sparked the golden age of arcade games. Its iconic accelerating heartbeat tempo was actually an accidental side effect of the CPU running faster as fewer aliens remained on screen.",
		"color": Color(0.76, 0.62, 1.0),
	},
	{
		"title": "PAC-MAZE",
		"year": "1980",
		"origin": "NAMCO",
		"subtitle": "Dot-chomping maze chase.",
		"history": "Inspired by a pizza with a missing slice, Toru Iwatani designed Pac-Man to appeal beyond sci-fi shooters. Each of the four ghosts runs a distinct pursuit algorithm, turning a simple maze into a timeless game of routing and baiting.",
		"color": Color(1.0, 0.90, 0.25),
	},
	{
		"title": "CENTIPEDE",
		"year": "1981",
		"origin": "ATARI",
		"subtitle": "Mushroom field blaster.",
		"history": "Co-designed by Dona Bailey and Ed Logg, Centipede paired trackball precision with a reactive mushroom battlefield. Shooting any segment splits the centipede into two independent chains racing toward the player.",
		"color": Color(1.0, 0.45, 0.45),
	},
	{
		"title": "FROGGER",
		"year": "1981",
		"origin": "KONAMI",
		"subtitle": "Dodge traffic & hop across rivers.",
		"history": "Konami's Frogger traded lasers for pure timing and rhythm, challenging players to read opposing lanes of traffic and drifting logs. Its instant readability made it an enduring arcade staple.",
		"color": Color(0.35, 0.95, 0.55),
	},
	{
		"title": "MISSILE CMD",
		"year": "1980",
		"origin": "ATARI",
		"subtitle": "Defend neon cities from falling warheads.",
		"history": "Created by Dave Theurer during the height of Cold War tension, Missile Command forced players to lead incoming MIRV warheads with finite interceptor batteries and make agonizing choices over which cities to save.",
		"color": Color(1.0, 0.55, 0.25),
	},
	{
		"title": "GALAGA",
		"year": "1981",
		"origin": "NAMCO",
		"subtitle": "Diving starfighter swarms.",
		"history": "The sequel to Galaxian introduced swooping entry formations, bonus Challenging Stages, and the unforgettable tractor-beam mechanic that lets players rescue a captured ship for double firepower.",
		"color": Color(0.35, 0.75, 1.0),
	},
	{
		"title": "LUNAR LANDER",
		"year": "1979",
		"origin": "ATARI",
		"subtitle": "Gentle thrust physics touch-down.",
		"history": "Adapting 1969 text-based mainframe simulations onto a vector monitor, Atari's Lunar Lander challenged players to manage scarce fuel and gravity to set down softly on treacherous crags.",
		"color": Color(0.85, 0.90, 1.0),
	},
	{
		"title": "TEMPEST",
		"year": "1981",
		"origin": "ATARI",
		"subtitle": "Tube-shooter neon geometry.",
		"history": "Dave Theurer's Tempest was one of the first color vector arcade games, projecting 3D geometric webs that players rotated around with a high-speed spinner dial while fending off lane-crawling flippers.",
		"color": Color(1.0, 0.35, 0.85),
	},
	{
		"title": "DEFENDER",
		"year": "1981",
		"origin": "WILLIAMS",
		"subtitle": "Side-scrolling rescue shooter.",
		"history": "Eugene Jarvis's Defender pioneered the horizontal wrap-around world and top-of-screen scanner radar, demanding blistering speed as players rescued humanoids from alien landers mid-air.",
		"color": Color(0.30, 0.95, 0.85),
	},
	{
		"title": "TETROMINO",
		"year": "1984",
		"origin": "PAJITNOV",
		"subtitle": "Falling block line-clear puzzle.",
		"history": "Created by Alexey Pajitnov on an Electronika 60 computer in Moscow, falling-tetromino puzzles became one of the most universal game designs ever made, thriving on every platform from arcades to handhelds.",
		"color": Color(0.65, 0.55, 1.0),
	},
	{
		"title": "TANK DUEL",
		"year": "1977",
		"origin": "ATARI",
		"subtitle": "Ricochet combat arena.",
		"history": "Inspired by Kee Games' 1974 Tank and bundled as Combat with the Atari 2600, head-to-head ricochet tank battles proved how much tension two-player couch rivalries can pack into a single screen.",
		"color": Color(0.95, 0.75, 0.35),
	},
	{
		"title": "BOMBER GRID",
		"year": "1983",
		"origin": "HUDSON SOFT",
		"subtitle": "Blast maze walls & outsmart rivals.",
		"history": "Shinichi Nakamoto's grid-bombing formula turned soft-block mazes, chain-reaction blasts, and fire-range power-ups into one of gaming's greatest local multiplayer battlegrounds.",
		"color": Color(1.0, 0.45, 0.35),
	},
	{
		"title": "BARREL JUMP",
		"year": "1981",
		"origin": "NINTENDO",
		"subtitle": "Climb girders & dodge rolling hazards.",
		"history": "Shigeru Miyamoto's Donkey Kong introduced single-screen jumping platformers, storytelling cutscenes, and a jump-man carpenter who would go on to define console gaming.",
		"color": Color(1.0, 0.60, 0.30),
	},
	{
		"title": "FLAPPY NEON",
		"year": "2013",
		"origin": "DOTGEARS",
		"subtitle": "One-button endless pipe gauntlet.",
		"history": "Dong Nguyen's Flappy Bird proved that pure 1980s one-button arcade difficulty still captivates players decades later — instant restarts, unforgiving gravity, and 'just one more try' tension.",
		"color": Color(0.35, 0.95, 1.0),
	},
]

@onready var scroll_container: ScrollContainer = $Margin/VBox/ScrollContainer
@onready var game_grid: GridContainer = $Margin/VBox/ScrollContainer/GridCenter/GameGrid
@onready var subtitle_label: Label = $Margin/VBox/Header/SubtitleLabel
@onready var footer_label: Label = $Margin/VBox/FooterLabel

var _tiles: Array[Button] = []
var _tile_data: Dictionary = {}
var _stick_dir := Vector2i.ZERO
var _selected_tile: Button
var _playable_count := 0

# Profile selector overlay
var _profile_overlay: CanvasLayer

# Cartridge Info / History modal nodes
var _info_layer: CanvasLayer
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

	footer_label.text = "Z / A: PLAY   •   X / B: HISTORY & SCORES   •   ESC / START: SWITCH PLAYER"
	_build_info_modal()

	_profile_overlay = PROFILE_OVERLAY_SCRIPT.new()
	add_child(_profile_overlay)
	_profile_overlay.profile_chosen.connect(_on_profile_chosen)

	_update_header()

	if _tiles.size() > 0:
		_selected_tile = _tiles[0]

	if not ArcadeManager.has_active_profile():
		_profile_overlay.open()
	elif _selected_tile != null:
		_selected_tile.grab_focus()


func _update_header() -> void:
	var player_tag := ArcadeManager.active_initials if ArcadeManager.has_active_profile() else "---"
	subtitle_label.text = "PLAYER: %s   •   %d / %d PLAYABLE" % [player_tag, _playable_count, CATALOG.size()]
	_refresh_tile_badges()


func _refresh_tile_badges() -> void:
	for tile in _tiles:
		if tile.playable and tile.game_id != "":
			var played := ArcadeManager.has_played_game(tile.game_id)
			var rank := ArcadeManager.get_player_rank(tile.game_id)
			tile.refresh_status(played, rank)


func _on_profile_chosen(_initials: String) -> void:
	_update_header()
	if _selected_tile != null:
		_selected_tile.grab_focus()


func _input(event: InputEvent) -> void:
	# Profile overlay owns all input while visible
	if _profile_overlay != null and _profile_overlay.visible:
		return

	# Modal open: route input exclusively to the Cartridge History modal
	if _info_layer.visible:
		if event.is_action_pressed("arcade_b") or event.is_action_pressed("arcade_start") or (event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_I or event.physical_keycode == KEY_BACKSPACE)):
			get_viewport().set_input_as_handled()
			_close_info_modal()
		elif event.is_action_pressed("arcade_a"):
			get_viewport().set_input_as_handled()
			var focused := get_viewport().gui_get_focus_owner()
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
			var sy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
			var sx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
			var dir := Vector2i(
				-1 if sx < -0.55 else (1 if sx > 0.55 else 0),
				-1 if sy < -0.55 else (1 if sy > 0.55 else 0)
			)
			if dir != Vector2i.ZERO and dir != _stick_dir:
				_move_modal_focus(dir.y if dir.y != 0 else dir.x)
			if (absf(sx) < 0.3 and absf(sy) < 0.3) or dir != Vector2i.ZERO:
				_stick_dir = dir
		return

	# Shelf view: universal arcade_* actions + Left Stick + right-click
	if event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		get_viewport().set_input_as_handled()
		var sx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		var sy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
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
		_open_info_for_current()
		return

	if event.is_action_pressed("arcade_start"):
		get_viewport().set_input_as_handled()
		_profile_overlay.open()
		return

	if event.is_action_pressed("arcade_a"):
		get_viewport().set_input_as_handled()
		var focused := get_viewport().gui_get_focus_owner()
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
	var focused := get_viewport().gui_get_focus_owner()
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
	_tiles[next_idx].grab_focus()
	scroll_container.ensure_control_visible(_tiles[next_idx])


func _on_tile_focused(tile: Button) -> void:
	_selected_tile = tile


func _on_tile_pressed(tile: Button) -> void:
	_selected_tile = tile
	if tile.playable:
		ArcadeManager.mark_game_played(tile.game_id)
		get_tree().change_scene_to_file(tile.scene_path)
	else:
		_open_info_modal(tile)


func _open_info_for_current() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused is Button and _tile_data.has(focused):
		_open_info_modal(focused)
	elif _selected_tile != null:
		_open_info_modal(_selected_tile)


func _open_info_modal(tile: Button) -> void:
	_selected_tile = tile
	var data: Dictionary = _tile_data[tile]
	var accent: Color = data.get("color", Color(0.22, 0.96, 1.0))

	_info_title.text = data.get("title", "UNTITLED")
	_info_title.add_theme_color_override("font_color", accent)
	_info_meta.text = "ORIGINAL RELEASE: %s   •   %s" % [data.get("year", "198X"), data.get("origin", "ARCADE")]
	_info_body.text = data.get("history", data.get("subtitle", ""))

	# Populate compact Top-3 cabinet leaderboard for score-based games
	for child in _info_scores_box.get_children():
		child.queue_free()
	var game_id: String = data.get("id", "")
	if game_id != "":
		_info_scores_section.visible = true
		var top := ArcadeManager.get_top_scores(game_id)
		var rank_colors := [
			Color(1.0, 0.86, 0.30),
			Color(0.82, 0.88, 0.96),
			Color(0.95, 0.62, 0.38),
		]
		for rank in 3:
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 24)
			var tag := "---"
			var pts_str := "000000"
			var col: Color = Color(0.45, 0.52, 0.62, 0.7)
			if rank < top.size():
				tag = str(top[rank].get("initials", "---"))
				pts_str = "%06d" % int(top[rank].get("score", 0))
				col = rank_colors[rank]
			var lbl := Label.new()
			lbl.text = "%d.   %s   %s" % [rank + 1, tag, pts_str]
			lbl.add_theme_font_size_override("font_size", 16)
			lbl.add_theme_color_override("font_color", col)
			row.add_child(lbl)
			_info_scores_box.add_child(row)
	else:
		_info_scores_section.visible = false

	_info_play_btn.visible = tile.playable
	_info_layer.visible = true
	if tile.playable:
		_info_play_btn.grab_focus()
	else:
		_info_close_btn.grab_focus()


func _close_info_modal() -> void:
	_info_layer.visible = false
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
	var focused := get_viewport().gui_get_focus_owner()
	var idx := btns.find(focused)
	if idx == -1:
		btns[0].grab_focus()
	else:
		btns[(idx + dir + btns.size()) % btns.size()].grab_focus()


func _build_info_modal() -> void:
	_info_layer = CanvasLayer.new()
	_info_layer.layer = 90
	_info_layer.visible = false
	add_child(_info_layer)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.02, 0.06, 0.82)
	_info_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_info_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.06, 0.13, 0.98)
	style.border_color = Color(0.22, 0.96, 1.0, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 30
	style.content_margin_right = 30
	style.content_margin_top = 26
	style.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	_info_title = Label.new()
	_info_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_title.add_theme_font_size_override("font_size", 32)
	vbox.add_child(_info_title)

	_info_meta = Label.new()
	_info_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_meta.add_theme_font_size_override("font_size", 13)
	_info_meta.add_theme_color_override("font_color", Color(0.68, 0.78, 0.9, 0.95))
	vbox.add_child(_info_meta)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_info_body = Label.new()
	_info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_body.custom_minimum_size = Vector2(500, 0)
	_info_body.add_theme_font_size_override("font_size", 15)
	_info_body.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 0.95))
	vbox.add_child(_info_body)

	_info_scores_section = VBoxContainer.new()
	_info_scores_section.add_theme_constant_override("separation", 6)
	vbox.add_child(_info_scores_section)

	var score_sep := HSeparator.new()
	_info_scores_section.add_child(score_sep)

	var score_hdr := Label.new()
	score_hdr.text = "TOP 3 HIGH SCORES"
	score_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_hdr.add_theme_font_size_override("font_size", 13)
	score_hdr.add_theme_color_override("font_color", Color(1.0, 0.42, 0.88, 0.95))
	_info_scores_section.add_child(score_hdr)

	_info_scores_box = VBoxContainer.new()
	_info_scores_box.add_theme_constant_override("separation", 4)
	_info_scores_section.add_child(_info_scores_box)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	_info_play_btn = Button.new()
	_info_play_btn.text = "PLAY GAME"
	_info_play_btn.custom_minimum_size = Vector2(180, 42)
	_info_play_btn.pressed.connect(func() -> void:
		if _selected_tile != null and _selected_tile.playable:
			ArcadeManager.mark_game_played(_selected_tile.game_id)
			get_tree().change_scene_to_file(_selected_tile.scene_path)
	)
	btn_row.add_child(_info_play_btn)

	_info_close_btn = Button.new()
	_info_close_btn.text = "BACK (X / B)"
	_info_close_btn.custom_minimum_size = Vector2(160, 42)
	_info_close_btn.pressed.connect(_close_info_modal)
	btn_row.add_child(_info_close_btn)
