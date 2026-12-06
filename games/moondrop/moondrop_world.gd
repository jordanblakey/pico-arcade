extends ArcadeWorld
## 320x240 PICO-8 Moon Drop (1979 Lunar Lander tribute in D Dorian).
## Stage 1: Pure classic Lunar Lander parity (gravity, inertia, 2X/3X/5X pads, fuel-as-life).
## Stage 2+: Solar wind gusts + floating Orbital Fuel Canisters.
## Stage 3+: Diagonal Micrometeorites + stronger planetary gravity.

const GAME_ID := "moondrop"

const MAX_FUEL := 1000.0
const THRUST_ACCEL := 48.0
const ROT_SPEED := 2.45
const MAX_TILT := 1.48          # ~85 deg max tilt (classic 1979 clamp)
const FUEL_BURN_RATE := 36.0    # units/sec at full thrust
const ABORT_DURATION := 0.65    # 1979 Lunar Lander emergency bailout duration
const ABORT_THRUST_MULT := 1.90
const ABORT_FUEL_MULT := 2.40

# Safe touchdown envelope
const SAFE_VX := 20.0
const SAFE_VY := 28.0
const SAFE_ANGLE := 0.26        # ~15 deg
const PERFECT_VX := 9.0
const PERFECT_VY := 14.0
const PERFECT_ANGLE := 0.11     # ~6 deg

const SECTOR_NAMES := [
	"TRANQUILITY",
	"TYCHO RIM",
	"MARE CRISIUM",
	"COPERNICUS",
	"EUROPA RIDGE",
	"TITAN CANYON",
]

const QUIPS_PERFECT := [
	"THE EAGLE HAS LANDED!",
	"THAT WAS A GREAT LANDING!",
	"TEXTBOOK TOUCHDOWN, PILOT!",
	"SMOOTH AS SILK, COMMANDER!",
	"NOT EVEN A SCRATCH ON THE FOIL!",
	"MISSION CONTROL APPLAUDS!",
	"BUTTER-SOFT TOUCHDOWN!",
	"ONE SMALL STEP FOR PICO-KIND!",
]

const QUIPS_HARD := [
	"ROUGH BUMP - STILL IN ONE PIECE!",
	"ANY LANDING YOU WALK AWAY FROM!",
	"HARD TOUCHDOWN, STRUTS HELD!",
	"A LITTLE HOT - GOOD RECOVERY!",
	"COFFEE SPILLED IN THE CABIN!",
	"DENTED THE LEGS, SAVED THE SHIP!",
	"SHAKY, BUT WE'LL TAKE IT!",
]

const QUIPS_TERRAIN := [
	"YOU CREATED A NEW CRATER!",
	"THE FLAT PART WAS OVER THERE!",
	"ROCKS: 1,  LANDING GEAR: 0!",
	"THAT RIDGE CAME OUT OF NOWHERE!",
	"NOT QUITE A LANDING PAD!",
	"UNSCHEDULED GEOLOGY SURVEY!",
	"HOUSTON, WE FOUND A BOULDER!",
]

const QUIPS_FAST := [
	"A BIT TOO HOT ON APPROACH!",
	"BRAKES! USE THE THRUSTER!",
	"GRAVITY: 1,  PILOT: 0!",
	"THAT ONE LEFT A DEEP CRATER!",
	"EASY ON THE DESCENT, ACE!",
	"LITHOBRAKING IS NOT ADVISED!",
	"STRUTS COULDN'T TAKE THAT HIT!",
]

const QUIPS_TILT := [
	"KEEP THE POINTY END UP!",
	"TIPPED RIGHT OVER ON THE PAD!",
	"TOO MUCH ROLL AT TOUCHDOWN!",
	"HIT X/B TO ABORT A BAD APPROACH!",
	"LANDED SIDEWAYS - BOLD CHOICE!",
	"LEVEL OUT BEFORE TOUCHDOWN!",
]

const QUIPS_METEOR := [
	"SPACE ROCKS HAD RIGHT OF WAY!",
	"DIRECT HIT FROM DEEP SPACE!",
	"DIDN'T SEE THAT METEOR COMING!",
	"WRONG PLACE, WRONG ORBIT!",
	"COSMIC DEBRIS CLAIMS ANOTHER!",
	"SHIELDS? WHAT SHIELDS?!",
	"HOUSTON, WE GOT METEOR'D!",
]

# Terrain & Pads
var _terrain: PackedVector2Array = PackedVector2Array()
var _pads: Array[Dictionary] = []   # {x1, x2, y, mult, col}
var _stars: Array[Dictionary] = []  # {x, y, col, phase}

# Lander state
var _pos := Vector2(54.0, 42.0)
var _vel := Vector2(22.0, 0.0)
var _angle := 0.0                   # 0 = upright, - = tilted left, + = tilted right
var _fuel := MAX_FUEL
var _thrusting := false
var _abort_timer := 0.0
var _alive := true
var _landed := false
var _phase_timer := 0.0
var _thrust_sfx_cd := 0.0
var _low_fuel_cd := 0.0

