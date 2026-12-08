extends Control
## 320x240 PICO-8 Arcade Title / Attract Screen modeled on the Pico Arcade cabinet cover art.

signal start_pressed

const P8 := preload("res://shared/pico8.gd")
const ATTRACT_IDLE_SEC := 12.0

# Chunky 5x7 pixel-block letters for the PICO ARCADE logo
const GLYPHS := {
	"P": [
		"11110",
		"11011",
		"11011",
		"11110",
		"11000",
		"11000",
		"11000",
	],
	"I": [
		"11111",
		"00110",
		"00110",
		"00110",
		"00110",
		"00110",
		"11111",
	],
	"C": [
		"01111",
		"11001",
		"11000",
		"11000",
		"11000",
		"11001",
		"01111",
	],
	"O": [
		"01110",
		"11011",
		"11011",
		"11011",
		"11011",
		"11011",
		"01110",
	],
	"A": [
		"01110",
		"11011",
		"11011",
		"11111",
		"11011",
		"11011",
		"11011",
	],
	"R": [
		"11110",
		"11011",
		"11011",
		"11110",
		"11010",
		"11011",
		"11011",
	],
	"D": [
		"11110",
		"11011",
		"11011",
		"11011",
		"11011",
		"11011",
		"11110",
	],
	"E": [
		"11111",
		"11000",
		"11000",
		"11110",
		"11000",
		"11000",
		"11111",
	],
}

const INVADER_A := [
	"001000100",
	"000101000",
	"001111100",
	"011010110",
	"111111111",
	"101111101",
	"101000101",
	"000101000",
]

const INVADER_B := [
	"001000100",
	"100101001",
	"101111101",
	"111010111",
	"111111111",
	"011111110",
	"001000100",
	"010000010",
]

var _t := 0.0
var _playable_count := 9
var _title_map: Dictionary = {}
var _press_label: Label
var _sub_row: HBoxContainer
var _copyright_label: Label
var _sub_label: Label
var _stars: Array[Dictionary] = []

# Attract-mode demo playback
var _demo_active := false
var _demo_pages: Array[Texture2D] = []
var _demo_title := ""
var _demo_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_init_stars()
	_build_labels()


func open(playable_count: int, title_map: Dictionary = {}) -> void:
	_playable_count = playable_count
	if not title_map.is_empty():
		_title_map = title_map
	_t = 0.0
	_stop_demo()
	if _sub_label != null:
		_sub_label.text = "%d CABINETS" % _playable_count
	visible = true
	queue_redraw()


func close() -> void:
	_stop_demo()
	visible = false


func handle_input(event: InputEvent) -> void:
	if not visible or _t < 0.15:
		return
	var trigger := false
	if event.is_action_pressed("arcade_start") or event.is_action_pressed("arcade_a"):
		trigger = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
			trigger = true
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_START, JOY_BUTTON_A]:
			trigger = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		trigger = true

	if trigger:
		get_viewport().set_input_as_handled()
		ArcadeManager.play_ui("launch")
		close()
		start_pressed.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _t >= 0.15:
		accept_event()
		ArcadeManager.play_ui("launch")
		close()
		start_pressed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	if _demo_active:
		_demo_t += delta
		var audio_t := ArcadeManager.get_demo_audio_time()
		if audio_t > 0.05 and absf(audio_t - _demo_t) < 0.25:
			_demo_t = audio_t
		var dur := float(ArcadeManager.DEMO_TOTAL_FRAMES) / ArcadeManager.DEMO_FPS
		if _demo_t >= dur:
			_stop_demo()
			_t = 0.0
		queue_redraw()
		return

	_t += delta
	# After sitting on the Title Screen, launch a random recorded Attract Mode demo if available
	if _t >= ATTRACT_IDLE_SEC:
		if _try_start_random_demo():
			return
	# Classic 80s arcade blink on PRESS START (72% on, 28% off)
	if _press_label != null:
		var phase := fmod(_t * 1.6, 1.0)
		_press_label.visible = phase < 0.72
		var flash := int(floorf(_t * 3.2)) % 2 == 0
		_press_label.add_theme_color_override("font_color", P8.WHITE if flash else P8.YELLOW)
	queue_redraw()


