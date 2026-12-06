class_name DemoManager
extends Node
## 60 FPS Attract Mode demo recorder, background PNG+OGG saver, page cache, and playback engine.

signal recording_started
signal recording_saving
signal recording_finished(ok: bool)

const P8 := preload("res://shared/pico8.gd")
const DEMO_DIR := "res://demos"
const DEMO_FPS := 60.0
const DEMO_COLS := 10
const DEMO_ROWS := 16
const DEMO_FRAMES_PER_PAGE := 160  # 3200x3840 per page (WebGL2-safe < 4096)
const DEMO_PAGES := 3
const DEMO_TOTAL_FRAMES := 480     # 8.0s @ 60 FPS across 3 packed PICO-8 PNG pages

var rec_active := false
var _rec_game_id := ""
var _rec_accum := 0.0
var _rec_frames: Array[Image] = []
var _rec_save_thread: Thread
var _audio_rec: AudioEffectRecord
var _demo_audio_player: AudioStreamPlayer
var _demo_page_cache: Dictionary = {}
var _attract_index := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_demo_audio_player = AudioStreamPlayer.new()
	_demo_audio_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_demo_audio_player)


func _exit_tree() -> void:
	if _rec_save_thread != null and _rec_save_thread.is_started():
		_rec_save_thread.wait_to_finish()
		_rec_save_thread = null


func remaining_record_seconds() -> float:
	return maxf(0.0, float(DEMO_TOTAL_FRAMES - _rec_frames.size()) / DEMO_FPS)


func step_recording(delta: float, hub_scene_path: String) -> void:
	if not rec_active:
		return
	var cur := get_tree().current_scene
	if cur == null or cur.scene_file_path == hub_scene_path:
		cancel_recording()
		return
	if get_tree().paused:
		return
	_rec_accum += delta
	var step := 1.0 / DEMO_FPS
	while _rec_accum >= step and _rec_frames.size() < DEMO_TOTAL_FRAMES:
		_rec_accum -= step
		_capture_frame()
	if _rec_frames.size() >= DEMO_TOTAL_FRAMES:
		_finish_recording()


func start_recording(game_id: String) -> void:
	if game_id == "":
		return
	rec_active = true
	_rec_game_id = game_id
	_rec_accum = 0.0
	_rec_frames.clear()
	var rec := _ensure_audio_recorder()
	rec.set_recording_active(true)
	recording_started.emit()


func cancel_recording() -> void:
	if _audio_rec != null and _audio_rec.is_recording_active():
		_audio_rec.set_recording_active(false)
	rec_active = false
	_rec_game_id = ""
	_rec_frames.clear()


func has_demo(game_id: String) -> bool:
	if game_id == "":
		return false
	var rp := _page_path(game_id, 0)
	if ResourceLoader.exists(rp):
		return true
	if OS.is_debug_build():
		return FileAccess.file_exists(ProjectSettings.globalize_path(rp))
	return false


func get_available_demos() -> Array[String]:
	var out: Array[String] = []
	for gid in ArcadeCatalog.get_playable_ids():
		if has_demo(gid):
			out.append(gid)
	return out


func next_attract_demo() -> String:
	var demos := get_available_demos()
	if demos.is_empty():
		return ""
	if _attract_index < 0:
		_attract_index = randi() % demos.size()
	else:
		_attract_index = (_attract_index + 1) % demos.size()
	return demos[_attract_index]


func load_demo_pages(game_id: String) -> Array[Texture2D]:
	var pages: Array[Texture2D] = []
	if game_id == "":
		return pages
	if not OS.is_debug_build() and _demo_page_cache.has(game_id):
		return _demo_page_cache[game_id]
	for p in DEMO_PAGES:
		var rp := _page_path(game_id, p)
		var tex: Texture2D = null
		if OS.is_debug_build():
			var abs_p := ProjectSettings.globalize_path(rp)
			if FileAccess.file_exists(abs_p):
				var img := Image.load_from_file(abs_p)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		if tex == null and ResourceLoader.exists(rp):
			var res := ResourceLoader.load(rp)
			if res is Texture2D:
				tex = res
		if tex == null:
			return []
		pages.append(tex)
	if not OS.is_debug_build():
		_demo_page_cache[game_id] = pages
	return pages


func load_demo_audio(game_id: String) -> AudioStream:
	if game_id == "":
		return null
	var rp_ogg := _ogg_path(game_id)
	if OS.is_debug_build():
		var abs_ogg := ProjectSettings.globalize_path(rp_ogg)
		if FileAccess.file_exists(abs_ogg):
			var ogg := AudioStreamOggVorbis.load_from_file(abs_ogg)
			if ogg != null:
				return ogg
	if ResourceLoader.exists(rp_ogg):
		var res := ResourceLoader.load(rp_ogg)
		if res is AudioStream:
			return res
	var rp_wav := _wav_path(game_id)
	if OS.is_debug_build():
		var abs_wav := ProjectSettings.globalize_path(rp_wav)
		if FileAccess.file_exists(abs_wav):
			var wav := AudioStreamWAV.load_from_file(abs_wav)
			if wav != null:
				return wav
	if ResourceLoader.exists(rp_wav):
		var res_w := ResourceLoader.load(rp_wav)
		if res_w is AudioStream:
			return res_w
	return null


func play_audio(game_id: String) -> void:
	if _demo_audio_player == null:
		return
	var stream := load_demo_audio(game_id)
	_demo_audio_player.stop()
	_demo_audio_player.stream = stream
	if stream != null:
		_demo_audio_player.play(0.0)


