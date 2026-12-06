class_name InputIcon
extends Control
## Crisp 1-bit PICO-8 pixel glyphs for Gamepad & Keyboard input hints.
## Designed for native 320x240 UI overlays (zero alpha, integer-snapped pixels).

const P8 := preload("res://shared/pico8.gd")

const LETTER_A := [
	"010",
	"101",
	"111",
	"101",
	"101",
]

const LETTER_B := [
	"110",
	"101",
	"110",
	"101",
	"110",
]

const KEY_TOKENS := ["Z", "X", "W", "A", "S", "D", "R", "I", "ESC", "SPACE", "SHIFT", "ENTER", "UP", "DOWN", "LEFT", "RIGHT"]

var glyph := "a"
var key_label := ""


static func make(glyph_id: String) -> InputIcon:
	var icon := InputIcon.new()
	icon.glyph = glyph_id
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	match glyph_id:
		"start":
			icon.custom_minimum_size = Vector2(11, 9)
		"mouse":
			icon.custom_minimum_size = Vector2(7, 9)
		"arrows":
			icon.custom_minimum_size = Vector2(14, 9)
		_:
			icon.custom_minimum_size = Vector2(9, 9)
	return icon


static func make_key(label: String) -> InputIcon:
	var icon := InputIcon.new()
	icon.glyph = "key"
	icon.key_label = label.to_upper()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var w := maxi(9, icon.key_label.length() * 6 + 3)
	icon.custom_minimum_size = Vector2(float(w), 9)
	return icon


static func populate_control_row(container: HBoxContainer, key_text: String) -> void:
	# Protect compound direction phrases like "LEFT/RIGHT" and normalize "OR" separators before splitting
	var safe := key_text.to_upper().replace("LEFT/RIGHT", "LEFT_RIGHT").replace("UP/DOWN", "UP_DOWN")
	safe = safe.replace("  OR  ", " / ").replace(" OR ", " / ")
	var raw_parts := safe.split("/", false)
	var parts: Array[String] = []
	for p in raw_parts:
		var clean := p.strip_edges()
		if clean != "":
			parts.append(clean)

	for i in parts.size():
		if i > 0:
			var slash := Label.new()
			slash.text = "/"
			slash.add_theme_font_size_override("font_size", 8)
			slash.add_theme_color_override("font_color", P8.DARK_GRAY)
			container.add_child(slash)

		var tok := parts[i]
		match tok:
			"A":
				container.add_child(make("a"))
			"B":
				container.add_child(make("b"))
			"D-PAD", "DPAD":
				container.add_child(make("dpad"))
				container.add_child(_mini_label("D-PAD", P8.BLUE))
			"ARROWS":
				container.add_child(make("arrows"))
				container.add_child(_mini_label("ARROWS", P8.BLUE))
			"WASD":
				container.add_child(make("arrows"))
				container.add_child(_mini_label("WASD", P8.BLUE))
			"MOUSE":
				container.add_child(make("mouse"))
				container.add_child(_mini_label("MOUSE", P8.BLUE))
			"CLICK", "LMB":
				container.add_child(make("mouse"))
			"START":
				container.add_child(make("start"))
				container.add_child(_mini_label("START", P8.BLUE))
			"LEFT_RIGHT":
				container.add_child(make("dpad_lr"))
				container.add_child(_mini_label("L/R", P8.BLUE))
			"UP_DOWN":
				container.add_child(make("dpad"))
				container.add_child(_mini_label("U/D", P8.BLUE))
			_:
				if KEY_TOKENS.has(tok):
					container.add_child(make_key(tok))
				else:
					container.add_child(_mini_label(tok.replace("_", "/"), P8.BLUE))


static func populate_bezel_bar(container: HBoxContainer, hint_text: String) -> void:
	for c in container.get_children():
		c.queue_free()
	var norm := hint_text.replace("·", "•")
	var segments := norm.split("•", false)
	for s_i in segments.size():
		var seg := segments[s_i].strip_edges()
		if seg == "":
			continue
		if s_i > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(7, 1)
			container.add_child(gap)
		var colon := seg.find(":")
		if colon == -1:
			container.add_child(_bezel_label(seg, P8.LIGHT_GRAY))
			continue
		var left := seg.substr(0, colon).strip_edges()
		var right := seg.substr(colon + 1).strip_edges()
		var left_u := left.to_upper()
		if left_u.begins_with("HOLD "):
			container.add_child(_bezel_label("HOLD", P8.DARK_GRAY))
			left = left.substr(5).strip_edges()
		_populate_bezel_keys(container, left)
		if right != "":
			container.add_child(_bezel_label(right, P8.LIGHT_GRAY))


static func _populate_bezel_keys(container: HBoxContainer, key_text: String) -> void:
	var safe := key_text.to_upper().replace("LEFT/RIGHT", "LEFT_RIGHT").replace("UP/DOWN", "UP_DOWN")
	safe = safe.replace("  OR  ", " / ").replace(" OR ", " / ")
	var raw_parts := safe.split("/", false)
	var parts: Array[String] = []
	for p in raw_parts:
		var clean := p.strip_edges()
		if clean != "":
			parts.append(clean)
	for i in parts.size():
		if i > 0:
			container.add_child(_bezel_label("/", P8.DARK_GRAY))
		var tok := parts[i]
		match tok:
			"A":
				container.add_child(make("a"))
			"B":
				container.add_child(make("b"))
			"D-PAD", "DPAD":
				container.add_child(make("dpad"))
			"STICK":
				container.add_child(_bezel_label("STICK", P8.INDIGO))
			"ARROWS":
				container.add_child(make("arrows"))
			"WASD":
				container.add_child(_bezel_label("WASD", P8.INDIGO))
			"MOUSE", "CLICK", "LMB":
				container.add_child(make("mouse"))
			"START":
				container.add_child(make("start"))
			"LEFT_RIGHT":
				container.add_child(make("dpad_lr"))
			"UP_DOWN":
				container.add_child(make("dpad"))
			_:
				if KEY_TOKENS.has(tok):
					container.add_child(make_key(tok))
				else:
					container.add_child(_bezel_label(tok.replace("_", "/"), P8.INDIGO))