func _try_start_random_demo() -> bool:
	var gid := ArcadeManager.next_attract_demo()
	if gid == "":
		return false
	var pages := ArcadeManager.load_demo_pages(gid)
	if pages.is_empty():
		return false
	_demo_pages = pages
	_demo_title = str(_title_map.get(gid, gid.to_upper()))
	_demo_t = 0.0
	_demo_active = true
	ArcadeManager.play_demo_audio(gid)
	if _press_label != null:
		_press_label.visible = false
	if _sub_row != null:
		_sub_row.visible = false
	if _copyright_label != null:
		_copyright_label.visible = false
	queue_redraw()
	return true


func _stop_demo() -> void:
	if _demo_active:
		ArcadeManager.stop_demo_audio()
	_demo_active = false
	_demo_pages.clear()
	_demo_t = 0.0
	if _press_label != null:
		_press_label.visible = true
	if _sub_row != null:
		_sub_row.visible = true
	if _copyright_label != null:
		_copyright_label.visible = true


func _init_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1981
	var cols: Array[Color] = [P8.DARK_GRAY, P8.DARK_BLUE, P8.INDIGO, P8.LIGHT_GRAY]
	for i in 30:
		_stars.append({
			"x": rng.randi_range(16, 302),
			"y": rng.randi_range(8, 224),
			"col": cols[i % cols.size()],
			"twinkle": i % 5 == 0,
			"phase": rng.randf() * 6.28,
		})


func _build_labels() -> void:
	_press_label = Label.new()
	_press_label.text = "PRESS START"
	_press_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press_label.position = Vector2(0, 188)
	_press_label.size = Vector2(320, 20)
	_press_label.add_theme_font_size_override("font_size", 16)
	_press_label.add_theme_color_override("font_color", P8.WHITE)
	_press_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_press_label)

	_sub_row = HBoxContainer.new()
	_sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_sub_row.position = Vector2(0, 211)
	_sub_row.size = Vector2(320, 12)
	_sub_row.add_theme_constant_override("separation", 5)
	_sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sub_row)

	_sub_label = Label.new()
	_sub_label.text = "18 CABINETS"
	_sub_label.add_theme_font_size_override("font_size", 8)
	_sub_label.add_theme_color_override("font_color", P8.LIGHT_GRAY)
	_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_row.add_child(_sub_label)

	var sep_lbl := Label.new()
	sep_lbl.text = "-"
	sep_lbl.add_theme_font_size_override("font_size", 8)
	sep_lbl.add_theme_color_override("font_color", P8.DARK_GRAY)
	sep_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_row.add_child(sep_lbl)

	_sub_row.add_child(InputIcon.make("start"))
	_sub_row.add_child(InputIcon.make("a"))
	_sub_row.add_child(InputIcon.make("mouse"))

	_copyright_label = Label.new()
	_copyright_label.text = "(C) 2026 JORDAN BLAKEY - V" + str(ProjectSettings.get_setting("application/config/version", "DEV"))
	_copyright_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_copyright_label.position = Vector2(0, 227)
	_copyright_label.size = Vector2(320, 10)
	_copyright_label.add_theme_font_size_override("font_size", 8)
	_copyright_label.add_theme_color_override("font_color", P8.DARK_GRAY)
	_copyright_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_copyright_label)