func restart_audio() -> void:
	if _demo_audio_player != null and _demo_audio_player.stream != null:
		_demo_audio_player.play(0.0)


func stop_audio() -> void:
	if _demo_audio_player != null:
		_demo_audio_player.stop()
		_demo_audio_player.stream = null


func get_audio_time() -> float:
	if _demo_audio_player != null and _demo_audio_player.playing:
		return _demo_audio_player.get_playback_position() + AudioServer.get_time_since_last_mix()
	return -1.0


static func draw_frame(canvas: CanvasItem, pages: Array[Texture2D], t: float) -> void:
	if pages.is_empty():
		return
	var frame := clampi(int(floorf(t * DEMO_FPS)), 0, DEMO_TOTAL_FRAMES - 1)
	var page_idx := clampi(int(float(frame) / float(DEMO_FRAMES_PER_PAGE)), 0, pages.size() - 1)
	var local_i := frame % DEMO_FRAMES_PER_PAGE
	var col := local_i % DEMO_COLS
	var row := int(float(local_i) / float(DEMO_COLS))
	var src := Rect2(col * 320, row * 240, 320, 240)
	canvas.draw_texture_rect_region(pages[page_idx], Rect2(0, 0, 320, 240), src)


func _page_path(game_id: String, page: int) -> String:
	return "%s/%s_%d.png" % [DEMO_DIR, game_id, page]


func _ogg_path(game_id: String) -> String:
	return "%s/%s.ogg" % [DEMO_DIR, game_id]


func _wav_path(game_id: String) -> String:
	return "%s/%s.wav" % [DEMO_DIR, game_id]


func _ensure_audio_recorder() -> AudioEffectRecord:
	if _audio_rec == null:
		_audio_rec = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, _audio_rec)
	return _audio_rec


func _find_game_viewport(node: Node) -> SubViewport:
	if node == null:
		return null
	if node is SubViewport and node.size == Vector2i(320, 240):
		return node
	for child in node.get_children():
		var found := _find_game_viewport(child)
		if found != null:
			return found
	return null


func _capture_frame() -> void:
	var vp := _find_game_viewport(get_tree().current_scene)
	var img: Image = null
	if vp != null:
		img = vp.get_texture().get_image()
	else:
		img = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	if img.get_width() != 320 or img.get_height() != 240:
		img.resize(320, 240, Image.INTERPOLATE_NEAREST)
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	_rec_frames.append(img)


func _finish_recording() -> void:
	var gid := _rec_game_id
	var frames := _rec_frames.duplicate()
	var raw_audio: AudioStreamWAV = null
	if _audio_rec != null and _audio_rec.is_recording_active():
		_audio_rec.set_recording_active(false)
		raw_audio = _audio_rec.get_recording()
	rec_active = false
	_rec_game_id = ""
	_rec_frames.clear()
	if frames.is_empty():
		return
	var abs_dir := ProjectSettings.globalize_path(DEMO_DIR)
	var abs_pages: Array[String] = []
	for p in DEMO_PAGES:
		abs_pages.append(ProjectSettings.globalize_path(_page_path(gid, p)))
	var abs_ogg := ProjectSettings.globalize_path(_ogg_path(gid))
	var abs_wav := ProjectSettings.globalize_path(_wav_path(gid))
	if _rec_save_thread != null and _rec_save_thread.is_started():
		_rec_save_thread.wait_to_finish()
	recording_saving.emit()
	_rec_save_thread = Thread.new()
	_rec_save_thread.start(_save_worker.bind(frames, raw_audio, abs_dir, abs_pages, abs_ogg, abs_wav))


func _save_worker(frames: Array, raw_audio: AudioStreamWAV, abs_dir: String, abs_pages: Array[String], abs_ogg: String, abs_wav: String) -> void:
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var err := OK
	for p in DEMO_PAGES:
		var sheet := Image.create(320 * DEMO_COLS, 240 * DEMO_ROWS, false, Image.FORMAT_RGB8)
		sheet.fill(P8.BLACK)
		var base_idx := p * DEMO_FRAMES_PER_PAGE
		for local_i in DEMO_FRAMES_PER_PAGE:
			var fi := base_idx + local_i
			if fi >= frames.size():
				break
			var col := local_i % DEMO_COLS
			var row := int(float(local_i) / float(DEMO_COLS))
			sheet.blit_rect(frames[fi], Rect2i(0, 0, 320, 240), Vector2i(col * 320, row * 240))
		var page_err := sheet.save_png(abs_pages[p])
		if page_err != OK:
			err = page_err
	if raw_audio != null and raw_audio.data.size() > 0:
		var tmp_wav := abs_ogg + ".tmp.wav"
		if raw_audio.save_to_wav(tmp_wav) == OK:
			var out := []
			var code := OS.execute("ffmpeg", ["-y", "-i", tmp_wav, "-ac", "1", "-ar", "22050", "-c:a", "libvorbis", "-q:a", "3", abs_ogg], out, true)
			if code == 0 and FileAccess.file_exists(abs_ogg):
				DirAccess.remove_absolute(tmp_wav)
				if FileAccess.file_exists(abs_wav):
					DirAccess.remove_absolute(abs_wav)
			else:
				DirAccess.rename_absolute(tmp_wav, abs_wav)
	call_deferred("_on_saved", err)


func _on_saved(err: int) -> void:
	if _rec_save_thread != null and _rec_save_thread.is_started():
		_rec_save_thread.wait_to_finish()
		_rec_save_thread = null
	recording_finished.emit(err == OK)