# Stage 2+ / 3+ Pico Evolution
var _gravity := 18.0
var _wind := 0.0
var _fuel_pod: Dictionary = {}      # {pos, active, bob}
var _meteors: Array[Dictionary] = []
var _meteor_timer := 4.0

# FX & Popups
var _sparks: Array[Dictionary] = []
var _debris: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _result_title := ""
var _result_quip := ""
var _result_sub := ""
var _result_col: Color = P8.GREEN


func _ready() -> void:
	_init_stars()


func start_new_game() -> void:
	begin_session(GAME_ID, 1)
	_init_sfx()
	_fuel = MAX_FUEL
	_start_sector(1, true)


func debug_jump_stage(delta: int = 1) -> void:
	var target := maxi(1, _stage + delta)
	_fuel = maxf(_fuel, 600.0)
	_start_sector(target, false)


func _init_sfx() -> void:
	if sfx == null:
		return
	# D Dorian (D4 = 293.66 Hz: D, E, F, G, A, B, C, D)
	var d4 := 293.66
	var sc := RetroSFX.build_scale(d4, RetroSFX.SCALE_DORIAN)
	var d3 := d4 * 0.5
	var a3 := RetroSFX.note_hz(d3, 7)
	var f4 := sc[2]
	var g4 := sc[3]
	var a4 := sc[4]
	var b4 := sc[5]
	var c5 := sc[6]
	var d5 := sc[7]
	var f5 := f4 * 2.0
	var a5 := a4 * 2.0
	var T := -1.0

	sfx.add_noise("md_thrust", 0.11, 950.0, 220.0, 74.0, 0.24)
	sfx.add_arpeggio("md_abort", [a5, f5, a5, d5 * 2.0], 0.042, 0.28, "pulse25")
	sfx.add_arpeggio("md_lowfuel", [a5, d5], 0.055, 0.22, "pulse25")
	sfx.add_arpeggio("md_pickup", [d5, f5, a5, d5 * 2.0], 0.048, 0.26, "pulse25")
	sfx.add_jingle(
		"md_intro",
		[d4, f4, a4, b4, a4, T, d5, T],
		[d3, 0.0, a3, 0.0, d3, T, d3, T],
		0.075, 0.24
	)
	sfx.add_jingle(
		"md_land_good",
		[d5, f5, a5, d5 * 2.0, T, b4 * 2.0, d5 * 2.0, T, T],
		[d4, 0.0, a4, d4, T, g4, d4, T, T],
		0.068, 0.28,
		[a4, c5, f5, a5, T, g4 * 2.0, a5, T, T]
	)
	sfx.add_jingle(
		"md_land_hard",
		[a4, g4, f4, d4, T, a4, T],
		[d3, 0.0, d3, d3, T, d3, T],
		0.072, 0.25
	)
	sfx.add_noise("md_crash", 0.65, 1600.0, 110.0, 58.0, 0.50)


func _init_stars() -> void:
	_stars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 19790720
	for i in 48:
		var c: Color = P8.WHITE if i % 9 == 0 else (P8.LIGHT_GRAY if i % 3 == 0 else P8.DARK_GRAY)
		_stars.append({
			"x": float(rng.randi_range(4, 315)),
			"y": float(rng.randi_range(24, 155)),
			"col": c,
			"phase": rng.randf_range(0.0, TAU),
		})


func _start_sector(stage_num: int, play_intro: bool) -> void:
	_stage = stage_num
	_gravity = 18.0 + minf(float(stage_num - 1) * 2.5, 12.0)
	_wind = 0.0
	if stage_num >= 2:
		var wind_dir := 1.0 if stage_num % 2 == 0 else -1.0
		_wind = wind_dir * minf(3.8 + float(stage_num - 2) * 1.4, 9.5)

	_generate_terrain(stage_num)
	_spawn_lander()
	_meteors.clear()
	_meteor_timer = 3.2
	_sparks.clear()
	_debris.clear()
	_popups.clear()
	_result_title = ""
	_result_quip = ""
	_result_sub = ""

	# Stage 2+: Orbital Fuel Canister hovering near mid-altitude
	if stage_num >= 2:
		var pod_x := 110.0 if _pos.x < 160.0 else 210.0
		var ground_y := _terrain_y_at(pod_x)
		_fuel_pod = {
			"pos": Vector2(pod_x, minf(ground_y - 46.0, 118.0)),
			"active": true,
		}
	else:
		_fuel_pod = {"active": false}

	var sec_name: String = SECTOR_NAMES[(stage_num - 1) % SECTOR_NAMES.size()]
	show_banner("SECTOR %d: %s" % [stage_num, sec_name], 1.8)
	if play_intro and sfx:
		sfx.play("md_intro", 0.0, -4.0)
	queue_redraw()