func _draw() -> void:
	if _demo_active and not _demo_pages.is_empty():
		ArcadeManager.draw_demo_frame(self, _demo_pages, _demo_t)
		return

	# Deep space CRT backdrop
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)

	# Twinkling starfield
	for s in _stars:
		var sx: float = float(s["x"])
		var sy: float = float(s["y"])
		var col: Color = s["col"]
		if s["twinkle"] and int(floorf(_t * 3.0 + float(s["phase"]))) % 3 == 0:
			draw_rect(Rect2(sx - 1, sy, 3, 1), P8.WHITE, true)
			draw_rect(Rect2(sx, sy - 1, 1, 3), P8.WHITE, true)
		else:
			draw_rect(Rect2(sx, sy, 1, 1), col, true)

	# Upright arcade cabinet side racing stripes (inspired by itch cover art)
	_draw_cabinet_rails()

	# Flanking animated Astro Intruders (2 rows left & right of PICO)
	var inv_frame := int(floorf(_t * 2.2)) % 2
	var inv_bob := 1 if inv_frame == 1 else 0
	_draw_invader(24, 24 + inv_bob, P8.PINK, inv_frame)
	_draw_invader(46, 34 - inv_bob, P8.PINK, 1 - inv_frame)
	_draw_invader(24, 48 + inv_bob, P8.BLUE, 1 - inv_frame)
	_draw_invader(46, 56 - inv_bob, P8.BLUE, inv_frame)

	_draw_invader(278, 24 + inv_bob, P8.PINK, inv_frame)
	_draw_invader(256, 34 - inv_bob, P8.PINK, 1 - inv_frame)
	_draw_invader(278, 48 + inv_bob, P8.BLUE, 1 - inv_frame)
	_draw_invader(256, 56 - inv_bob, P8.BLUE, inv_frame)

	# Big chunky 3D PICO ARCADE pixel block logo
	_draw_block_word("PICO", 91, 22, 6, 1, P8.BLUE, P8.WHITE, P8.RED, P8.DARK_PURPLE, true)
	_draw_block_word("ARCADE", 72, 72, 5, 1, P8.YELLOW, P8.ORANGE, P8.RED, P8.DARK_PURPLE, false)

	# Bottom arcade cameo parade (Space Rocks + Pakku + Brickout + Slither)
	_draw_cameo_strip()


func _draw_cabinet_rails() -> void:
	# Left bezel racing stripes
	draw_rect(Rect2(0, 0, 12, 240), P8.DARK_BLUE, true)
	draw_rect(Rect2(2, 0, 3, 240), P8.RED, true)
	draw_rect(Rect2(5, 0, 2, 240), P8.ORANGE, true)
	draw_rect(Rect2(7, 0, 2, 240), P8.YELLOW, true)
	draw_rect(Rect2(11, 0, 1, 240), P8.INDIGO, true)
	# Right bezel racing stripes
	draw_rect(Rect2(308, 0, 12, 240), P8.DARK_BLUE, true)
	draw_rect(Rect2(315, 0, 3, 240), P8.RED, true)
	draw_rect(Rect2(313, 0, 2, 240), P8.ORANGE, true)
	draw_rect(Rect2(311, 0, 2, 240), P8.YELLOW, true)
	draw_rect(Rect2(308, 0, 1, 240), P8.INDIGO, true)


func _draw_block_word(word: String, start_x: int, start_y: int, cell: int, gap_cells: int, fill_col: Color, accent_col: Color, shadow_col: Color, deep_col: Color, white_rim: bool) -> void:
	var stride := (5 + gap_cells) * cell
	for ch_i in word.length():
		var ch := word.substr(ch_i, 1)
		if not GLYPHS.has(ch):
			continue
		var rows: Array = GLYPHS[ch]
		var ox := start_x + ch_i * stride
		# Pass 1: Deep 3D extrusion shadow
		for r in rows.size():
			var line: String = rows[r]
			for c in line.length():
				if line[c] == "1":
					draw_rect(Rect2(ox + c * cell + 4, start_y + r * cell + 4, cell, cell), deep_col, true)
		# Pass 2: Mid 3D red shadow
		for r in rows.size():
			var line: String = rows[r]
			for c in line.length():
				if line[c] == "1":
					draw_rect(Rect2(ox + c * cell + 2, start_y + r * cell + 2, cell, cell), shadow_col, true)
		# Pass 3: White rim (for PICO)
		if white_rim:
			for r in rows.size():
				var line: String = rows[r]
				for c in line.length():
					if line[c] == "1":
						draw_rect(Rect2(ox + c * cell - 1, start_y + r * cell - 1, cell + 2, cell + 2), accent_col, true)
		# Pass 4: Main block face + bevel shading
		for r in rows.size():
			var line: String = rows[r]
			for c in line.length():
				if line[c] == "1":
					var col := fill_col
					if not white_rim and r >= 5:
						col = accent_col
					elif white_rim and r == 6:
						col = P8.DARK_BLUE
					draw_rect(Rect2(ox + c * cell, start_y + r * cell, cell, cell), col, true)
					if white_rim and r == 0:
						draw_rect(Rect2(ox + c * cell, start_y + r * cell, cell, 1), P8.WHITE, true)


