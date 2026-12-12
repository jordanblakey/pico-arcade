extends Button
## Compact 92x66 PICO-8 cartridge tile for the 320x240 Arcade Hub grid (zero alpha!).

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN := preload("res://shared/fonts/Silkscreen-Regular.ttf")

var game_id: String = ""
var title_text: String = ""
var subtitle_text: String = ""
var scene_path: String = ""
var icon_type: String = "locked"
var accent_color: Color = P8.BLUE
var playable: bool = false
var has_played: bool = false
var medal_rank: int = 0  # 1 = Gold, 2 = Silver, 3 = Bronze, 0 = None


func setup(data: Dictionary) -> void:
	game_id = data.get("id", "")
	title_text = data.get("title", "UNTITLED")
	subtitle_text = data.get("subtitle", "COMING SOON")
	scene_path = data.get("scene", "")
	icon_type = data.get("icon", "locked")
	accent_color = data.get("color", P8.INDIGO)
	playable = scene_path != ""

	custom_minimum_size = Vector2(92, 66)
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

	# Strict PICO-8 16-color card background & frame (zero alpha!)
	var bg: Color = P8.BLACK
	var frame_col: Color = P8.DARK_GRAY
	if playable:
		match medal_rank:
			1:  # Gold
				bg = P8.BROWN
				frame_col = P8.YELLOW
			2:  # Silver
				bg = P8.DARK_GRAY
				frame_col = P8.WHITE
			3:  # Bronze
				bg = P8.DARK_PURPLE
				frame_col = P8.ORANGE
			_:
				if has_played:
					bg = P8.DARK_BLUE
					frame_col = P8.BLUE
				else:
					bg = P8.DARK_BLUE
					frame_col = P8.INDIGO

	draw_rect(rect, bg, true)
	# Top 3px PICO-8 cartridge header strip
	draw_rect(Rect2(0, 0, size.x, 3), P8.WHITE if has_focus() else frame_col, true)
	# Crisp 1px (or 2px focused) border
	var border_col: Color = P8.WHITE if has_focus() else (P8.BLUE if active else frame_col)
	draw_rect(rect, border_col, false, 2.0 if has_focus() else 1.0)

	# Mini PICO-8 pixel icon
	var cx := floorf(size.x * 0.5)
	var cy := 25.0
	_draw_icon(Vector2(cx, cy), frame_col if medal_rank > 0 else (accent_color if playable else P8.DARK_GRAY))

	# Crisp 8px Silkscreen title
	var title_col: Color = P8.WHITE if playable else P8.DARK_GRAY
	if has_focus() and playable:
		title_col = P8.YELLOW if medal_rank == 1 else P8.WHITE
	draw_string(SILKSCREEN, Vector2(2, 50), title_text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 8, title_col)

	# Crisp 8px Silkscreen state + inline medal circle
	var badge := "SOON"
	if playable:
		match medal_rank:
			1: badge = "GOLD #1"
			2: badge = "SILV #2"
			3: badge = "BRNZ #3"
			_: badge = "PLAYED" if has_played else "NEW"
	var badge_col: Color = frame_col if playable else P8.DARK_GRAY

	if playable and medal_rank >= 1 and medal_rank <= 3:
		var text_w := SILKSCREEN.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var start_x := floorf((size.x - (8.0 + text_w)) * 0.5)
		# Crisp 5x5 rounded pixel medal (y=56..60, matching Silkscreen 8px cap-height & baseline!)
		draw_rect(Rect2(start_x + 1, 56, 3, 5), frame_col, true)
		draw_rect(Rect2(start_x, 57, 5, 3), frame_col, true)
		draw_rect(Rect2(start_x + 1, 57, 1, 1), P8.WHITE, true)
		draw_string(SILKSCREEN, Vector2(start_x + 8, 61), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, badge_col)
	else:
		draw_string(SILKSCREEN, Vector2(2, 61), badge, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 8, badge_col)