func _spawn_lander() -> void:
	var from_left := (_stage % 2 == 1)
	_pos = Vector2(46.0 if from_left else 274.0, 42.0)
	_vel = Vector2(20.0 if from_left else -20.0, 2.0)
	_angle = 0.0
	_thrusting = false
	_abort_timer = 0.0
	_alive = true
	_landed = false
	_phase_timer = 0.0
	_result_title = ""
	_result_quip = ""
	_result_sub = ""


func _generate_terrain(stage_num: int) -> void:
	_terrain.clear()
	_pads.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = 7900 + stage_num * 137

	# Build 41 horizontal samples across x = 0..320 (step = 8px)
	var steps := 40
	var ys: Array[float] = []
	ys.resize(steps + 1)

	# Place 3 landing pads: 2X (wide), 3X (medium), 5X (narrow high-value)
	# Pick non-overlapping column ranges in left, middle, right thirds
	var pad_specs := [
		{"mult": 2, "cols": 4, "col": P8.GREEN},   # 32px wide
		{"mult": 3, "cols": 3, "col": P8.YELLOW},  # 24px wide
		{"mult": 5, "cols": 2, "col": P8.PINK},    # 16px wide (narrow expert!)
	]
	# Rotate which third gets which multiplier each sector
	var order := [
		(stage_num - 1) % 3,
		stage_num % 3,
		(stage_num + 1) % 3,
	]
	var zone_bounds := [
		Vector2i(3, 12),
		Vector2i(15, 24),
		Vector2i(28, 36),
	]

	var pad_ranges: Array[Dictionary] = []
	for z in 3:
		var spec: Dictionary = pad_specs[order[z]]
		var cols: int = int(spec["cols"])
		var b: Vector2i = zone_bounds[z]
		var c1 := rng.randi_range(b.x, maxi(b.x, b.y - cols))
		var c2 := c1 + cols
		var py := float(rng.randi_range(168, 224))
		# Make 5X pads nestle in slightly deeper or trickier elevations
		if int(spec["mult"]) == 5:
			py = float(rng.randi_range(184, 226))
		pad_ranges.append({
			"c1": c1,
			"c2": c2,
			"y": py,
			"mult": int(spec["mult"]),
			"col": spec["col"],
		})

	# Generate rugged mountain profile
	var base_y := 185.0
	for i in range(steps + 1):
		var peak := sin(float(i) * 0.42 + float(stage_num) * 1.7) * 26.0
		var crag := float(rng.randi_range(-16, 16))
		ys[i] = clampf(base_y + peak + crag, 118.0, 228.0)

	# Stamp flat pads + steep flanking walls around 5X canyons
	for pr in pad_ranges:
		var c1: int = int(pr["c1"])
		var c2: int = int(pr["c2"])
		var py: float = float(pr["y"])
		for c in range(c1, c2 + 1):
			ys[c] = py
		if int(pr["mult"]) == 5:
			if c1 - 1 >= 0:
				ys[c1 - 1] = minf(ys[c1 - 1], py - 22.0)
			if c2 + 1 <= steps:
				ys[c2 + 1] = minf(ys[c2 + 1], py - 22.0)
		_pads.append({
			"x1": float(c1 * 8),
			"x2": float(c2 * 8),
			"y": py,
			"mult": int(pr["mult"]),
			"col": pr["col"],
		})

	for i in range(steps + 1):
		_terrain.append(Vector2(float(i * 8), ys[i]))


func _terrain_y_at(x: float) -> float:
	if _terrain.size() < 2:
		return 230.0
	var cx := clampf(x, 0.0, 320.0)
	var idx := clampi(int(cx / 8.0), 0, _terrain.size() - 2)
	var p0 := _terrain[idx]
	var p1 := _terrain[idx + 1]
	var t := clampf((cx - p0.x) / maxf(p1.x - p0.x, 0.001), 0.0, 1.0)
	return lerpf(p0.y, p1.y, t)


func _find_pad_under(x: float) -> Dictionary:
	for pad in _pads:
		# Footpads span ~5px left/right of center; require both feet inside pad
		if x - 4.0 >= float(pad["x1"]) and x + 4.0 <= float(pad["x2"]):
			return pad
	return {}


func _process(delta: float) -> void:
	step_common_timers(delta)
	_step_particles(delta)

	if _game_over:
		queue_redraw()
		return

	if _landed or not _alive:
		_phase_timer -= delta
		if _phase_timer <= 0.0:
			if _fuel <= 0.0:
				trigger_game_over(GAME_ID)
			elif _landed:
				_start_sector(_stage + 1, false)
			else:
				_spawn_lander()
		queue_redraw()
		return

	_step_controls_and_physics(delta)
	_step_fuel_pod(delta)
	_step_meteors(delta)
	_check_terrain_contact()
	queue_redraw()