func _draw_invader(x: int, y: int, col: Color, frame: int) -> void:
	var pat: Array = INVADER_A if frame == 0 else INVADER_B
	for r in pat.size():
		var line: String = pat[r]
		for c in line.length():
			if line[c] == "1":
				draw_rect(Rect2(x + c * 2, y + r * 2, 2, 2), col, true)


func _draw_cameo_strip() -> void:
	# --- Left: Space Rocks blue ship shooting an asteroid ---
	var sx := 32
	var sy := 156
	# Ship body (angled up-right)
	draw_rect(Rect2(sx, sy + 6, 12, 6), P8.BLUE, true)
	draw_rect(Rect2(sx + 6, sy + 2, 10, 6), P8.BLUE, true)
	draw_rect(Rect2(sx + 12, sy, 6, 4), P8.WHITE, true)
	draw_rect(Rect2(sx + 2, sy + 12, 8, 4), P8.DARK_BLUE, true)
	# Thruster flame
	var flame := int(floorf(_t * 14.0)) % 2 == 0
	draw_rect(Rect2(sx - 4, sy + 10, 4, 4), P8.ORANGE if flame else P8.YELLOW, true)
	# Laser beam & target rock
	draw_line(Vector2(sx + 18, sy + 1), Vector2(sx + 48, sy - 16), P8.YELLOW, 2.0)
	draw_line(Vector2(sx + 18, sy + 1), Vector2(sx + 48, sy - 16), P8.WHITE, 1.0)
	var rx := 82
	var ry := 136
	draw_rect(Rect2(rx - 6, ry - 4, 14, 12), P8.BROWN, true)
	draw_rect(Rect2(rx - 4, ry - 6, 10, 16), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(rx - 2, ry - 2, 4, 4), P8.DARK_GRAY, true)
	if flame:
		draw_rect(Rect2(rx - 8, ry + 4, 2, 2), P8.YELLOW, true)
		draw_rect(Rect2(rx - 6, ry + 8, 2, 2), P8.ORANGE, true)

	# --- Center: Pakku chomping pellets + ghosts ---
	var mx := 124
	var my := 148
	draw_rect(Rect2(mx, my - 6, 68, 2), P8.BLUE, true)
	draw_rect(Rect2(mx, my + 24, 68, 2), P8.BLUE, true)
	# Red & Pink ghosts above/beside maze
	_draw_mini_ghost(mx + 16, my - 18, P8.RED)
	_draw_mini_ghost(mx + 44, my - 16, P8.PINK)
	# Pakku crisp green apple hero (stem + leaf + shine)
	var bob_p := -1 if int(floorf(_t * 8.0)) % 2 == 0 else 0
	var px := mx + 12
	var py := my + 4 + bob_p
	draw_rect(Rect2(px + 5, py - 3, 2, 3), P8.BROWN, true)
	draw_rect(Rect2(px + 7, py - 3, 3, 2), P8.DARK_GREEN, true)
	draw_rect(Rect2(px, py + 2, 12, 8), P8.GREEN, true)
	draw_rect(Rect2(px + 2, py, 8, 12), P8.GREEN, true)
	draw_rect(Rect2(px + 2, py + 2, 2, 3), P8.WHITE, true)
	draw_rect(Rect2(px + 6, py + 4, 2, 2), P8.BLACK, true)
	draw_rect(Rect2(px + 9, py + 4, 2, 2), P8.BLACK, true)
	# Pellets scrolling smoothly
	var pel_off := int(floorf(_t * 24.0)) % 8
	for i in 5:
		var dot_x := px + 18 + i * 8 - pel_off
		if dot_x > px + 12 and dot_x < mx + 64:
			draw_rect(Rect2(dot_x, py + 5, 2, 2), P8.PEACH, true)

	# --- Right: Brickout rainbow bricks + Slither green snake ---
	var bx := 228
	var by := 132
	var brick_cols: Array[Color] = [P8.RED, P8.ORANGE, P8.YELLOW, P8.GREEN, P8.BLUE]
	for r in brick_cols.size():
		for c in 4:
			draw_rect(Rect2(bx + c * 15, by + r * 5, 13, 3), brick_cols[r], true)
	# Paddle & bouncing ball
	draw_rect(Rect2(bx + 14, by + 32, 22, 3), P8.WHITE, true)
	var ball_y := by + 26 + int(roundf(sin(_t * 7.0) * 3.0))
	draw_rect(Rect2(bx + 24, ball_y, 3, 3), P8.YELLOW, true)
	# Slither snake + apple below bricks
	var sn_x := 222
	var sn_y := 172
	draw_rect(Rect2(sn_x, sn_y, 4, 4), P8.RED, true)
	draw_rect(Rect2(sn_x + 1, sn_y - 2, 2, 2), P8.GREEN, true)
	var segs: Array[Vector2i] = [
		Vector2i(14, 0), Vector2i(18, 0), Vector2i(22, 0), Vector2i(26, 2),
		Vector2i(30, 4), Vector2i(34, 4), Vector2i(38, 2), Vector2i(42, 0),
		Vector2i(46, 0), Vector2i(50, 2),
	]
	for i in segs.size():
		var col := P8.GREEN if i % 2 == 0 else P8.DARK_GREEN
		draw_rect(Rect2(sn_x + segs[i].x, sn_y + segs[i].y, 4, 4), col, true)
	draw_rect(Rect2(sn_x + 15, sn_y + 1, 1, 1), P8.WHITE, true)


