extends Control

signal frame_selected(index: int)
signal strip_scrubbed(step_dir: int)

const CARD_W := 46
const CARD_H := 44
const CARD_Y := 16
const STRIDE := 54
const CENTER_X := 135

var frames: Array[Dictionary] = []
var selected_index: int = 0
var interaction_locked: bool = false
var is_freq_tuned: bool = true
var is_tape_burned: bool = false
var is_head_foggy: bool = false

var _scroll_px: float = 0.0
var _last_scroll_px: float = 0.0
var _is_dragging: bool = false
var _drag_moved: bool = false
var _press_x: float = 0.0
var _press_scroll: float = 0.0
var _snap_tween: Tween = null
var _tape_loaded: bool = false
var _external_reel_speed: float = 0.0
var _scrub_reel_vel: float = 0.0
var _reel_phase: float = 0.0
var _last_reel_step: int = 0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_tape_loaded(loaded: bool) -> void:
	_tape_loaded = loaded
	if not _tape_loaded:
		_external_reel_speed = 0.0
		_scrub_reel_vel = 0.0
	queue_redraw()


func set_reel_drive_speed(speed: float) -> void:
	_external_reel_speed = speed


func get_active_reel_speed() -> float:
	if not _tape_loaded or is_tape_burned:
		return 0.0
	return _external_reel_speed + _scrub_reel_vel


func _process(delta: float) -> void:
	var scroll_delta: float = _scroll_px - _last_scroll_px
	_last_scroll_px = _scroll_px
	if absf(scroll_delta) > 0.01:
		var inst_vel: float = clampf((scroll_delta / maxf(delta, 0.008)) * 0.14, -22.0, 22.0)
		_scrub_reel_vel = lerpf(_scrub_reel_vel, inst_vel, 0.55)
	else:
		_scrub_reel_vel = move_toward(_scrub_reel_vel, 0.0, delta * 28.0)

	if not _tape_loaded or is_tape_burned:
		return

	var total_speed: float = _external_reel_speed + _scrub_reel_vel
	if absf(total_speed) > 0.08:
		_reel_phase = fposmod(_reel_phase + total_speed * delta, 8.0)
		var step_i: int = int(floor(_reel_phase)) % 8
		if step_i != _last_reel_step:
			_last_reel_step = step_i
			queue_redraw()


func setup_frames(new_frames: Array[Dictionary], initial_idx: int = 0, freq_tuned: bool = true) -> void:
	frames = new_frames
	is_freq_tuned = freq_tuned
	is_tape_burned = false
	is_head_foggy = false
	selected_index = clampi(initial_idx, 0, max(0, frames.size() - 1))
	_kill_snap_tween()
	_scroll_px = float(selected_index * STRIDE)
	_last_scroll_px = _scroll_px
	_tape_loaded = not frames.is_empty()
	queue_redraw()


func set_freq_tuned(tuned: bool) -> void:
	is_freq_tuned = tuned
	queue_redraw()


func set_burned(burned: bool) -> void:
	is_tape_burned = burned
	queue_redraw()


func set_head_foggy(foggy: bool) -> void:
	is_head_foggy = foggy
	queue_redraw()


func select_frame_animated(index: int, duration: float = 0.16) -> void:
	if frames.is_empty():
		return
	var clamped := clampi(index, 0, frames.size() - 1)
	var changed := (clamped != selected_index)
	selected_index = clamped
	_kill_snap_tween()
	var target_px := float(selected_index * STRIDE)
	if duration <= 0.001:
		_set_scroll_px(target_px)
	else:
		_snap_tween = create_tween()
		_snap_tween.set_trans(Tween.TRANS_QUAD)
		_snap_tween.set_ease(Tween.EASE_OUT)
		_snap_tween.tween_method(_set_scroll_px, _scroll_px, target_px, duration)
	if changed:
		frame_selected.emit(selected_index)


func _set_scroll_px(val: float) -> void:
	_scroll_px = val
	queue_redraw()


func _kill_snap_tween() -> void:
	if _snap_tween != null and _snap_tween.is_valid():
		_snap_tween.kill()


func _gui_input(event: InputEvent) -> void:
	if interaction_locked or frames.is_empty():
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if st.pressed:
			_begin_pointer(st.position.x)
		else:
			_end_pointer(st.position)
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_move_pointer(sd.position.x)
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_pointer(mb.position.x)
			else:
				_end_pointer(mb.position)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_dragging:
			_move_pointer(mm.position.x)
			accept_event()


func _begin_pointer(pos_x: float) -> void:
	_kill_snap_tween()
	_is_dragging = true
	_drag_moved = false
	_press_x = pos_x
	_press_scroll = _scroll_px


