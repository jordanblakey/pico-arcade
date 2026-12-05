extends Button
## Square arcade cartridge tile for the Arcade Hub grid.

var game_id: String = ""
var title_text: String = ""
var subtitle_text: String = ""
var scene_path: String = ""
var icon_type: String = "locked"
var accent_color: Color = Color(0.22, 0.96, 1.0)
var playable: bool = false
var has_played: bool = false
var medal_rank: int = 0  # 1 = Gold, 2 = Silver, 3 = Bronze, 0 = None


func setup(data: Dictionary) -> void:
	game_id = data.get("id", "")
	title_text = data.get("title", "UNTITLED")
	subtitle_text = data.get("subtitle", "COMING SOON")
	scene_path = data.get("scene", "")
	icon_type = data.get("icon", "locked")
	accent_color = data.get("color", Color(0.35, 0.45, 0.58))
	playable = scene_path != ""

	custom_minimum_size = Vector2(250, 210)
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if playable else Control.CURSOR_ARROW

	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	queue_redraw()


func refresh_status(played: bool, rank: int) -> void:
	has_played = played
	medal_rank = rank
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var active := has_focus() or is_hovered()
	var col := accent_color if playable else Color(0.42, 0.50, 0.62)

	# State-tinted card background & border color
	var bg := Color(0.045, 0.05, 0.09, 0.85)
	var frame_col := col
	if playable:
		match medal_rank:
			1:  # Gold
				bg = Color(0.24, 0.18, 0.04, 0.96)
				frame_col = Color(1.0, 0.85, 0.24)
			2:  # Silver
				bg = Color(0.14, 0.19, 0.27, 0.96)
				frame_col = Color(0.84, 0.91, 1.0)
			3:  # Bronze
				bg = Color(0.22, 0.12, 0.07, 0.96)
				frame_col = Color(0.92, 0.56, 0.30)
			_:
				if has_played:
					bg = Color(0.06, 0.15, 0.22, 0.96)
					frame_col = Color(0.22, 0.96, 1.0)
				else:
					bg = Color(0.055, 0.06, 0.11, 0.95)
					frame_col = Color(0.42, 0.52, 0.68)

	if active:
		bg = bg.lightened(0.09)
	draw_rect(rect, bg, true)

	# Subtle metallic sheen strip at top of card
	if playable and (medal_rank > 0 or has_played):
		draw_rect(Rect2(0, 5, size.x, 34), Color(frame_col.r, frame_col.g, frame_col.b, 0.10), true)

	# Top accent bar
	var bar_alpha := 1.0 if active else (0.85 if (playable and (medal_rank > 0 or has_played)) else (0.45 if playable else 0.22))
	draw_rect(Rect2(0, 0, size.x, 6), Color(frame_col.r, frame_col.g, frame_col.b, bar_alpha), true)

	# Outer border (glows bright when focused)
	var border_w := 3.5 if has_focus() else (2.5 if is_hovered() else (2.0 if (medal_rank > 0 or has_played) else 1.5))
	var border_alpha := 1.0 if has_focus() else (0.9 if is_hovered() else (0.85 if medal_rank > 0 else (0.65 if has_played else (0.35 if playable else 0.22))))
	draw_rect(rect.grow(-border_w * 0.5), Color(frame_col.r, frame_col.g, frame_col.b, border_alpha), false, border_w)

	# Mini vector icon in the upper-middle area
	var cx := size.x * 0.5
	var cy := size.y * 0.44
	_draw_icon(Vector2(cx, cy), frame_col if medal_rank > 0 else col, 1.0 if playable else 0.35)

	# Title & state label using the active global theme font (Silkscreen)
	var font := get_theme_default_font()
	var title_col := Color(0.96, 0.98, 1.0) if playable else Color(0.55, 0.62, 0.72, 0.75)
	if has_focus() and playable:
		title_col = frame_col
	draw_string(font, Vector2(12, size.y - 44), title_text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24, 18, title_col)

	var badge := "COMING SOON"
	if playable:
		match medal_rank:
			1: badge = "GOLD #1"
			2: badge = "SILVER #2"
			3: badge = "BRONZE #3"
			_: badge = "PLAYED" if has_played else "NOT PLAYED"
	var badge_col := Color(frame_col.r, frame_col.g, frame_col.b, 0.95) if playable else Color(0.45, 0.52, 0.62, 0.65)

	if playable and medal_rank >= 1 and medal_rank <= 3:
		var text_w := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var icon_d := 12.0
		var gap := 7.0
		var start_x := (size.x - (icon_d + gap + text_w)) * 0.5
		var medal_pos := Vector2(start_x + icon_d * 0.5, size.y - 24.5)
		draw_circle(medal_pos, 7.5, Color(frame_col.r, frame_col.g, frame_col.b, 0.30))
		draw_circle(medal_pos, 5.5, frame_col)
		draw_arc(medal_pos, 3.3, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, 0.72), 1.1, true)
		draw_string(font, Vector2(start_x + icon_d + gap, size.y - 20), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, badge_col)
	else:
		draw_string(font, Vector2(12, size.y - 20), badge, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24, 12, badge_col)