func _draw_icon(center: Vector2, col: Color) -> void:
	match icon_type:
		"ping":
			draw_rect(Rect2(center.x - 22, center.y - 10, 3, 14), P8.BLUE, true)
			draw_rect(Rect2(center.x + 19, center.y - 4, 3, 14), P8.BLUE, true)
			for i in 4:
				draw_rect(Rect2(center.x - 1, center.y - 11 + i * 6, 1, 3), P8.INDIGO, true)
			draw_rect(Rect2(center.x - 6, center.y - 4, 3, 3), P8.WHITE, true)

		"spacerocks":
			var ship := PackedVector2Array([
				center + Vector2(-6, -2),
				center + Vector2(-16, -7),
				center + Vector2(-13, -2),
				center + Vector2(-16, 3),
				center + Vector2(-6, -2),
			])
			draw_polyline(ship, P8.BLUE, 1.0, false)
			draw_line(center + Vector2(-4, -2), center + Vector2(5, -2), P8.PINK, 1.0, false)
			var rock := PackedVector2Array([
				center + Vector2(10, -9),
				center + Vector2(18, -6),
				center + Vector2(19, 2),
				center + Vector2(13, 8),
				center + Vector2(6, 5),
				center + Vector2(6, -4),
				center + Vector2(10, -9),
			])
			draw_polyline(rock, P8.YELLOW, 1.0, false)

		"brickout":
			var rcols := [P8.RED, P8.YELLOW, P8.GREEN]
			for r in 3:
				for b in 4:
					if r == 2 and b == 2:
						continue
					draw_rect(Rect2(center.x - 19 + b * 10, center.y - 11 + r * 5, 8, 3), rcols[r], true)
			draw_rect(Rect2(center.x + 3, center.y + 4, 3, 3), P8.WHITE, true)
			draw_rect(Rect2(center.x - 10, center.y + 10, 20, 3), P8.BLUE, true)

		"slither":
			var segs := [
				Vector2(-15, 6), Vector2(-10, 6), Vector2(-5, 6),
				Vector2(-5, 1), Vector2(-5, -4), Vector2(0, -4), Vector2(5, -4)
			]
			for i in segs.size():
				var sc: Color = P8.GREEN if i % 2 == 0 else P8.DARK_GREEN
				draw_rect(Rect2(center + segs[i] - Vector2(2, 2), Vector2(4, 4)), sc, true)
			draw_rect(Rect2(center + Vector2(13, -6), Vector2(4, 4)), P8.RED, true)

		"astrointruders":
			# Original Pico Arcade Swept-Wing Plasma Mantis + laser bolt
			var mantis := [
				"#.........#",
				"##..###..##",
				"###########",
				".##.###.##.",
				"..#######..",
				"...#####...",
				"..#..#..#..",
				".#.......#.",
			]
			for y in mantis.size():
				var line: String = mantis[y]
				for x in line.length():
					if line[x] == "#":
						draw_rect(Rect2(center.x - 11 + x * 2, center.y - 10 + y * 2, 2, 2), P8.PINK, true)
			draw_rect(Rect2(center.x - 1, center.y + 8, 2, 5), P8.YELLOW, true)

		"pakku":
			# Crisp Green Apple Hero vs Cheeseburger Chaser!
			var ax := center.x - 13
			var ay := center.y
			draw_rect(Rect2(ax - 1, ay - 9, 2, 3), P8.BROWN, true)
			draw_rect(Rect2(ax + 1, ay - 9, 3, 2), P8.DARK_GREEN, true)
			draw_rect(Rect2(ax - 5, ay - 6, 10, 10), P8.GREEN, true)
			draw_rect(Rect2(ax - 6, ay - 4, 12, 6), P8.GREEN, true)
			draw_rect(Rect2(ax - 4, ay - 4, 2, 3), P8.WHITE, true)
			draw_rect(Rect2(ax, ay - 2, 2, 2), P8.BLACK, true)
			draw_rect(Rect2(ax + 3, ay - 2, 2, 2), P8.BLACK, true)
			# Two peach pellets
			draw_rect(Rect2(center.x - 1, center.y - 1, 2, 2), P8.PEACH, true)
			draw_rect(Rect2(center.x + 5, center.y - 1, 2, 2), P8.PEACH, true)
			# Mini Cheeseburger Chaser
			var gx := center.x + 15
			var gy := center.y
			draw_rect(Rect2(gx - 4, gy - 6, 8, 3), P8.ORANGE, true)
			draw_rect(Rect2(gx - 5, gy - 3, 10, 2), P8.RED, true)
			draw_rect(Rect2(gx - 5, gy - 1, 10, 2), P8.YELLOW, true)
			draw_rect(Rect2(gx - 4, gy + 1, 8, 3), P8.ORANGE, true)
			draw_rect(Rect2(gx - 3, gy - 4, 2, 2), P8.WHITE, true)
			draw_rect(Rect2(gx + 1, gy - 4, 2, 2), P8.WHITE, true)
			draw_rect(Rect2(gx - 3, gy - 3, 1, 1), P8.BLACK, true)
			draw_rect(Rect2(gx + 1, gy - 3, 1, 1), P8.BLACK, true)

		"crawler":
			# In-game crawler: green segments, red head, yellow legs, chipped mushrooms
			var segs := [Vector2(-16, -6), Vector2(-10, -6), Vector2(-4, -6), Vector2(2, -6), Vector2(8, -2), Vector2(14, -2)]
			for i in segs.size():
				var sc: Color = P8.RED if i == segs.size() - 1 else P8.GREEN
				var p: Vector2 = center + segs[i]
				draw_rect(Rect2(p.x - 3, p.y - 2, 6, 5), sc, true)
				draw_rect(Rect2(p.x - 2, p.y - 3, 4, 1), sc, true)
				draw_rect(Rect2(p.x - 3, p.y + 3, 2, 1), P8.YELLOW, true)
				draw_rect(Rect2(p.x + 1, p.y + 3, 2, 1), P8.YELLOW, true)
				if i == segs.size() - 1:
					draw_rect(Rect2(p.x + 1, p.y - 1, 2, 2), P8.WHITE, true)
			for mushroom_x in [-14, 1]:
				draw_rect(Rect2(center.x + mushroom_x - 3, center.y + 4, 6, 2), P8.ORANGE, true)
				draw_rect(Rect2(center.x + mushroom_x - 2, center.y + 3, 4, 1), P8.ORANGE, true)
				draw_rect(Rect2(center.x + mushroom_x - 1, center.y + 6, 2, 2), P8.PEACH, true)
			# Player bug-blaster turret and white/yellow shot
			draw_rect(Rect2(center.x + 10, center.y + 7, 8, 3), P8.WHITE, true)
			draw_rect(Rect2(center.x + 13, center.y + 3, 2, 5), P8.BLUE, true)
			draw_rect(Rect2(center.x + 14, center.y - 1, 1, 5), P8.YELLOW, true)

		"toady":
			# River logs, diving turtle, frog, and highway traffic
			draw_rect(Rect2(center.x - 20, center.y - 11, 40, 8), P8.DARK_BLUE, true)
			draw_rect(Rect2(center.x - 17, center.y - 9, 18, 4), P8.BROWN, true)
			draw_rect(Rect2(center.x - 15, center.y - 8, 14, 1), P8.ORANGE, true)
			draw_rect(Rect2(center.x + 8, center.y - 8, 9, 3), P8.DARK_GREEN, true)
			draw_rect(Rect2(center.x + 10, center.y - 9, 5, 1), P8.GREEN, true)
			# Frog hopping between river and road
			draw_rect(Rect2(center.x - 4, center.y - 1, 8, 7), P8.GREEN, true)
			draw_rect(Rect2(center.x - 7, center.y, 3, 2), P8.GREEN, true)
			draw_rect(Rect2(center.x + 4, center.y, 3, 2), P8.GREEN, true)
			draw_rect(Rect2(center.x - 7, center.y + 6, 3, 2), P8.GREEN, true)
			draw_rect(Rect2(center.x + 4, center.y + 6, 3, 2), P8.GREEN, true)
			draw_rect(Rect2(center.x - 3, center.y, 2, 2), P8.YELLOW, true)
			draw_rect(Rect2(center.x + 1, center.y, 2, 2), P8.YELLOW, true)
			draw_rect(Rect2(center.x - 19, center.y + 10, 38, 2), P8.DARK_GRAY, true)
			draw_rect(Rect2(center.x - 15, center.y + 8, 6, 3), P8.RED, true)
			draw_rect(Rect2(center.x + 8, center.y + 8, 7, 3), P8.YELLOW, true)

		"skyshield":
			# Incoming red trails + glowing blast dome + skyline below
			draw_line(center + Vector2(-16, -12), center + Vector2(-4, -2), P8.RED, 1.0, false)
			draw_line(center + Vector2(14, -12), center + Vector2(4, -3), P8.RED, 1.0, false)
			draw_circle(center + Vector2(3, -3), 5.0, P8.ORANGE)
			draw_circle(center + Vector2(3, -3), 2.5, P8.YELLOW)
			# Mini city skyline + ground
			draw_rect(Rect2(center.x - 18, center.y + 8, 36, 3), P8.BROWN, true)
			draw_rect(Rect2(center.x - 12, center.y + 3, 5, 5), P8.BLUE, true)
			draw_rect(Rect2(center.x - 3, center.y + 1, 6, 7), P8.BLUE, true)
			draw_rect(Rect2(center.x + 7, center.y + 4, 5, 4), P8.BLUE, true)

		"zalaxa":
			# Gameplay-matched white fighter beside the green Commander alien
			draw_rect(Rect2(center.x + 8, center.y - 11, 8, 2), P8.YELLOW, true)
			draw_rect(Rect2(center.x + 6, center.y - 9, 12, 5), P8.GREEN, true)
			draw_rect(Rect2(center.x + 4, center.y - 7, 3, 4), P8.GREEN, true)
			draw_rect(Rect2(center.x + 17, center.y - 7, 3, 4), P8.GREEN, true)
			draw_rect(Rect2(center.x + 7, center.y - 7, 2, 2), P8.RED, true)
			draw_rect(Rect2(center.x + 13, center.y - 7, 2, 2), P8.RED, true)
			# Enlarged _draw_fighter() silhouette: white fuselage, swept blue wingtips, red cockpit
			draw_rect(Rect2(center.x - 9, center.y - 11, 3, 12), P8.WHITE, true)
			draw_rect(Rect2(center.x - 12, center.y - 7, 9, 7), P8.WHITE, true)
			draw_rect(Rect2(center.x - 15, center.y - 4, 3, 5), P8.BLUE, true)
			draw_rect(Rect2(center.x - 3, center.y - 4, 3, 5), P8.BLUE, true)
			draw_rect(Rect2(center.x - 9, center.y - 8, 3, 2), P8.RED, true)
			draw_rect(Rect2(center.x - 9, center.y + 1, 3, 3), P8.ORANGE, true)

		"moondrop":
			# Mini Apollo lander with thruster plume above jagged lunar ridge & green pad
			draw_line(center + Vector2(-18, 9), center + Vector2(-10, 4), P8.LIGHT_GRAY, 1.0, false)
			draw_line(center + Vector2(-10, 4), center + Vector2(-6, 9), P8.LIGHT_GRAY, 1.0, false)
			draw_line(center + Vector2(-6, 9), center + Vector2(6, 9), P8.GREEN, 2.0, false)
			draw_line(center + Vector2(6, 9), center + Vector2(11, 3), P8.LIGHT_GRAY, 1.0, false)
			draw_line(center + Vector2(11, 3), center + Vector2(18, 9), P8.LIGHT_GRAY, 1.0, false)
			# Lander cabin + gold descent stage + struts + flame
			draw_rect(Rect2(center.x - 3, center.y - 10, 6, 4), P8.WHITE, true)
			draw_rect(Rect2(center.x - 1, center.y - 9, 2, 2), P8.BLUE, true)
			draw_rect(Rect2(center.x - 4, center.y - 6, 8, 3), P8.YELLOW, true)
			draw_line(center + Vector2(-3, -4), center + Vector2(-5, 0), P8.LIGHT_GRAY, 1.0, false)
			draw_line(center + Vector2(3, -4), center + Vector2(5, 0), P8.LIGHT_GRAY, 1.0, false)
			draw_rect(Rect2(center.x - 1, center.y - 3, 2, 4), P8.ORANGE, true)
			draw_rect(Rect2(center.x - 1, center.y - 3, 2, 2), P8.YELLOW, true)

		"vortex":
			# 3D neon perspective octagon tube + yellow Blaster Claw at bottom rim
			for i in 8:
				var a0 := float(i) * TAU / 8.0
				var a1 := float((i + 1) % 8) * TAU / 8.0
				var o0 := center + Vector2(cos(a0) * 14.0, sin(a0) * 11.0)
				var o1 := center + Vector2(cos(a1) * 14.0, sin(a1) * 11.0)
				var n0 := center + Vector2(cos(a0) * 4.5, sin(a0) * 3.5)
				var n1 := center + Vector2(cos(a1) * 4.5, sin(a1) * 3.5)
				draw_line(n0, o0, P8.BLUE, 1.0, false)
				draw_line(o0, o1, P8.PINK, 1.0, false)
				draw_line(n0, n1, P8.DARK_BLUE, 1.0, false)
			# Mini yellow blaster claw on bottom rim
			draw_line(center + Vector2(-4, 11), center + Vector2(0, 6), P8.YELLOW, 1.0, false)
			draw_line(center + Vector2(4, 11), center + Vector2(0, 6), P8.YELLOW, 1.0, false)
			draw_rect(Rect2(center.x - 1, center.y + 6, 2, 2), P8.WHITE, true)

		"starguard":
			# Gameplay-matched Defender ship, laser, planet ridge, and green Lander
			draw_line(center + Vector2(-20, 10), center + Vector2(-12, 5), P8.ORANGE, 1.0, false)
			draw_line(center + Vector2(-12, 5), center + Vector2(-4, 10), P8.ORANGE, 1.0, false)
			draw_line(center + Vector2(-4, 10), center + Vector2(5, 4), P8.ORANGE, 1.0, false)
			draw_line(center + Vector2(5, 4), center + Vector2(19, 10), P8.ORANGE, 1.0, false)
			# _draw_ship() silhouette: white hull, blue rear, red fin, blue cockpit
			draw_rect(Rect2(center.x - 15, center.y - 3, 10, 4), P8.WHITE, true)
			draw_rect(Rect2(center.x + 1, center.y - 2, 4, 2), P8.BLUE, true)
			draw_rect(Rect2(center.x - 16, center.y - 5, 3, 2), P8.RED, true)
			draw_rect(Rect2(center.x - 11, center.y - 2, 3, 2), P8.BLUE, true)
			draw_rect(Rect2(center.x - 3, center.y - 2, 8, 1), P8.YELLOW, true)
			# Green lander with yellow core
			draw_rect(Rect2(center.x + 10, center.y - 6, 7, 4), P8.GREEN, true)
			draw_rect(Rect2(center.x + 12, center.y - 5, 2, 2), P8.YELLOW, true)
			draw_rect(Rect2(center.x + 9, center.y - 2, 2, 2), P8.GREEN, true)
			draw_rect(Rect2(center.x + 16, center.y - 2, 2, 2), P8.GREEN, true)

		"tetromino":
			# Interlocking falling T-piece (pink) above stacked L/I/O blocks
			var s := 6.0
			# Falling pink T-piece
			for p in [Vector2(-1, -2), Vector2(0, -2), Vector2(1, -2), Vector2(0, -1)]:
				draw_rect(Rect2(center.x + p.x * s - 3, center.y + p.y * s + 1, s - 1, s - 1), P8.PINK, true)
				draw_rect(Rect2(center.x + p.x * s - 3, center.y + p.y * s + 1, s - 1, 1), P8.WHITE, true)
			# Stacked bottom blocks (blue I, yellow O, orange L)
			for p in [Vector2(-2, 1), Vector2(-1, 1), Vector2(0, 1)]:
				draw_rect(Rect2(center.x + p.x * s - 3, center.y + p.y * s + 1, s - 1, s - 1), P8.BLUE, true)
			for p in [Vector2(1, 0), Vector2(2, 0), Vector2(1, 1), Vector2(2, 1)]:
				draw_rect(Rect2(center.x + p.x * s - 3, center.y + p.y * s + 1, s - 1, s - 1), P8.YELLOW, true)
			draw_rect(Rect2(center.x - 2 * s - 3, center.y + 1, s - 1, s - 1), P8.ORANGE, true)

		"tankduel":
			# Left Blue Tank (with black treads, turret & barrel) facing Right Red Tank + shells in flight!
			var bx := center.x - 14.0
			var by := center.y + 3.0
			draw_rect(Rect2(bx - 6, by - 5, 12, 2), P8.BLACK, true)
			draw_rect(Rect2(bx - 6, by + 3, 12, 2), P8.BLACK, true)
			draw_rect(Rect2(bx - 5, by - 3, 10, 6), P8.BLUE, true)
			draw_rect(Rect2(bx - 2, by - 2, 4, 4), P8.WHITE, true)
			draw_rect(Rect2(bx - 1, by - 1, 2, 2), P8.BLUE, true)
			draw_rect(Rect2(bx + 4, by - 1, 6, 2), P8.BLUE, true)
			draw_rect(Rect2(bx + 9, by - 1, 1, 2), P8.WHITE, true)
			# Right Red Tank (with black treads, turret & barrel)
			var rx := center.x + 14.0
			var ry := center.y - 4.0
			draw_rect(Rect2(rx - 6, ry - 5, 12, 2), P8.BLACK, true)
			draw_rect(Rect2(rx - 6, ry + 3, 12, 2), P8.BLACK, true)
			draw_rect(Rect2(rx - 5, ry - 3, 10, 6), P8.RED, true)
			draw_rect(Rect2(rx - 2, ry - 2, 4, 4), P8.WHITE, true)
			draw_rect(Rect2(rx - 1, ry - 1, 2, 2), P8.RED, true)
			draw_rect(Rect2(rx - 10, ry - 1, 6, 2), P8.RED, true)
			draw_rect(Rect2(rx - 10, ry - 1, 1, 2), P8.WHITE, true)
			# Blue & Red shells crossing in mid-air
			draw_rect(Rect2(center.x + 1, by - 1, 3, 3), P8.BLUE, true)
			draw_rect(Rect2(center.x + 2, by, 1, 1), P8.WHITE, true)
			draw_rect(Rect2(center.x - 4, ry - 1, 3, 3), P8.RED, true)
			draw_rect(Rect2(center.x - 3, ry, 1, 1), P8.WHITE, true)

		"fusefall":
			# Gameplay sprites: player drone, plasma bomb, and Stage 1 drifter
			# Player drone: dark body, amber rails, cyan directional sensor
			draw_rect(Rect2(center.x - 19, center.y - 4, 10, 7), P8.DARK_GRAY, true)
			draw_rect(Rect2(center.x - 17, center.y - 6, 6, 2), P8.ORANGE, true)
			draw_rect(Rect2(center.x - 17, center.y + 3, 6, 2), P8.ORANGE, true)
			draw_rect(Rect2(center.x - 15, center.y - 3, 4, 2), P8.BLUE, true)
			draw_rect(Rect2(center.x - 14, center.y - 3, 2, 1), P8.WHITE, true)
			draw_rect(Rect2(center.x - 20, center.y - 2, 1, 2), P8.YELLOW, true)
			draw_rect(Rect2(center.x - 9, center.y - 2, 1, 2), P8.YELLOW, true)
			# Plasma bomb: compact square containment ring, blue body, and white core
			draw_rect(Rect2(center.x - 5, center.y - 3, 2, 6), P8.DARK_GRAY, true)
			draw_rect(Rect2(center.x + 3, center.y - 3, 2, 6), P8.DARK_GRAY, true)
			draw_rect(Rect2(center.x - 3, center.y - 5, 6, 2), P8.DARK_GRAY, true)
			draw_rect(Rect2(center.x - 3, center.y + 3, 6, 2), P8.DARK_GRAY, true)
			draw_rect(Rect2(center.x - 4, center.y - 4, 8, 8), P8.BLUE, true)
			draw_rect(Rect2(center.x - 1, center.y - 1, 2, 2), P8.WHITE, true)
			draw_rect(Rect2(center.x - 6, center.y - 1, 1, 2), P8.YELLOW, true)
			draw_rect(Rect2(center.x + 5, center.y - 1, 1, 2), P8.PINK, true)
			# In-game yellow drifter: compact square body, cap, skirt, left-facing eyes
			draw_rect(Rect2(center.x + 10, center.y - 4, 10, 9), P8.ORANGE, true)
			draw_rect(Rect2(center.x + 12, center.y - 5, 6, 2), P8.ORANGE, true)
			draw_rect(Rect2(center.x + 13, center.y - 2, 2, 3), P8.WHITE, true)
			draw_rect(Rect2(center.x + 17, center.y - 2, 2, 3), P8.WHITE, true)
			# Pupils sit on the left edges so the enemy faces the player drone
			draw_rect(Rect2(center.x + 13, center.y - 1, 1, 2), P8.BLACK, true)
			draw_rect(Rect2(center.x + 17, center.y - 1, 1, 2), P8.BLACK, true)

		"roborampage":
			# Sloped red girder + blue ladder + rolling brown barrel + mini jumper
			draw_rect(Rect2(center.x - 18, center.y + 5, 36, 4), P8.RED, true)
			draw_rect(Rect2(center.x - 18, center.y + 5, 36, 1), P8.PINK, true)
			draw_rect(Rect2(center.x + 8, center.y - 10, 1, 15), P8.BLUE, true)
			draw_rect(Rect2(center.x + 14, center.y - 10, 1, 15), P8.BLUE, true)
			for ry in [-7, -3, 1]:
				draw_rect(Rect2(center.x + 9, center.y + ry, 5, 1), P8.BLUE, true)
			# Rolling gear center-left
			draw_rect(Rect2(center.x - 12, center.y - 5, 2, 10), P8.LIGHT_GRAY, true)
			draw_rect(Rect2(center.x - 16, center.y - 1, 10, 2), P8.LIGHT_GRAY, true)
			draw_rect(Rect2(center.x - 14, center.y - 3, 6, 6), P8.ORANGE, true)
			draw_rect(Rect2(center.x - 12, center.y - 1, 2, 2), P8.BLACK, true)
			# In-game hardhat engineer player leaping over the barrel
			var player_x := center.x + 1
			var player_y := center.y + 4
			# Yellow safety hardhat + white headlamp
			draw_rect(Rect2(player_x - 3, player_y - 14, 6, 2), P8.YELLOW, true)
			draw_rect(Rect2(player_x - 4, player_y - 13, 8, 1), P8.YELLOW, true)
			draw_rect(Rect2(player_x + 2, player_y - 14, 2, 1), P8.WHITE, true)
			# Peach face and eye
			draw_rect(Rect2(player_x - 3, player_y - 12, 6, 4), P8.PEACH, true)
			draw_rect(Rect2(player_x + 1, player_y - 11, 1, 2), P8.BLACK, true)
			# Green jumpsuit, belt, arms, and white gloves
			draw_rect(Rect2(player_x - 3, player_y - 8, 6, 5), P8.GREEN, true)
			draw_rect(Rect2(player_x - 3, player_y - 5, 6, 1), P8.DARK_GREEN, true)
			draw_rect(Rect2(player_x - 1, player_y - 5, 2, 1), P8.YELLOW, true)
			draw_rect(Rect2(player_x - 5, player_y - 10, 2, 3), P8.DARK_GREEN, true)
			draw_rect(Rect2(player_x + 3, player_y - 9, 2, 3), P8.DARK_GREEN, true)
			draw_rect(Rect2(player_x - 5, player_y - 7, 2, 2), P8.WHITE, true)
			draw_rect(Rect2(player_x + 3, player_y - 6, 2, 2), P8.WHITE, true)
			# Dark boots
			draw_rect(Rect2(player_x - 4, player_y - 3, 3, 3), P8.DARK_GRAY, true)
			draw_rect(Rect2(player_x + 1, player_y - 3, 3, 3), P8.DARK_GRAY, true)

		"linecut":
			# Territory frame + claimed blue/red blocks + neon Qix lines + pink laser cut
			draw_rect(Rect2(center.x - 16, center.y - 10, 32, 20), P8.WHITE, false, 1.0)
			draw_rect(Rect2(center.x - 15, center.y - 9, 12, 18), P8.DARK_BLUE, true)
			draw_rect(Rect2(center.x - 3, center.y + 1, 18, 8), P8.RED, true)
			draw_line(center + Vector2(2, -7), center + Vector2(12, -2), P8.PINK, 1.0, false)
			draw_line(center + Vector2(4, -3), center + Vector2(13, -7), P8.YELLOW, 1.0, false)
			draw_line(center + Vector2(1, -5), center + Vector2(10, -1), P8.BLUE, 1.0, false)
			# Active player marker on border
			draw_rect(Rect2(center.x - 5, center.y - 12, 4, 4), P8.PINK, true)
			draw_rect(Rect2(center.x - 4, center.y - 11, 2, 2), P8.YELLOW, true)

		_:
			# Minimalist PICO-8 cartridge icon
			draw_rect(Rect2(center.x - 10, center.y - 10, 20, 20), col, false, 1.0)
			draw_rect(Rect2(center.x - 7, center.y - 7, 14, 8), col, false, 1.0)
			for i in 4:
				draw_rect(Rect2(center.x - 6 + i * 4, center.y + 5, 1, 4), col, true)