func _move_pointer(pos_x: float) -> void:
	if not _is_dragging:
		return
	var dx := pos_x - _press_x
	if absf(dx) >= 4.0:
		_drag_moved = true
	var max_scroll := float(max(0, frames.size() - 1) * STRIDE)
	_scroll_px = clampf(_press_scroll - dx, -16.0, max_scroll + 16.0)

	var nearest := clampi(roundi(_scroll_px / float(STRIDE)), 0, frames.size() - 1)
	if nearest != selected_index:
		var dir := 1 if nearest > selected_index else -1
		selected_index = nearest
		strip_scrubbed.emit(dir)
		frame_selected.emit(selected_index)
	queue_redraw()


func _end_pointer(pos: Vector2) -> void:
	if not _is_dragging:
		return
	_is_dragging = false

	if not _drag_moved:
		var tapped := _hit_test_card(pos)
		if tapped != -1 and tapped != selected_index:
			strip_scrubbed.emit(1 if tapped > selected_index else -1)
			select_frame_animated(tapped, 0.14)
			return

	select_frame_animated(selected_index, 0.12)


func _hit_test_card(pos: Vector2) -> int:
	var scroll_i := roundi(_scroll_px)
	for i in range(frames.size()):
		var cx := CENTER_X + i * STRIDE - scroll_i
		var rx := cx - int(CARD_W / 2)
		var card_rect := Rect2(rx - 2, CARD_Y - 4, CARD_W + 4, size.y - CARD_Y)
		if card_rect.has_point(pos):
			return i
	return -1


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	var scroll_i := roundi(_scroll_px)

	# Recessed tape deck trough
	draw_rect(Rect2(0, 0, w, h), Color("#12151C"))
	draw_rect(Rect2(0, 0, w, 1), Color("#2A313D"))
	draw_rect(Rect2(0, h - 1, w, 1), Color("#2A313D"))

	# Perforated brown magnetic film strip (charred if burned)
	var film_col := Color("#231114") if is_tape_burned else Color("#38271D")
	var film_hi := Color("#4A121C") if is_tape_burned else Color("#593F2E")
	draw_rect(Rect2(0, 8, w, 56), film_col)
	draw_rect(Rect2(0, 8, w, 1), film_hi)
	draw_rect(Rect2(0, 63, w, 1), Color("#221711"))

	var perf_offset := posmod(-scroll_i, 8)
	for px in range(perf_offset - 8, w + 8, 8):
		draw_rect(Rect2(px, 10, 4, 3), Color("#14171E"))
		draw_rect(Rect2(px, 59, 4, 3), Color("#14171E"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size

	for i in range(frames.size()):
		var fdata := frames[i]
		var cx := CENTER_X + i * STRIDE - scroll_i
		var lx := cx - int(CARD_W / 2)
		if lx + CARD_W < -8 or lx > w + 8:
			continue

		var is_sel := (i == selected_index)
		var intervention := String(fdata.get("intervention", "NONE"))
		var is_anom := bool(fdata.get("is_anomaly", false))
		var false_anom := bool(fdata.get("false_anomaly", false))
		var active_false_parasite := (false_anom and not is_freq_tuned and intervention == "NONE")
		var foggy_masked := (is_head_foggy and intervention == "NONE" and not is_tape_burned)
		var shows_red := ((is_anom and intervention == "NONE") or active_false_parasite)
		if foggy_masked:
			shows_red = false
		var archived := bool(fdata.get("archived", false))

		var border_col := Color("#8A95A6")
		if is_tape_burned:
			border_col = Color("#FF3B4E")
		elif foggy_masked:
			border_col = Color("#8C621F")
		elif intervention == "PATCH" or intervention == "CUT":
			border_col = Color("#39D98A")
		elif shows_red and not archived:
			border_col = Color("#FF3B4E")
		elif archived:
			border_col = Color("#D4A5FF")

		if is_sel:
			draw_rect(Rect2(lx - 1, CARD_Y - 1, CARD_W + 2, CARD_H + 2), Color("#E8ECF2"))

		draw_rect(Rect2(lx, CARD_Y, CARD_W, CARD_H), border_col)
		draw_rect(Rect2(lx + 1, CARD_Y + 1, CARD_W - 2, CARD_H - 2), Color("#0B1020"))

		_draw_frame_thumbnail(Rect2i(lx + 2, CARD_Y + 2, CARD_W - 4, CARD_H - 4), fdata, active_false_parasite)

		if font != null:
			var tc := String(fdata.get("timecode", "00:00"))
			var title := tr(String(fdata.get("title_key", "")))
			var text_col := Color("#E8ECF2")
			if is_tape_burned:
				text_col = Color("#FF3B4E")
			elif foggy_masked:
				text_col = Color("#F4C95D") if is_sel else Color("#8C621F")
			elif intervention == "PATCH" or intervention == "CUT":
				text_col = Color("#39D98A")
			elif shows_red:
				text_col = Color("#FF3B4E")
			elif archived:
				text_col = Color("#D4A5FF")
			elif not is_sel:
				text_col = Color("#9BA6B8")

			var tc_w := int(font.get_string_size(tc, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
			var ti_w := int(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
			draw_string(font, Vector2(cx - int(tc_w / 2), 73), tc, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)
			draw_string(font, Vector2(cx - int(ti_w / 2), 83), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)

	_draw_playhead_arrow(CENTER_X, 1)
	_draw_strip_guide_reels(w)


func _draw_strip_guide_reels(w: int) -> void:
	var step_i: int = int(floor(_reel_phase)) % 8
	var is_moving: bool = (_tape_loaded and not is_tape_burned and absf(_external_reel_speed + _scrub_reel_vel) > 0.25)
	_draw_mini_reel(Vector2i(11, 4), step_i, is_moving)
	_draw_mini_reel(Vector2i(w - 12, 4), step_i, is_moving)

	# Subtle moving magnetic tension ticks flanking the mini reels when active
	var tick_col: Color = Color("#78E8FF") if is_moving else Color("#2A313D")
	var shift: int = step_i % 4
	for k in range(3):
		var lx: int = 21 + ((k * 8 + shift * 2) % 24)
		var rx: int = w - 45 + ((k * 8 + shift * 2) % 24)
		draw_rect(Rect2(lx, 3, 2, 1), tick_col)
		draw_rect(Rect2(rx, 3, 2, 1), tick_col)


func _draw_mini_reel(center: Vector2i, step_i: int, active: bool) -> void:
	var rim_col: Color = Color("#78E8FF") if active else Color("#475263")
	var body_col: Color = Color("#2A313D") if not is_tape_burned else Color("#4A121C")
	var spoke_col: Color = Color("#E8ECF2") if active else Color("#8A95A6")
	draw_rect(Rect2(center.x - 3, center.y - 3, 7, 7), rim_col)
	draw_rect(Rect2(center.x - 2, center.y - 2, 5, 5), body_col)
	draw_rect(Rect2(center.x, center.y, 1, 1), Color("#0B1020"))
	match step_i % 4:
		0:
			draw_rect(Rect2(center.x, center.y - 2, 1, 1), spoke_col)
			draw_rect(Rect2(center.x, center.y + 2, 1, 1), spoke_col)
		1:
			draw_rect(Rect2(center.x + 2, center.y - 1, 1, 1), spoke_col)
			draw_rect(Rect2(center.x - 2, center.y + 1, 1, 1), spoke_col)
		2:
			draw_rect(Rect2(center.x - 2, center.y, 1, 1), spoke_col)
			draw_rect(Rect2(center.x + 2, center.y, 1, 1), spoke_col)
		3:
			draw_rect(Rect2(center.x - 2, center.y - 1, 1, 1), spoke_col)
			draw_rect(Rect2(center.x + 2, center.y + 1, 1, 1), spoke_col)


func _draw_playhead_arrow(cx: int, top_y: int) -> void:
	draw_rect(Rect2(cx - 2, top_y, 5, 4), Color("#181C24"))
	draw_rect(Rect2(cx - 1, top_y + 1, 3, 3), Color("#E8ECF2"))
	draw_rect(Rect2(cx - 4, top_y + 4, 9, 2), Color("#E8ECF2"))
	draw_rect(Rect2(cx - 3, top_y + 6, 7, 2), Color("#E8ECF2"))
	draw_rect(Rect2(cx - 2, top_y + 8, 5, 2), Color("#E8ECF2"))
	draw_rect(Rect2(cx - 1, top_y + 10, 3, 2), Color("#E8ECF2"))
	draw_rect(Rect2(cx, top_y + 12, 1, 2), Color("#E8ECF2"))


func _draw_frame_thumbnail(r: Rect2i, fdata: Dictionary, active_false_parasite: bool) -> void:
	var vtype := String(fdata.get("visual_type", "corridor"))
	var intervention := String(fdata.get("intervention", "NONE"))
	var patch_id := String(fdata.get("patch_id", ""))
	var archived := bool(fdata.get("archived", false))
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y

	draw_rect(Rect2(x, y, w, h), Color("#1B2845"))

	match vtype:
		"corridor":
			draw_rect(Rect2(x, y + 28, w, h - 28), Color("#2A313D"))
			draw_rect(Rect2(x + 13, y + 8, 16, 22), Color("#0B1020"))
			draw_rect(Rect2(x + 17, y + 3, 8, 2), Color("#E8ECF2"))
			draw_rect(Rect2(x + 3, y + 8, 5, 24), Color("#3E5C76"))
			draw_rect(Rect2(x + w - 8, y + 8, 5, 24), Color("#3E5C76"))
		"stairs":
			draw_rect(Rect2(x, y, w, h), Color("#162033"))
			for s in range(6):
				draw_rect(Rect2(x + 4 + s * 6, y + 30 - s * 4, w - 6 - s * 6, 4), Color("#3E5C76"))
			draw_rect(Rect2(x + 4, y + 10, 2, 22), Color("#8A95A6"))
		"stairs_loop_anomaly":
			var bg := Color("#2B0D14") if intervention == "NONE" else Color("#16242E")
			var step_col := Color("#FF3B4E") if intervention == "NONE" else Color("#39D98A")
			draw_rect(Rect2(x, y, w, h), bg)
			for s in range(5):
				draw_rect(Rect2(x + 3 + s * 7, y + 31 - s * 5, 12, 3), step_col)
			if intervention == "NONE":
				draw_rect(Rect2(x + 18, y + 5, 20, 4), Color("#4A121C"))
				draw_rect(Rect2(x + 20, y + 6, 4, 2), Color("#FF3B4E"))
				draw_rect(Rect2(x + 28, y + 6, 6, 2), Color("#FF3B4E"))
		"abyss":
			draw_rect(Rect2(x, y, w, 14), Color("#3E5C76"))
			draw_rect(Rect2(x + 4, y + 14, w - 8, h - 14), Color("#070A12"))
			for rx in range(x + 4, x + w - 4, 4):
				draw_rect(Rect2(rx, y + 8, 2, 6), Color("#181C24"))
		"locked_door":
			draw_rect(Rect2(x, y, w, h), Color("#242D3B"))
			draw_rect(Rect2(x + 10, y + 5, 22, h - 5), Color("#3E5C76"))
			draw_rect(Rect2(x + 11, y + 6, 20, h - 6), Color("#2A384A"))
			draw_rect(Rect2(x + 19, y + 17, 4, 3), Color("#8A95A6"))
			draw_rect(Rect2(x + 18, y + 20, 6, 6), Color("#E09F3E"))
		"platform":
			draw_rect(Rect2(x, y, w, h), Color("#1D1328"))
			draw_rect(Rect2(x, y + 27, w, h - 27), Color("#2A313D"))
			draw_rect(Rect2(x, y + 27, w, 2), Color("#E09F3E"))
			draw_rect(Rect2(x + 8, y + 4, 4, 23), Color("#6B3FA0"))
			draw_rect(Rect2(x + 30, y + 4, 4, 23), Color("#6B3FA0"))
		"mirror_hall":
			draw_rect(Rect2(x, y, w, h), Color("#221530"))
			draw_rect(Rect2(x + 6, y + 5, 13, 28), Color("#6B3FA0"))
			draw_rect(Rect2(x + 7, y + 6, 11, 26), Color("#140C1C"))
			draw_rect(Rect2(x + 23, y + 5, 13, 28), Color("#6B3FA0"))
			draw_rect(Rect2(x + 24, y + 6, 11, 26), Color("#140C1C"))
			# Calm reflection when tuned, false red ghost when detuned
			var refl_col := Color("#FF3B4E") if active_false_parasite else Color("#D4A5FF")
			draw_rect(Rect2(x + 11, y + 13, 4, 14), refl_col)
			if active_false_parasite:
				draw_rect(Rect2(x + 27, y + 11, 5, 16), Color("#FF3B4E"))
		"mirror_whisper_anomaly":
			var m_bg := Color("#2B0D1C") if intervention == "NONE" else Color("#18282B")
			var m_col := Color("#FF3B4E") if intervention == "NONE" else Color("#39D98A")
			draw_rect(Rect2(x, y, w, h), m_bg)
			draw_rect(Rect2(x + 8, y + 4, 26, 30), m_col)
			draw_rect(Rect2(x + 10, y + 6, 22, 26), Color("#12091A"))
			draw_rect(Rect2(x + 16, y + 12, 4, 16), m_col)
			if intervention == "NONE":
				draw_rect(Rect2(x + 22, y + 10, 5, 18), Color("#D4A5FF"))
				draw_rect(Rect2(x + 6, y + 18, 30, 2), Color("#FF3B4E"))
		"wet_road":
			draw_rect(Rect2(x, y, w, 14), Color("#2D1018"))
			draw_rect(Rect2(x, y + 14, w, h - 14), Color("#181C24"))
			for dy in range(16, h - 2, 7):
				draw_rect(Rect2(x + 20, y + dy, 2, 4), Color("#E8ECF2"))
		"crossroad":
			draw_rect(Rect2(x, y, w, h), Color("#1A1E26"))
			draw_rect(Rect2(x, y + 18, w, 8), Color("#2A313D"))
			draw_rect(Rect2(x + 17, y, 8, h), Color("#2A313D"))
			draw_rect(Rect2(x + 31, y + 4, 5, 11), Color("#10141D"))
			draw_rect(Rect2(x + 32, y + 6, 3, 3), Color("#E09F3E"))
		"brake_panic_anomaly":
			var b_bg := Color("#330A12") if intervention == "NONE" else Color("#162624")
			var b_col := Color("#FF3B4E") if intervention == "NONE" else Color("#39D98A")
			draw_rect(Rect2(x, y, w, h), b_bg)
			draw_rect(Rect2(x + 6, y + 10, 4, 26), b_col)
			draw_rect(Rect2(x + 28, y + 8, 4, 28), b_col)
			if intervention == "NONE":
				draw_rect(Rect2(x + 14, y + 6, 14, 10), Color("#FF4D4D"))
				draw_rect(Rect2(x + 3, y + 22, w - 6, 3), Color("#FF3B4E"))
		"headlights":
			draw_rect(Rect2(x, y, w, h), Color("#140B10"))
			draw_rect(Rect2(x + 8, y + 16, 8, 6), Color("#F4C95D"))
			draw_rect(Rect2(x + 26, y + 16, 8, 6), Color("#F4C95D"))
			draw_rect(Rect2(x + 5, y + 22, 14, 14), Color("#473314"))
			draw_rect(Rect2(x + 23, y + 22, 14, 14), Color("#473314"))
		"clock_shop":
			draw_rect(Rect2(x, y, w, h), Color("#1C150C"))
			draw_rect(Rect2(x + 3, y + 3, w - 6, h - 10), Color("#5C4326"))
			draw_rect(Rect2(x + 5, y + 5, w - 10, h - 14), Color("#120D08"))
			draw_rect(Rect2(x + 5, y + 22, w - 10, 2), Color("#3D2B17"))
			draw_rect(Rect2(x + 8, y + 9, 9, 9), Color("#E09F3E"))
			draw_rect(Rect2(x + 10, y + 11, 5, 5), Color("#F4C95D"))
			draw_rect(Rect2(x + 12, y + 11, 1, 3), Color("#120D08"))
			draw_rect(Rect2(x + 23, y + 7, 11, 11), Color("#E09F3E"))
			draw_rect(Rect2(x + 25, y + 9, 7, 7), Color("#F4C95D"))
			draw_rect(Rect2(x + 28, y + 10, 1, 3), Color("#120D08"))
			draw_rect(Rect2(x + 28, y + 12, 3, 1), Color("#120D08"))
			draw_rect(Rect2(x + 14, y + 24, 14, 5), Color("#8C621F"))
		"watch_bench":
			draw_rect(Rect2(x, y, w, h), Color("#1E170E"))
			draw_rect(Rect2(x, y + 24, w, h - 24), Color("#5C4326"))
			draw_rect(Rect2(x, y + 24, w, 2), Color("#8C621F"))
			draw_rect(Rect2(x + 6, y + 8, 2, 16), Color("#475263"))
			draw_rect(Rect2(x + 6, y + 8, 9, 2), Color("#475263"))
			draw_rect(Rect2(x + 11, y + 10, 8, 4), Color("#E09F3E"))
			draw_rect(Rect2(x + 10, y + 14, 10, 10), Color("#473314"))
			draw_rect(Rect2(x + 12, y + 20, 6, 4), Color("#F4C95D"))
			draw_rect(Rect2(x + 25, y + 20, 8, 4), Color("#C9D1DC"))
			draw_rect(Rect2(x + 27, y + 21, 4, 2), Color("#F4C95D"))
		"old_radio":
			draw_rect(Rect2(x, y, w, h), Color("#19140E"))
			draw_rect(Rect2(x, y + 29, w, h - 29), Color("#2A1E12"))
			draw_rect(Rect2(x + 7, y + 9, 28, 20), Color("#5C4326"))
			draw_rect(Rect2(x + 9, y + 11, 24, 16), Color("#3D2B17"))
			for gy in range(13, 25, 3):
				draw_rect(Rect2(x + 11, y + gy, 9, 2), Color("#120D08"))
			draw_rect(Rect2(x + 23, y + 12, 8, 6), Color("#F4C95D"))
			draw_rect(Rect2(x + 26, y + 12, 1, 6), Color("#E09F3E"))
			draw_rect(Rect2(x + 23, y + 21, 3, 3), Color("#C9D1DC"))
			draw_rect(Rect2(x + 28, y + 21, 3, 3), Color("#C9D1DC"))
		"broken_clock_anomaly":
			var c_bg := Color("#2B0D12") if intervention == "NONE" else Color("#162620")
			var c_col := Color("#FF3B4E") if intervention == "NONE" else Color("#39D98A")
			draw_rect(Rect2(x, y, w, h), c_bg)
			draw_rect(Rect2(x + 13, y + 3, 16, 34), Color("#3D2B17"))
			draw_rect(Rect2(x + 15, y + 5, 12, 10), c_col)
			draw_rect(Rect2(x + 17, y + 7, 8, 6), Color("#120D08"))
			draw_rect(Rect2(x + 20, y + 8, 2, 3), Color("#F4C95D"))
			draw_rect(Rect2(x + 16, y + 18, 10, 15), Color("#120D08"))
			draw_rect(Rect2(x + 20, y + 19, 2, 9), c_col)
			draw_rect(Rect2(x + 18, y + 27, 6, 4), c_col)
			if intervention == "NONE":
				draw_rect(Rect2(x + 5, y + 14, 10, 2), Color("#FF3B4E"))
				draw_rect(Rect2(x + 27, y + 24, 10, 2), Color("#FF3B4E"))
		"amber_doorway":
			draw_rect(Rect2(x, y, w, h), Color("#1F160C"))
			draw_rect(Rect2(x + 10, y + 4, 22, h - 4), Color("#5C4326"))
			draw_rect(Rect2(x + 12, y + 6, 18, h - 6), Color("#E09F3E"))
			draw_rect(Rect2(x + 15, y + 9, 12, h - 11), Color("#F4C95D"))
			draw_rect(Rect2(x + 17, y + 28, 8, h - 28), Color("#3D2B17"))
		"ferry_deck":
			draw_rect(Rect2(x, y, w, 20), Color("#0B1020"))
			draw_rect(Rect2(x, y + 16, w, 4), Color("#1B2845"))
			draw_rect(Rect2(x, y + 20, w, 6), Color("#070A12"))
			draw_rect(Rect2(x + 12, y + 22, 6, 1), Color("#3E5C76"))
			draw_rect(Rect2(x + 28, y + 24, 8, 1), Color("#3E5C76"))
			draw_rect(Rect2(x, y + 19, w, 2), Color("#3E5C76"))
			for rx in range(x + 4, x + w - 2, 8):
				draw_rect(Rect2(rx, y + 21, 2, 6), Color("#181C24"))
			draw_rect(Rect2(x, y + 26, w, h - 26), Color("#2A313D"))
			draw_rect(Rect2(x, y + 31, w, 1), Color("#1B2845"))
			draw_rect(Rect2(x, y + 36, w, 1), Color("#1B2845"))
			draw_rect(Rect2(x + 5, y + 6, 6, 12), Color("#181C24"))
			draw_rect(Rect2(x + 6, y + 8, 4, 4), Color("#E09F3E"))
			draw_rect(Rect2(x + 7, y + 9, 2, 2), Color("#F4C95D"))
		"fog_pier":
			draw_rect(Rect2(x, y, w, 25), Color("#162033"))
			draw_rect(Rect2(x + 4, y + 14, w - 8, 3), Color("#3E5C76"))
			draw_rect(Rect2(x + 10, y + 19, w - 12, 3), Color("#3E5C76"))
			draw_rect(Rect2(x, y + 25, w, h - 25), Color("#0B1020"))
			draw_rect(Rect2(x, y + 23, 32, 4), Color("#2A313D"))
			draw_rect(Rect2(x, y + 23, 32, 1), Color("#475263"))
			for px in [5, 15, 25]:
				draw_rect(Rect2(x + px, y + 27, 3, h - 27), Color("#181C24"))
			draw_rect(Rect2(x + 8, y + 8, 2, 15), Color("#181C24"))
			draw_rect(Rect2(x + 5, y + 5, 8, 6), Color("#473314"))
			draw_rect(Rect2(x + 7, y + 6, 4, 4), Color("#E09F3E"))
		"ferry_drift_anomaly":
			var fd_bg := Color("#2B0D14") if intervention == "NONE" else Color("#142628")
			var fd_col := Color("#FF3B4E") if intervention == "NONE" else Color("#39D98A")
			draw_rect(Rect2(x, y, w, h), fd_bg)
			draw_rect(Rect2(x + 7, y + 15, 26, 9), Color("#181C24"))
			draw_rect(Rect2(x + 13, y + 10, 14, 5), Color("#2A313D"))
			draw_rect(Rect2(x + 11, y + 17, 3, 2), fd_col)
			draw_rect(Rect2(x + 18, y + 17, 3, 2), fd_col)
			draw_rect(Rect2(x + 25, y + 17, 3, 2), fd_col)
			draw_rect(Rect2(x, y + 24, w, 2), fd_col)
			draw_rect(Rect2(x + 3, y + 29, 14, 2), fd_col)
			draw_rect(Rect2(x + 22, y + 33, 16, 2), fd_col)
			if intervention == "NONE":
				draw_rect(Rect2(x + 4, y + 5, 13, 2), Color("#FF3B4E"))
				draw_rect(Rect2(x + 25, y + 8, 12, 2), Color("#FF4D4D"))
		"switchboard_desk":
			draw_rect(Rect2(x, y, w, h), Color("#140C1C"))
			draw_rect(Rect2(x + 5, y + 4, 32, 24), Color("#301B3F"))
			draw_rect(Rect2(x + 7, y + 6, 28, 20), Color("#1D1328"))
			for gy in [8, 13, 18]:
				for gx in range(9, 32, 5):
					var lamp_col := Color("#D4A5FF") if ((gx + gy) % 2 == 0) else Color("#E09F3E")
					draw_rect(Rect2(x + gx, y + gy, 2, 2), lamp_col)
			draw_rect(Rect2(x, y + 28, w, h - 28), Color("#2A313D"))
			draw_rect(Rect2(x + 12, y + 22, 2, 12), Color("#6B3FA0"))
			draw_rect(Rect2(x + 24, y + 22, 2, 10), Color("#6B3FA0"))
			draw_rect(Rect2(x + 14, y + 32, 10, 2), Color("#6B3FA0"))
		"switchboard_cord_anomaly":
			var sc_bg := Color("#2B0D1C") if intervention == "NONE" else Color("#162628")
			var sc_col := Color("#FF3B4E") if intervention == "NONE" else Color("#39D98A")
			draw_rect(Rect2(x, y, w, h), sc_bg)
			draw_rect(Rect2(x + 6, y + 4, 30, 20), sc_col)
			draw_rect(Rect2(x + 8, y + 6, 26, 16), Color("#12091A"))
			for jx in [11, 18, 25, 30]:
				draw_rect(Rect2(x + jx, y + 8, 2, 2), sc_col)
			draw_rect(Rect2(x + 12, y + 18, 2, 14), sc_col)
			draw_rect(Rect2(x + 14, y + 30, 12, 2), sc_col)
			draw_rect(Rect2(x + 26, y + 18, 2, 14), sc_col)
			if intervention == "NONE":
				draw_rect(Rect2(x + 15, y + 13, 12, 2), Color("#FF3B4E"))
				draw_rect(Rect2(x + 20, y + 10, 2, 8), Color("#D4A5FF"))
		"elevator_door":
			draw_rect(Rect2(x, y, w, h), Color("#1A090D"))
			draw_rect(Rect2(x + 16, y + 2, 10, 4), Color("#4A121C"))
			draw_rect(Rect2(x + 19, y + 3, 4, 2), Color("#FF4D4D"))
			draw_rect(Rect2(x + 8, y + 7, 26, h - 7), Color("#475263"))
			draw_rect(Rect2(x + 10, y + 9, 10, h - 9), Color("#181C24"))
			draw_rect(Rect2(x + 22, y + 9, 10, h - 9), Color("#181C24"))
			draw_rect(Rect2(x + 20, y + 9, 2, h - 9), Color("#0B1020"))
			draw_rect(Rect2(x + 35, y + 19, 3, 6), Color("#2A313D"))
			draw_rect(Rect2(x + 36, y + 21, 1, 2), Color("#E09F3E"))
		"elevator_shaft":
			draw_rect(Rect2(x, y, w, h), Color("#100709"))
			draw_rect(Rect2(x, y, 6, h), Color("#2A313D"))
			draw_rect(Rect2(x + w - 6, y, 6, h), Color("#2A313D"))
			draw_rect(Rect2(x + 8, y, 2, h), Color("#475263"))
			draw_rect(Rect2(x + w - 10, y, 2, h), Color("#475263"))
			draw_rect(Rect2(x + 18, y, 1, 26), Color("#8A95A6"))
			draw_rect(Rect2(x + 23, y, 1, 26), Color("#8A95A6"))
			draw_rect(Rect2(x + 11, y + 25, 20, 14), Color("#4A121C"))
			draw_rect(Rect2(x + 13, y + 27, 16, 10), Color("#181C24"))
			draw_rect(Rect2(x + 19, y + 29, 4, 2), Color("#FF4D4D"))
		"elevator_spark_anomaly":
			var es_bg := Color("#330A12") if intervention == "NONE" else Color("#162624")
			var es_col := Color("#FF3B4E") if intervention == "NONE" else Color("#39D98A")
			draw_rect(Rect2(x, y, w, h), es_bg)
			draw_rect(Rect2(x + 8, y, 2, h), Color("#475263"))
			draw_rect(Rect2(x + w - 10, y, 2, h), Color("#475263"))
			draw_rect(Rect2(x + 19, y, 1, 10), es_col)
			draw_rect(Rect2(x + 22, y, 1, 10), es_col)
			draw_rect(Rect2(x + 11, y + 10, 20, 22), es_col)
			draw_rect(Rect2(x + 13, y + 12, 16, 18), Color("#181C24"))
			if intervention == "NONE":
				draw_rect(Rect2(x + 3, y + 14, 8, 2), Color("#FF3B4E"))
				draw_rect(Rect2(x + 31, y + 20, 8, 2), Color("#F4C95D"))
				draw_rect(Rect2(x + 16, y + 4, 10, 3), Color("#FF4D4D"))
		"open_air_cinema":
			draw_rect(Rect2(x, y, w, h), Color("#1C150A"))
			draw_rect(Rect2(x + 4, y + 3, 1, 1), Color("#8C621F"))
			draw_rect(Rect2(x + 36, y + 5, 1, 1), Color("#8C621F"))
			draw_rect(Rect2(x + 6, y + 5, 30, 18), Color("#473314"))
			draw_rect(Rect2(x + 8, y + 7, 26, 14), Color("#F4C95D"))
			draw_rect(Rect2(x + 13, y + 10, 6, 11), Color("#8C621F"))
			draw_rect(Rect2(x + 22, y + 12, 5, 9), Color("#473314"))
			for cx_pos in [6, 14, 22, 30]:
				draw_rect(Rect2(x + cx_pos, y + 28, 5, 4), Color("#2A1E12"))
				draw_rect(Rect2(x + cx_pos + 1, y + 33, 4, 5), Color("#120D08"))
		"projector_booth":
			draw_rect(Rect2(x, y, w, h), Color("#1C150A"))
			draw_rect(Rect2(x + 6, y + 8, 9, 9), Color("#5C4326"))
			draw_rect(Rect2(x + 9, y + 11, 3, 3), Color("#E09F3E"))
			draw_rect(Rect2(x + 15, y + 9, 8, 8), Color("#5C4326"))
			draw_rect(Rect2(x + 18, y + 12, 2, 2), Color("#E09F3E"))
			draw_rect(Rect2(x + 6, y + 18, 16, 16), Color("#2A313D"))
			draw_rect(Rect2(x + 8, y + 20, 10, 12), Color("#475263"))
			draw_rect(Rect2(x + 22, y + 19, 4, 5), Color("#E09F3E"))
			draw_rect(Rect2(x + 26, y + 16, 8, 11), Color("#8C621F"))
			draw_rect(Rect2(x + 34, y + 12, 8, 19), Color("#F4C95D"))
		"projector_burn_anomaly":
			var pb_bg := Color("#2B0D12") if intervention == "NONE" else Color("#162620")
			var pb_col := Color("#FF3B4E") if intervention == "NONE" else Color("#39D98A")
			draw_rect(Rect2(x, y, w, h), pb_bg)
			draw_rect(Rect2(x + 8, y + 4, 26, 32), pb_col)
			draw_rect(Rect2(x + 11, y + 6, 20, 28), Color("#181C24"))
			for sy in range(6, 34, 6):
				draw_rect(Rect2(x + 9, y + sy, 2, 3), Color("#120D08"))
				draw_rect(Rect2(x + 31, y + sy, 2, 3), Color("#120D08"))
			draw_rect(Rect2(x + 14, y + 11, 14, 18), Color("#F4C95D") if intervention == "NONE" else Color("#39D98A"))
			if intervention == "NONE":
				draw_rect(Rect2(x + 16, y + 14, 10, 10), Color("#FF3B4E"))
				draw_rect(Rect2(x + 5, y + 18, 32, 2), Color("#FF4D4D"))

	# Red parasite scanlines when false_anomaly is active (detuned)
	if active_false_parasite:
		draw_rect(Rect2(x + 2, y + 7, w - 4, 2), Color("#FF3B4E"))
		draw_rect(Rect2(x + 5, y + 21, w - 10, 2), Color("#FF3B4E"))
		draw_rect(Rect2(x + 3, y + 32, w - 8, 2), Color("#4A121C"))

	# Amber fog veil when read head is dirty (masks anomaly vs normal frames)
	if is_head_foggy and intervention == "NONE":
		draw_rect(Rect2(x, y, w, h), Color(0.11, 0.08, 0.04, 0.78))
		var fseed := int(fdata.get("seed", 1))
		for hy in range(2, h - 2, 6):
			var shift := ((hy + fseed * 5) % 9)
			var band_col := Color("#473314") if ((hy / 6) % 2 == 0) else Color("#8C621F")
			draw_rect(Rect2(x + shift, y + hy, w - 10, 2), band_col)
			draw_rect(Rect2(x + ((shift + 13) % 14), y + hy + 3, w - 16, 1), Color("#473314"))

	# Burned tape overlay
	if is_tape_burned:
		draw_rect(Rect2(x, y + 12, w, 16), Color("#2B090E"))
		draw_rect(Rect2(x + 4, y + 18, w - 8, 3), Color("#FF3B4E"))

	# Intervention overlays
	if intervention == "CUT":
		draw_rect(Rect2(x, y + 15, w, 10), Color("#0B1020"))
		for sx in range(x + 2, x + w - 2, 6):
			draw_rect(Rect2(sx, y + 19, 3, 2), Color("#39D98A"))
	elif intervention == "PATCH":
		draw_rect(Rect2(x + 5, y + 15, w - 10, 10), Color("#142923"))
		draw_rect(Rect2(x + 7, y + 17, w - 14, 6), Color("#39D98A"))
		if patch_id == "warm_light":
			draw_rect(Rect2(x + 18, y + 16, 6, 8), Color("#F4C95D"))
		elif patch_id == "silence":
			draw_rect(Rect2(x + 16, y + 19, 10, 2), Color("#D4A5FF"))
		else:
			draw_rect(Rect2(x + 18, y + 15, 6, 10), Color("#E09F3E"))
			draw_rect(Rect2(x + 20, y + 17, 2, 6), Color("#0B1020"))

	if archived:
		draw_rect(Rect2(x + 1, y + 1, 9, 9), Color("#140C1C"))
		draw_rect(Rect2(x + 2, y + 2, 7, 7), Color("#D4A5FF"))
		draw_rect(Rect2(x + 4, y + 4, 3, 3), Color("#140C1C"))
