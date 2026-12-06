class_name ArcadeAudio
extends Node
## Console OS menu SFX (C Major Pentatonic) + per-cartridge scale-locked Podium & Game Over jingles.

var _ui_sfx: RetroSFX


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_sfx = RetroSFX.new()
	_ui_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ui_sfx)
	# Crisp C Major Pentatonic (C, D, E, G, A, C) console OS menu SFX
	_ui_sfx.add_arpeggio("ui_move", [783.99], 0.022, 0.22, "pulse25")
	_ui_sfx.add_arpeggio("ui_confirm", [523.25, 783.99], 0.030, 0.28, "pulse25")
	_ui_sfx.add_arpeggio("ui_back", [783.99, 523.25], 0.030, 0.26, "pulse25")
	_ui_sfx.add_arpeggio("ui_launch", [523.25, 659.25, 783.99, 1046.50], 0.042, 0.30, "pulse25")
	_ui_sfx.add_arpeggio("ui_pause", [659.25, 523.25, 783.99], 0.032, 0.26, "square")


func play_ui(kind: String) -> void:
	if _ui_sfx == null:
		return
	var vol := -12.0 if kind == "move" else -8.0
	_ui_sfx.play("ui_" + kind, 0.0, vol)


func _snap_scale_hz(root_hz: float, intervals: Array[int], target_st: int) -> float:
	var best_st := intervals[0]
	var best_dist := 999
	for st in intervals:
		var dist := absi(st - target_st)
		if dist < best_dist:
			best_dist = dist
			best_st = st
	return RetroSFX.note_hz(root_hz, best_st)


func _get_scale_spec(game_id: String) -> Dictionary:
	var spec := ArcadeCatalog.get_scale(game_id)
	var intervals: Array[int] = []
	for iv in spec[1]:
		intervals.append(int(iv))
	return {"root": float(spec[0]), "intervals": intervals}


func play_podium_fanfare(game_id: String, rank: int) -> void:
	if _ui_sfx == null or rank < 1 or rank > 3:
		return
	var sp := _get_scale_spec(game_id)
	var root_hz: float = sp["root"]
	var intervals: Array[int] = sp["intervals"]
	var n1 := _snap_scale_hz(root_hz, intervals, 0)
	var n3 := _snap_scale_hz(root_hz, intervals, 4)
	var n4 := _snap_scale_hz(root_hz, intervals, 5)
	var n5 := _snap_scale_hz(root_hz, intervals, 7)
	var n6 := _snap_scale_hz(root_hz, intervals, 9)
	var n7 := _snap_scale_hz(root_hz, intervals, 10)
	var n8 := _snap_scale_hz(root_hz, intervals, 12)
	if is_equal_approx(n6, n7):
		n6 = n5
	var b1 := n1 * 0.5
	var b4 := n4 * 0.5
	var b5 := n5 * 0.5
	var T := -1.0
	# Punchy ~1.05s 80s arcade bugle fanfare ("da-da-da-DAAA, DAA-DAA-DAAAAA!")
	var lead := [
		n5, n5, n5, n8, T, T,
		n6, T, n7, T,
		n8, T, T, T, T,
	]
	var bass := [
		b5, 0.0, b5, b1, T, 0.0,
		b4, T, b5, T,
		b1, T, T, T, T,
	]
	if rank == 1:
		var harmony := [
			n3, n3, n3, n5, T, T,
			n4, T, n5, T,
			n5, n3 * 2.0, n5 * 2.0, n8 * 2.0, T,
		]
		var bass_1 := [
			b5, b5, b5, b1, T, 0.0,
			b4, T, b5, T,
			b1, b5, n1, T, T,
		]
		_ui_sfx.add_jingle("ui_podium_1", lead, bass_1, 0.072, 0.30, harmony)
		_ui_sfx.play("ui_podium_1", 0.0, -3.0)
	else:
		_ui_sfx.add_jingle("ui_podium", lead, bass, 0.072, 0.28)
		_ui_sfx.play("ui_podium", 0.0, -3.5)


func play_gameover_jingle(game_id: String) -> void:
	if _ui_sfx == null:
		return
	var sp := _get_scale_spec(game_id)
	var root_hz: float = sp["root"]
	var intervals: Array[int] = sp["intervals"]
	var n1 := _snap_scale_hz(root_hz, intervals, 0)
	var n2 := _snap_scale_hz(root_hz, intervals, 2)
	var n3 := _snap_scale_hz(root_hz, intervals, 4)
	var n4 := _snap_scale_hz(root_hz, intervals, 5)
	var n5 := _snap_scale_hz(root_hz, intervals, 7)
	if is_equal_approx(n4, n3):
		n4 = n5
	var b1 := n1 * 0.5
	var b2 := n2 * 0.5
	var b4 := n4 * 0.5
	var T := -1.0
	# Slow, dejected descending thirds (5-- 3-- 4-- 2-- 1----) with voice-exchange bass (I-I-ii-iv-I)
	var lead := [n5, T, n3, T, n4, T, n2, T, n1, T, T, T]
	var bass := [b1, T, b1, T, b2, T, b4, T, b1, T, T, T]
	_ui_sfx.add_jingle("ui_gameover", lead, bass, 0.120, 0.25)
	_ui_sfx.play("ui_gameover", 0.0, -4.0)