func _draw_icon(center: Vector2, col: Color, alpha: float) -> void:
	var c := Color(col.r, col.g, col.b, alpha)
	var glow := Color(col.r, col.g, col.b, alpha * 0.3)

	match icon_type:
		"pong":
			# Left & right paddles + center dashed line + ball
			draw_rect(Rect2(center.x - 58, center.y - 24, 8, 40), c, true)
			draw_rect(Rect2(center.x + 50, center.y - 12, 8, 40), c, true)
			for i in 5:
				draw_rect(Rect2(center.x - 1, center.y - 26 + i * 12, 2, 6), Color(c.r, c.g, c.b, 0.45), true)
			draw_circle(center + Vector2(-14, -8), 7.0, glow)
			draw_circle(center + Vector2(-14, -8), 4.5, Color(1, 1, 1, alpha))

		"asteroids":
			# Mini vector ship + laser + jagged rock
			var ship := PackedVector2Array([
				center + Vector2(-18, -8),
				center + Vector2(-42, -20),
				center + Vector2(-36, -8),
				center + Vector2(-42, 4),
				center + Vector2(-18, -8),
			])
			draw_polyline(ship, glow, 5.0, true)
			draw_polyline(ship, c, 2.0, true)
			draw_line(center + Vector2(-14, -8), center + Vector2(14, -8), Color(1.0, 0.35, 0.85, alpha), 2.5, true)
			var rock := PackedVector2Array([
				center + Vector2(26, -24),
				center + Vector2(46, -18),
				center + Vector2(52, 2),
				center + Vector2(36, 18),
				center + Vector2(18, 12),
				center + Vector2(16, -10),
				center + Vector2(26, -24),
			])
			draw_polyline(rock, Color(0.76, 0.62, 1.0, alpha * 0.35), 5.0, true)
			draw_polyline(rock, Color(0.76, 0.62, 1.0, alpha), 2.0, true)

		"breakout":
			# Mini 3-row colorful brick wall + bouncing ball + paddle
			var row_cols := [
				Color(1.0, 0.35, 0.45, alpha),
				Color(1.0, 0.75, 0.25, alpha),
				Color(0.35, 0.96, 0.55, alpha),
			]
			for r in 3:
				for b in 4:
					if r == 2 and b == 2:
						continue  # Smashed gap!
					var bx := center.x - 46 + b * 24
					var by := center.y - 26 + r * 11
					draw_rect(Rect2(bx, by, 20, 7), row_cols[r], true)
			# Ball + paddle
			draw_circle(center + Vector2(8, 10), 6.0, glow)
			draw_circle(center + Vector2(8, 10), 3.5, Color(1, 1, 1, alpha))
			draw_rect(Rect2(center.x - 24, center.y + 24, 48, 7), c, true)

		_:
			# Minimalist arcade cartridge outline
			var cart := Rect2(center.x - 24, center.y - 26, 48, 52)
			draw_rect(cart, Color(c.r, c.g, c.b, alpha * 0.12), true)
			draw_rect(cart, c, false, 2.0)
			draw_rect(Rect2(center.x - 16, center.y - 18, 32, 20), Color(c.r, c.g, c.b, alpha * 0.45), false, 1.5)
			for i in 4:
				draw_line(
					Vector2(center.x - 12 + i * 8, center.y + 16),
					Vector2(center.x - 12 + i * 8, center.y + 24),
					c, 2.0
				)
