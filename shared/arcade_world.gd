class_name ArcadeWorld
extends Node2D
## Shared 320x240 PICO-8 base class for Pico Arcade cartridge worlds (#10+).
## Unifies score/best/lives/stage state, HUD & boxed banner rendering, rumble, shake,
## game-over reporting, and Debug Menu stage-jump hooks.

signal game_over_triggered(score: int, best: int, rank: int)
signal player_acted

const P8 := preload("res://shared/pico8.gd")
const SILKSCREEN := preload("res://shared/fonts/Silkscreen-Regular.ttf")

var sfx: Node
var _score := 0
var _best := 0
var _lives := 3
var _stage := 1
var _game_over := false
var _acted := false
var _shake := 0.0
var _anim_time := 0.0
var _banner_text := ""
var _banner_timer := 0.0


func begin_session(game_id: String, starting_lives: int = 3) -> void:
	_score = 0
	_best = ArcadeManager.get_best_score(game_id)
	_lives = starting_lives
	_stage = 1
	_game_over = false
	_acted = false
	_shake = 0.0
	_anim_time = 0.0
	_banner_text = ""
	_banner_timer = 0.0
	ArcadeManager.mark_game_played(game_id)


func add_score(pts: int) -> void:
	_score += pts
	_best = maxi(_best, _score)


func trigger_game_over(game_id: String) -> void:
	if _game_over:
		return
	_game_over = true
	var rank := ArcadeManager.record_score(game_id, _score)
	_best = ArcadeManager.get_best_score(game_id)
	game_over_triggered.emit(_score, _best, rank)


func mark_acted() -> void:
	if not _acted:
		_acted = true
		player_acted.emit()


func show_banner(text: String, duration: float = 1.6) -> void:
	_banner_text = text
	_banner_timer = duration


func step_common_timers(delta: float) -> void:
	_anim_time += delta
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.4)
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)


func apply_shake_transform(max_px: float = 3.5) -> void:
	var shake_off := Vector2.ZERO
	if _shake > 0.0:
		var mag := _shake * _shake * max_px
		shake_off = Vector2(roundf(randf_range(-mag, mag)), roundf(randf_range(-mag, mag)))
	draw_set_transform(shake_off, 0.0, Vector2.ONE)


func draw_top_hud(right_text: String = "", right_col: Color = P8.BLUE, draw_divider: bool = false) -> void:
	draw_string(SILKSCREEN, Vector2(6, 14), "SCORE %06d" % _score, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.WHITE)
	draw_string(SILKSCREEN, Vector2(114, 14), "HI %06d" % _best, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, P8.INDIGO)
	if right_text != "":
		draw_string(SILKSCREEN, Vector2(244, 14), right_text, HORIZONTAL_ALIGNMENT_RIGHT, 70.0, 8, right_col)
	if draw_divider:
		draw_line(Vector2(0, 18), Vector2(320, 18), P8.DARK_BLUE, 1.0, false)


func draw_boxed_banner(y: float = 104.0, border_col: Color = P8.WHITE, text_col: Color = P8.WHITE) -> void:
	if _banner_timer <= 0.0 or _game_over or _banner_text == "":
		return
	var bw := clampf(float(_banner_text.length() * 11 + 24), 108.0, 260.0)
	var bx := roundf((320.0 - bw) * 0.5)
	var rect := Rect2(bx, y, bw, 22.0)
	draw_rect(rect, P8.BLACK, true)
	draw_rect(rect, border_col, false, 1.0)
	draw_string(SILKSCREEN, Vector2(bx, y + 16.0), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 16, text_col)


func rumble(weak: float, strong: float, duration: float) -> void:
	ArcadeManager.rumble(weak, strong, duration)


func debug_jump_stage(delta: int = 1) -> void:
	_stage = maxi(1, _stage + delta)
	show_banner("STAGE %d" % _stage, 1.4)
	queue_redraw()