func _step_controls_and_physics(delta: float) -> void:
	# Authentic 1979 ABORT panic button (X / B): rapidly rights lander + full emergency burn!
	if Input.is_action_just_pressed("arcade_b") and _abort_timer <= 0.0 and _fuel > 5.0:
		mark_acted()
		_abort_timer = ABORT_DURATION
		_shake = maxf(_shake, 0.35)
		_spawn_popup(_pos + Vector2(0, -10), "ABORT!", P8.RED)
		if sfx:
			sfx.play("md_abort", 0.0, -3.0)
		rumble(0.35, 0.45, 0.22)

	var aborting := _abort_timer > 0.0 and _fuel > 0.0
	if aborting:
		_abort_timer = maxf(0.0, _abort_timer - delta)
		# Rapidly right the lander upright
		var right_step := minf(absf(_angle), ROT_SPEED * 3.8 * delta)
		_angle -= signf(_angle) * right_step
	else:
		_abort_timer = 0.0
		# Horizontal rotation: Keyboard/D-Pad + Analog Left Stick
		var rot_in := Input.get_axis("arcade_left", "arcade_right")
		var stick_x := ArcadeManager.get_left_stick().x
		if absf(stick_x) > 0.16:
			rot_in = clampf(rot_in + stick_x, -1.0, 1.0)
		if absf(rot_in) > 0.05:
			mark_acted()
			_angle = clampf(_angle + rot_in * ROT_SPEED * delta, -MAX_TILT, MAX_TILT)

	# Main Thruster: Z / A / UP (or automatic full burn during ABORT)
	var want_thrust := aborting or Input.is_action_pressed("arcade_a") or Input.is_action_pressed("arcade_up")
	_thrusting = want_thrust and _fuel > 0.0
	if _thrusting:
		mark_acted()
		var thrust_dir := Vector2(sin(_angle), -cos(_angle))
		var t_mult := ABORT_THRUST_MULT if aborting else 1.0
		var f_mult := ABORT_FUEL_MULT if aborting else 1.0
		_vel += thrust_dir * THRUST_ACCEL * t_mult * delta
		_fuel = maxf(0.0, _fuel - FUEL_BURN_RATE * f_mult * delta)

		# Exhaust sparks
		if randf() < (1.0 if aborting else 0.85):
			var nozzle := _pos - thrust_dir * 6.0
			var spread := randf_range(-0.36, 0.36)
			var exhaust_v := (-thrust_dir).rotated(spread) * randf_range(40.0, 88.0 if aborting else 72.0) + _vel * 0.25
			var col: Color = (P8.RED if randf() < 0.45 else P8.YELLOW) if aborting else (P8.YELLOW if randf() < 0.5 else P8.ORANGE)
			_sparks.append({"pos": nozzle, "vel": exhaust_v, "col": col, "age": 0.0, "life": randf_range(0.14, 0.30)})

		_thrust_sfx_cd -= delta
		if _thrust_sfx_cd <= 0.0 and sfx:
			sfx.play("md_thrust", 0.0, -3.5 if aborting else -6.0)
			_thrust_sfx_cd = 0.07 if aborting else 0.085
	else:
		_thrust_sfx_cd = maxf(0.0, _thrust_sfx_cd - delta)

	# Low fuel warning beep
	if _fuel > 0.0 and _fuel < 220.0:
		_low_fuel_cd -= delta
		if _low_fuel_cd <= 0.0:
			_low_fuel_cd = 1.15
			if sfx:
				sfx.play("md_lowfuel", 0.0, -9.0)

	# Apply gravity & Stage 2+ solar wind
	_vel.y += _gravity * delta
	_vel.x += _wind * delta
	_vel.x = clampf(_vel.x, -90.0, 90.0)
	_vel.y = clampf(_vel.y, -75.0, 110.0)
	_pos += _vel * delta

	# Horizontal wrap-around (classic Lunar Lander orbital wrap!)
	if _pos.x < 4.0:
		_pos.x = 316.0
	elif _pos.x > 316.0:
		_pos.x = 4.0

	# Soft ceiling clamp (prevents flying off into HUD)
	if _pos.y < 28.0:
		_pos.y = 28.0
		if _vel.y < 0.0:
			_vel.y = 0.0


func _step_fuel_pod(_delta: float) -> void:
	if not bool(_fuel_pod.get("active", false)):
		return
	var ppos: Vector2 = _fuel_pod["pos"]
	if _pos.distance_to(ppos) <= 11.0:
		_fuel_pod["active"] = false
		_fuel = minf(MAX_FUEL, _fuel + 160.0)
		add_score(100)
		_spawn_popup(ppos + Vector2(0, -6), "+160 FUEL", P8.GREEN)
		_spawn_burst(ppos, [P8.WHITE, P8.GREEN, P8.YELLOW], 10, 48.0, 0.35)
		if sfx:
			sfx.play("md_pickup", 0.0, -3.0)
		rumble(0.18, 0.12, 0.08)