func _draw_mini_ghost(x: int, y: int, col: Color) -> void:
	# Mini Junk Food chaser (Cheeseburger if red, Pink Donut if pink!)
	if col == P8.RED:
		draw_rect(Rect2(x + 1, y, 10, 3), P8.ORANGE, true)
		draw_rect(Rect2(x, y + 3, 12, 2), P8.RED, true)
		draw_rect(Rect2(x, y + 5, 12, 2), P8.YELLOW, true)
		draw_rect(Rect2(x, y + 7, 12, 3), P8.BROWN, true)
		draw_rect(Rect2(x + 1, y + 10, 10, 2), P8.ORANGE, true)
	else:
		draw_rect(Rect2(x + 2, y, 8, 12), P8.ORANGE, true)
		draw_rect(Rect2(x, y + 2, 12, 8), P8.ORANGE, true)
		draw_rect(Rect2(x + 2, y, 8, 7), P8.PINK, true)
		draw_rect(Rect2(x, y + 2, 12, 5), P8.PINK, true)
		draw_rect(Rect2(x + 4, y + 4, 4, 4), P8.BLACK, true)
	draw_rect(Rect2(x + 3, y + 2, 2, 2), P8.WHITE, true)
	draw_rect(Rect2(x + 7, y + 2, 2, 2), P8.WHITE, true)
	draw_rect(Rect2(x + 4, y + 3, 1, 1), P8.BLACK, true)
	draw_rect(Rect2(x + 8, y + 3, 1, 1), P8.BLACK, true)