static func _bezel_label(txt: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", col)
	return lbl


static func _mini_label(txt: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _draw() -> void:
	match glyph:
		"a":
			_draw_round_button(P8.GREEN, P8.DARK_GREEN, P8.BLACK, LETTER_A)
		"b":
			_draw_round_button(P8.RED, P8.DARK_PURPLE, P8.WHITE, LETTER_B)
		"dpad":
			_draw_dpad(false)
		"dpad_lr":
			_draw_dpad(true)
		"arrows":
			_draw_arrows_cluster()
		"start":
			_draw_start()
		"mouse":
			_draw_mouse()
		"key":
			_draw_keycap()


func _draw_round_button(fill_col: Color, shade_col: Color, letter_col: Color, bitmap: Array) -> void:
	# Crisp 9x9 circular arcade button
	draw_rect(Rect2(2, 0, 5, 9), fill_col, true)
	draw_rect(Rect2(1, 1, 7, 7), fill_col, true)
	draw_rect(Rect2(0, 2, 9, 5), fill_col, true)
	# Bottom bevel shade
	draw_rect(Rect2(2, 8, 5, 1), shade_col, true)
	draw_rect(Rect2(1, 7, 1, 1), shade_col, true)
	draw_rect(Rect2(7, 7, 1, 1), shade_col, true)
	# Top-left shine pixel
	draw_rect(Rect2(2, 1, 1, 1), P8.WHITE, true)
	# Centered 3x5 pixel letter
	for r in bitmap.size():
		var row: String = bitmap[r]
		for c in row.length():
			if row[c] == "1":
				draw_rect(Rect2(3 + c, 2 + r, 1, 1), letter_col, true)


func _draw_dpad(highlight_lr: bool) -> void:
	var base := P8.LIGHT_GRAY
	var arm_h := P8.YELLOW if highlight_lr else P8.LIGHT_GRAY
	draw_rect(Rect2(3, 0, 3, 9), base, true)
	draw_rect(Rect2(0, 3, 9, 3), arm_h, true)
	draw_rect(Rect2(3, 0, 3, 1), P8.WHITE, true)
	draw_rect(Rect2(0, 3, 3, 1), P8.WHITE, true)
	draw_rect(Rect2(6, 3, 3, 1), P8.WHITE, true)
	draw_rect(Rect2(3, 8, 3, 1), P8.DARK_GRAY, true)
	draw_rect(Rect2(0, 5, 3, 1), P8.DARK_GRAY, true)
	draw_rect(Rect2(6, 5, 3, 1), P8.DARK_GRAY, true)
	draw_rect(Rect2(4, 4, 1, 1), P8.DARK_GRAY, true)


func _draw_arrows_cluster() -> void:
	# Recognizable 14x9 inverted-T 4-arrow keyboard cluster (4x4 keycaps with 1px gaps)
	var keys := [
		Vector2(5, 0),  # Up
		Vector2(0, 5),  # Left
		Vector2(5, 5),  # Down
		Vector2(10, 5), # Right
	]
	for k in keys:
		draw_rect(Rect2(k.x, k.y, 4, 4), P8.LIGHT_GRAY, true)
		draw_rect(Rect2(k.x, k.y, 4, 1), P8.WHITE, true)
		draw_rect(Rect2(k.x, k.y + 3, 4, 1), P8.DARK_GRAY, true)


func _draw_keycap() -> void:
	var w := size.x
	var h := size.y
	# Compact 9px-tall retro keycap matching (A)/(B)/D-Pad/Arrows height
	draw_rect(Rect2(0, 0, w, h), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(0, 0, w, 1), P8.WHITE, true)
	draw_rect(Rect2(0, h - 1, w, 1), P8.DARK_GRAY, true)
	var font := get_theme_default_font()
	var text_w := font.get_string_size(key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var tx := floorf((w - text_w) * 0.5)
	draw_string(font, Vector2(tx, 7), key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.BLACK)


func _draw_start() -> void:
	draw_rect(Rect2(1, 2, 9, 5), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(0, 3, 11, 3), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(1, 2, 9, 1), P8.WHITE, true)
	draw_rect(Rect2(1, 6, 9, 1), P8.DARK_GRAY, true)
	draw_rect(Rect2(4, 3, 1, 3), P8.BLACK, true)
	draw_rect(Rect2(5, 3, 1, 3), P8.BLACK, true)
	draw_rect(Rect2(6, 4, 1, 1), P8.BLACK, true)


func _draw_mouse() -> void:
	draw_rect(Rect2(1, 0, 5, 9), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(0, 1, 7, 7), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(1, 1, 2, 3), P8.YELLOW, true)
	draw_rect(Rect2(3, 0, 1, 4), P8.DARK_GRAY, true)
	draw_rect(Rect2(0, 4, 7, 1), P8.DARK_GRAY, true)
	draw_rect(Rect2(1, 8, 5, 1), P8.DARK_GRAY, true)