func _step_meteors(delta: float) -> void:
	if _stage >= 3:
		_meteor_timer -= delta
		if _meteor_timer <= 0.0:
			_meteor_timer = maxf(2.6, 5.2 - float(_stage - 3) * 0.45)
			var from_left := randf() < 0.5
			var mx := -4.0 if from_left else 324.0
			var my := randf_range(34.0, 110.0)
			var vx := randf_range(36.0, 56.0) * (1.0 if from_left else -1.0)
			var vy := randf_range(12.0, 24.0)
			_meteors.append({"pos": Vector2(mx, my), "vel": Vector2(vx, vy)})

	for i in range(_meteors.size() - 1, -1, -1):
		var m: Dictionary = _meteors[i]
		m["pos"] = Vector2(m["pos"]) + Vector2(m["vel"]) * delta
		var mp: Vector2 = m["pos"]
		if mp.x < -12.0 or mp.x > 332.0 or mp.y >= _terrain_y_at(mp.x):
			if mp.x >= 0.0 and mp.x <= 320.0:
				_spawn_burst(mp, [P8.ORANGE, P8.RED, P8.DARK_GRAY], 5, 34.0, 0.25)
			_meteors.remove_at(i)
			continue
		if _alive and not _landed and mp.distance_to(_pos) <= 8.0:
			_meteors.remove_at(i)
			_crash("METEOR IMPACT!", QUIPS_METEOR)
			return


func _check_terrain_contact() -> void:
	# Check footpad contact against terrain height at left foot, center, right foot
	var foot_y := _pos.y + 6.0
	var gy_c := _terrain_y_at(_pos.x)
	var gy_l := _terrain_y_at(_pos.x - 4.0)
	var gy_r := _terrain_y_at(_pos.x + 4.0)
	var min_gy := minf(gy_c, minf(gy_l, gy_r))

	if foot_y < min_gy:
		return

	var pad := _find_pad_under(_pos.x)
	var speed_ok := absf(_vel.x) <= SAFE_VX and _vel.y <= SAFE_VY
	var angle_ok := absf(_angle) <= SAFE_ANGLE

	if not pad.is_empty() and speed_ok and angle_ok:
		# Grade landing BEFORE zeroing velocity and tilt!
		var is_perfect := absf(_vel.x) <= PERFECT_VX and _vel.y <= PERFECT_VY and absf(_angle) <= PERFECT_ANGLE
		_pos.y = float(pad["y"]) - 6.0
		_vel = Vector2.ZERO
		_angle = 0.0
		_thrusting = false
		_landed = true
		_phase_timer = 2.4

		var mult: int = int(pad["mult"])
		var pts := 50 * mult
		var fuel_gain := 220.0 if is_perfect else 140.0
		if is_perfect:
			pts += 100
			_result_title = "PERFECT LANDING!"
			_result_quip = QUIPS_PERFECT[randi() % QUIPS_PERFECT.size()]
			_result_sub = "+%d PTS  +%d FUEL" % [pts, int(fuel_gain)]
			_result_col = P8.GREEN
			if sfx:
				sfx.play("md_land_good", 0.0, -2.5)
		else:
			_result_title = "HARD LANDING"
			_result_quip = QUIPS_HARD[randi() % QUIPS_HARD.size()]
			_result_sub = "+%d PTS  +%d FUEL" % [pts, int(fuel_gain)]
			_result_col = P8.YELLOW
			if sfx:
				sfx.play("md_land_hard", 0.0, -3.0)

		add_score(pts)
		_fuel = minf(MAX_FUEL, _fuel + fuel_gain)
		_spawn_burst(Vector2(_pos.x, float(pad["y"])), [P8.WHITE, P8.YELLOW, P8.GREEN], 12, 42.0, 0.45)
		rumble(0.15, 0.25, 0.14)
	else:
		if pad.is_empty():
			_crash("TERRAIN CRASH!", QUIPS_TERRAIN)
		elif not angle_ok:
			_crash("BAD TILT!", QUIPS_TILT)
		else:
			_crash("TOO FAST!", QUIPS_FAST)


func _crash(reason: String, quips: Array) -> void:
	_alive = false
	_thrusting = false
	_phase_timer = 2.1
	_shake = 0.95
	_fuel = maxf(0.0, _fuel - 250.0)
	_result_title = reason
	_result_quip = str(quips[randi() % quips.size()])
	_result_sub = "OUT OF FUEL!" if _fuel <= 0.0 else "-250 FUEL PENALTY"
	_result_col = P8.RED

	_spawn_burst(_pos, [P8.WHITE, P8.YELLOW, P8.ORANGE, P8.RED], 24, 72.0, 0.65)
	for i in 5:
		var ang := float(i) * TAU / 5.0 + randf_range(-0.3, 0.3)
		_debris.append({
			"pos": _pos,
			"vel": Vector2(cos(ang), sin(ang)) * randf_range(22.0, 52.0) + Vector2(0, -16.0),
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-6.0, 6.0),
			"col": P8.WHITE if i % 2 == 0 else P8.YELLOW,
			"age": 0.0,
			"life": 1.3,
		})
	if sfx:
		sfx.play("md_crash", 0.0, -2.0)
	rumble(0.60, 0.85, 0.35)


func _spawn_burst(pos: Vector2, cols: Array[Color], count: int, speed: float, life: float) -> void:
	for i in count:
		var a := randf() * TAU
		var s := randf_range(speed * 0.35, speed)
		_sparks.append({
			"pos": pos,
			"vel": Vector2(cos(a), sin(a)) * s,
			"col": cols[i % cols.size()],
			"age": 0.0,
			"life": life * randf_range(0.65, 1.15),
		})


func _spawn_popup(pos: Vector2, text: String, col: Color) -> void:
	_popups.append({"pos": pos, "text": text, "col": col, "age": 0.0, "life": 1.0})


func _step_particles(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) >= float(s["life"]):
			_sparks.remove_at(i)
		else:
			s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta

	for i in range(_debris.size() - 1, -1, -1):
		var d: Dictionary = _debris[i]
		d["age"] = float(d["age"]) + delta
		if float(d["age"]) >= float(d["life"]):
			_debris.remove_at(i)
		else:
			var dv := Vector2(d["vel"]) + Vector2(0.0, _gravity) * delta
			d["vel"] = dv
			d["pos"] = Vector2(d["pos"]) + dv * delta
			d["rot"] = float(d["rot"]) + float(d["vrot"]) * delta

	for i in range(_popups.size() - 1, -1, -1):
		var pop: Dictionary = _popups[i]
		pop["age"] = float(pop["age"]) + delta
		pop["pos"] = Vector2(pop["pos"]) + Vector2(0.0, -14.0 * delta)
		if float(pop["age"]) >= float(pop["life"]):
			_popups.remove_at(i)


# --- Rendering (Strict 320x240 PICO-8, zero alpha!) ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), P8.BLACK, true)
	apply_shake_transform(3.5)

	# Twinkling starfield
	for st in _stars:
		var blink := sin(_anim_time * 2.5 + float(st["phase"])) > -0.75
		if blink:
			draw_rect(Rect2(float(st["x"]), float(st["y"]), 1, 1), st["col"], true)

	# Distant crescent Earth in upper-middle sky
	var ex := 178.0
	var ey := 56.0
	draw_circle(Vector2(ex, ey), 7.0, P8.DARK_BLUE)
	draw_circle(Vector2(ex - 1.5, ey - 1.0), 6.0, P8.BLUE)
	draw_rect(Rect2(ex - 5, ey - 3, 4, 2), P8.GREEN, true)
	draw_rect(Rect2(ex - 2, ey + 1, 3, 2), P8.GREEN, true)
	draw_circle(Vector2(ex + 3.5, ey + 1.5), 6.0, P8.BLACK)

	# Stage 2+ Solar Wind streaks
	if absf(_wind) > 0.1:
		var wdir := signf(_wind)
		for i in 6:
			var wy := 44.0 + float(i) * 24.0
			var wx := fmod(_anim_time * _wind * 9.0 + float(i) * 61.0, 320.0)
			if wx < 0.0:
				wx += 320.0
			draw_rect(Rect2(floorf(wx), wy, 5, 1), P8.DARK_BLUE, true)
			draw_rect(Rect2(floorf(wx + (4.0 if wdir > 0.0 else 0.0)), wy, 1, 1), P8.INDIGO, true)

	# Jagged lunar terrain fill + crisp vector ridge line
	_draw_terrain()

	# Stage 2+ Orbital Fuel Canister (exact 9x9 pixel-symmetric [F] pod)
	if bool(_fuel_pod.get("active", false)):
		var fp: Vector2 = _fuel_pod["pos"]
		var bob := roundf(sin(_anim_time * 4.5) * 2.0)
		var x := floorf(fp.x) - 4.0
		var y := floorf(fp.y + bob) - 4.0
		var rim: Color = P8.WHITE if int(_anim_time * 8.0) % 2 == 0 else P8.GREEN
		draw_rect(Rect2(x, y, 9, 9), P8.DARK_GREEN, true)
		draw_rect(Rect2(x, y, 9, 1), rim, true)
		draw_rect(Rect2(x, y + 8, 9, 1), rim, true)
		draw_rect(Rect2(x, y, 1, 9), rim, true)
		draw_rect(Rect2(x + 8, y, 1, 9), rim, true)
		# Crisp 3x5 pixel "F" centered with exact 2px L/R and 1px T/B padding
		draw_rect(Rect2(x + 3, y + 2, 3, 1), P8.YELLOW, true)
		draw_rect(Rect2(x + 3, y + 3, 1, 4), P8.YELLOW, true)
		draw_rect(Rect2(x + 4, y + 4, 2, 1), P8.YELLOW, true)

	# Stage 3+ Micrometeorites
	for m in _meteors:
		var mp: Vector2 = m["pos"]
		var mv: Vector2 = m["vel"]
		var tail := mp - mv.normalized() * 8.0
		draw_line(tail, mp, P8.RED, 1.0, false)
		draw_rect(Rect2(floorf(mp.x - 2), floorf(mp.y - 2), 4, 4), P8.ORANGE, true)
		draw_rect(Rect2(floorf(mp.x - 1), floorf(mp.y - 1), 2, 2), P8.YELLOW, true)

	# Lander or crash debris
	if _alive:
		_draw_lander()
	for d in _debris:
		var dp: Vector2 = d["pos"]
		var dr: float = float(d["rot"])
		var a := dp + Vector2(-4, 0).rotated(dr)
		var b := dp + Vector2(4, 0).rotated(dr)
		draw_line(a, b, d["col"], 1.0, false)

	# Sparks & Popups
	for s in _sparks:
		var sp: Vector2 = s["pos"]
		var sz := 2.0 if float(s["age"]) < float(s["life"]) * 0.45 else 1.0
		draw_rect(Rect2(floorf(sp.x), floorf(sp.y), sz, sz), s["col"], true)
	for pop in _popups:
		var pp: Vector2 = pop["pos"]
		draw_string(SILKSCREEN, Vector2(floorf(pp.x - 32.0), floorf(pp.y)), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 8, pop["col"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Top HUD + Telemetry + Result Banner
	_draw_hud()
	draw_boxed_banner(104.0, P8.LIGHT_GRAY, P8.WHITE)

	if _result_title != "" and not _game_over:
		var rbox := Rect2(34, 82, 252, 48)
		draw_rect(rbox, P8.BLACK, true)
		draw_rect(rbox, _result_col, false, 1.0)
		draw_string(SILKSCREEN, Vector2(34, 99), _result_title, HORIZONTAL_ALIGNMENT_CENTER, 252.0, 16, _result_col)
		draw_string(SILKSCREEN, Vector2(34, 112), _result_quip, HORIZONTAL_ALIGNMENT_CENTER, 252.0, 8, P8.LIGHT_GRAY)
		draw_string(SILKSCREEN, Vector2(34, 124), _result_sub, HORIZONTAL_ALIGNMENT_CENTER, 252.0, 8, P8.WHITE)


func _draw_terrain() -> void:
	if _terrain.size() < 2:
		return
	# Fill silhouette polygon below terrain in deep lunar charcoal/dark-blue
	var poly := PackedVector2Array()
	for p in _terrain:
		poly.append(p)
	poly.append(Vector2(320.0, 240.0))
	poly.append(Vector2(0.0, 240.0))
	draw_colored_polygon(poly, P8.DARK_BLUE)

	# Subtle 1px rock strata lines under surface
	for i in range(0, _terrain.size() - 1):
		var p0 := _terrain[i]
		var p1 := _terrain[i + 1]
		draw_line(p0 + Vector2(0, 4), p1 + Vector2(0, 4), P8.BLACK, 1.0, false)
		draw_line(p0, p1, P8.LIGHT_GRAY, 1.0, false)

	# Highlighted landing pads + live approach-envelope beacon feedback
	var alt := maxf(0.0, _terrain_y_at(_pos.x) - (_pos.y + 6.0))
	var safe_approach := absf(_vel.x) <= SAFE_VX and _vel.y <= SAFE_VY and absf(_angle) <= SAFE_ANGLE
	var pulse := int(_anim_time * 6.0) % 2 == 0
	for pad in _pads:
		var x1: float = float(pad["x1"])
		var x2: float = float(pad["x2"])
		var py: float = float(pad["y"])
		var pcol: Color = pad["col"]
		var over_this := _alive and not _landed and _pos.x >= x1 and _pos.x <= x2 and alt < 52.0
		var deck_col := pcol
		if over_this:
			deck_col = (P8.WHITE if pulse else P8.GREEN) if safe_approach else (P8.RED if pulse else P8.ORANGE)
		draw_rect(Rect2(x1, py - 1.0, x2 - x1, 2.0), deck_col, true)
		# End beacons
		var bcol := P8.WHITE if pulse else deck_col
		draw_rect(Rect2(x1, py - 3.0, 2.0, 2.0), bcol, true)
		draw_rect(Rect2(x2 - 2.0, py - 3.0, 2.0, 2.0), bcol, true)
		# Multiplier label right below the pad
		var cx := (x1 + x2) * 0.5
		draw_string(SILKSCREEN, Vector2(floorf(cx - 12.0), minf(py + 10.0, 238.0)), "%dX" % int(pad["mult"]), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 8, pcol)


func _draw_lander() -> void:
	draw_set_transform(Vector2(floorf(_pos.x), floorf(_pos.y)), _angle, Vector2.ONE)

	# Thruster flame (flickering 3-tier PICO-8 plume; oversized red/white blast during ABORT)
	if _thrusting:
		var is_abort := _abort_timer > 0.0
		var flen := (14.0 if int(_anim_time * 32.0) % 2 == 0 else 19.0) if is_abort else (8.0 if int(_anim_time * 28.0) % 2 == 0 else 12.0)
		var outer_col: Color = P8.RED if is_abort else P8.ORANGE
		var w := 3.5 if is_abort else 2.5
		draw_colored_polygon(PackedVector2Array([Vector2(-w, 4), Vector2(w, 4), Vector2(0, 4 + flen)]), outer_col)
		draw_colored_polygon(PackedVector2Array([Vector2(-1.5, 4), Vector2(1.5, 4), Vector2(0, 4 + flen * 0.65)]), P8.YELLOW)
		draw_rect(Rect2(-1, 4, 2, 2), P8.WHITE, true)

	# Landing struts & footpads
	draw_line(Vector2(-3, 2), Vector2(-5, 6), P8.LIGHT_GRAY, 1.0, false)
	draw_line(Vector2(3, 2), Vector2(5, 6), P8.LIGHT_GRAY, 1.0, false)
	draw_rect(Rect2(-6, 5, 3, 1), P8.WHITE, true)
	draw_rect(Rect2(3, 5, 3, 1), P8.WHITE, true)

	# Descent stage (gold foil) + engine bell
	draw_rect(Rect2(-4, 0, 8, 3), P8.YELLOW, true)
	draw_rect(Rect2(-4, 2, 8, 1), P8.ORANGE, true)
	draw_rect(Rect2(-2, 3, 4, 1), P8.DARK_GRAY, true)

	# Ascent cabin (white/gray) + cyan viewport
	draw_rect(Rect2(-3, -4, 6, 4), P8.WHITE, true)
	draw_rect(Rect2(-2, -5, 4, 1), P8.LIGHT_GRAY, true)
	draw_rect(Rect2(-1, -3, 2, 2), P8.BLUE, true)

	# Flashing red beacon on cabin top during ABORT bailout
	if _abort_timer > 0.0 and int(_anim_time * 16.0) % 2 == 0:
		draw_rect(Rect2(-1, -6, 2, 1), P8.RED, true)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_hud() -> void:
	# Clean 2-row telemetry bar (solid black back, permanent non-overlapping slots)
	draw_rect(Rect2(0, 0, 320, 24), P8.BLACK, true)
	draw_line(Vector2(0, 24), Vector2(320, 24), P8.DARK_BLUE, 1.0, false)

	# Row 1: SCORE / HI / SECTOR (always visible)
	draw_string(SILKSCREEN, Vector2(6, 10), "SCORE %06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(102, 10), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
	draw_string(SILKSCREEN, Vector2(234, 10), "SECTOR %02d" % _stage, HORIZONTAL_ALIGNMENT_RIGHT, 80.0, 8, P8.LIGHT_GRAY)

	# Row 2: FUEL bar / dedicated WIND slot / ALT, H-SPD, V-SPD
	var fuel_ratio := clampf(_fuel / MAX_FUEL, 0.0, 1.0)
	var fuel_col: Color = P8.GREEN if fuel_ratio > 0.45 else (P8.YELLOW if fuel_ratio > 0.22 else (P8.RED if int(_anim_time * 10.0) % 2 == 0 else P8.ORANGE))
	draw_string(SILKSCREEN, Vector2(6, 21), "FUEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.LIGHT_GRAY)
	draw_rect(Rect2(34, 14, 60, 7), P8.DARK_BLUE, true)
	draw_rect(Rect2(35, 15, floorf(58.0 * fuel_ratio), 5), fuel_col, true)

	if absf(_wind) > 0.1:
		var wtxt := "WIND >>" if _wind > 0.0 else "<< WIND"
		draw_string(SILKSCREEN, Vector2(106, 21), wtxt, HORIZONTAL_ALIGNMENT_LEFT, 58.0, 8, P8.BLUE)

	var alt := maxi(0, int(roundf(_terrain_y_at(_pos.x) - (_pos.y + 6.0))))
	var vx_abs := absf(_vel.x)
	var vy_val := _vel.y
	var h_col: Color = P8.GREEN if vx_abs <= SAFE_VX else (P8.YELLOW if vx_abs <= SAFE_VX * 1.4 else P8.RED)
	var v_col: Color = P8.GREEN if vy_val <= SAFE_VY else (P8.YELLOW if vy_val <= SAFE_VY * 1.35 else P8.RED)

	draw_string(SILKSCREEN, Vector2(182, 21), "ALT %03d" % alt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.LIGHT_GRAY)
	draw_string(SILKSCREEN, Vector2(242, 21), "H:%02d" % int(roundf(vx_abs)), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, h_col)
	draw_string(SILKSCREEN, Vector2(282, 21), "V:%02d" % int(roundf(maxf(0.0, vy_val))), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, v_col)
