extends "res://scripts/minigames/base_minigame.gd"

const CRT_RECT := Rect2i(10, 5, 228, 86)
const LOCK_BAR_RECT := Rect2i(10, 96, 228, 14)
const TRACK_RECT := Rect2i(10, 117, 228, 42)
const KNOB_W := 28
const KNOB_H := 32

var _rng := RandomNumberGenerator.new()
var _hold_required: float = 0.8
var _lock_tolerance: float = 0.055

var _target_norm: float = 0.72
var _player_norm: float = 0.18
var _target_base_phase: float = 0.8
var _carrier_phase: float = 0.0
var _carrier_accum: float = 0.0

var _hold_elapsed: float = 0.0
var _was_aligned: bool = false
var _lock_tick_accum: float = 0.0
var _last_tick_norm: float = 0.18

var _dragging: bool = false
var _drag_start_x: float = 0.0
var _drag_start_norm: float = 0.0
var _direct_track_drag: bool = false


func _on_setup(cfg: Dictionary) -> void:
	_rng.randomize()
	_hold_required = maxf(0.2, float(cfg.get("hold_seconds", 0.8)))
	_lock_tolerance = clampf(float(cfg.get("lock_tolerance", 0.055)), 0.025, 0.12)

	_target_base_phase = _rng.randf_range(0.3, 2.4)
	_player_norm = 0.18 if _rng.randf() < 0.5 else 0.82
	if _player_norm < 0.5:
		_target_norm = _rng.randf_range(0.58, 0.86)
	else:
		_target_norm = _rng.randf_range(0.14, 0.42)

	_last_tick_norm = _player_norm
	_hold_elapsed = 0.0
	_was_aligned = false
	_dragging = false


func _on_start() -> void:
	emit_prompt_key("MG_WAVE_HINT", Color("#D4A5FF"))


func _process(delta: float) -> void:
	_carrier_accum += delta
	if _carrier_accum >= 0.045:
		_carrier_accum = 0.0
		_carrier_phase += 0.14

	if not is_finished:
		var diff := absf(_player_norm - _target_norm)
		var active_tol := _lock_tolerance * 1.22 if _was_aligned else _lock_tolerance
		var aligned := (diff <= active_tol)

		if aligned and not _was_aligned:
			AudioManager.haptic_light()
		_was_aligned = aligned

		if aligned:
			_hold_elapsed = minf(_hold_required, _hold_elapsed + delta)
			_lock_tick_accum += delta
			if _lock_tick_accum >= 0.16:
				_lock_tick_accum = 0.0
				AudioManager.play_tape_tick()
				Input.vibrate_handheld(10)

			var pct := clampi(roundi((_hold_elapsed / _hold_required) * 100.0), 0, 100)
			emit_prompt_key("MG_WAVE_LOCKING", Color("#39D98A"), {"pct": str(pct)})

			if _hold_elapsed >= _hold_required:
				AudioManager.play_result_tone(true)
				AudioManager.haptic_light()
				emit_prompt_key("MG_WAVE_LOCKED", Color("#39D98A"))
				complete_minigame(true, 1.0, 0.24)
		else:
			_lock_tick_accum = 0.0
			if _hold_elapsed > 0.0:
				_hold_elapsed = maxf(0.0, _hold_elapsed - delta * 2.0)
				if _hold_elapsed <= 0.001:
					emit_prompt_key("MG_WAVE_SEEKING", Color("#E09F3E"))

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_begin_drag(st.position)
		else:
			_dragging = false
			queue_redraw()
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_update_drag(sd.position)
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_drag(mb.position)
			else:
				_dragging = false
				queue_redraw()
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			_update_drag(mm.position)
			accept_event()


func _begin_drag(pos: Vector2) -> void:
	_dragging = true
	_drag_start_x = pos.x
	_drag_start_norm = _player_norm

	var knob_center_x := _get_knob_center_x()
	var on_track := (pos.y >= float(TRACK_RECT.position.y - 4))
	var near_knob := (absf(pos.x - float(knob_center_x)) <= float(KNOB_W))

	# Tapping directly onto another part of the slider track jumps smoothly to thumb;
	# grabbing the knob or dragging on the CRT screen uses zero-jump relative drag.
	_direct_track_drag = (on_track and not near_knob)
	if _direct_track_drag:
		_set_player_norm(_x_to_norm(pos.x))
	AudioManager.play_btn_click()
	queue_redraw()


func _update_drag(pos: Vector2) -> void:
	if not _dragging or is_finished:
		return
	if _direct_track_drag:
		_set_player_norm(_x_to_norm(pos.x))
	else:
		var usable_w := float(TRACK_RECT.size.x - KNOB_W)
		var delta_norm := (pos.x - _drag_start_x) / maxf(1.0, usable_w)
		_set_player_norm(_drag_start_norm + delta_norm)


func _set_player_norm(val: float) -> void:
	_player_norm = clampf(val, 0.0, 1.0)
	if absf(_player_norm - _last_tick_norm) >= 0.045:
		_last_tick_norm = _player_norm
		AudioManager.play_tape_tick()
	queue_redraw()


func _x_to_norm(px: float) -> float:
	var min_x := float(TRACK_RECT.position.x + int(KNOB_W / 2))
	var max_x := float(TRACK_RECT.position.x + TRACK_RECT.size.x - int(KNOB_W / 2))
	return clampf((px - min_x) / maxf(1.0, max_x - min_x), 0.0, 1.0)


func _get_knob_center_x() -> int:
	var min_x := TRACK_RECT.position.x + int(KNOB_W / 2)
	var span := TRACK_RECT.size.x - KNOB_W
	return min_x + roundi(_player_norm * float(span))


func _eval_wave_offset(nx: float, phase_shift: float, freq_mult: float, amp_px: float) -> int:
	var primary := sin(nx * TAU * 2.15 * freq_mult + phase_shift + _carrier_phase) * amp_px
	var harmonic := sin(nx * TAU * 4.30 * freq_mult + phase_shift * 1.4 - _carrier_phase * 0.5) * (amp_px * 0.26)
	var env := 0.72 + 0.28 * sin(nx * PI)
	return roundi((primary + harmonic) * env)


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	_draw_crt_scope()
	_draw_lock_progress_bar()
	_draw_phase_slider()


func _draw_crt_scope() -> void:
	var sx := CRT_RECT.position.x
	var sy := CRT_RECT.position.y
	var sw := CRT_RECT.size.x
	var sh := CRT_RECT.size.y

	var diff := _player_norm - _target_norm
	var abs_diff := absf(diff)
	var aligned := _was_aligned or (abs_diff <= _lock_tolerance)

	var bezel_col := Color("#39D98A") if aligned else Color("#6B3FA0")
	draw_pixel_box(CRT_RECT, bezel_col, Color("#110B1A"))

	# Phosphor CRT graticule grid
	for gx in range(sx + 16, sx + sw - 4, 20):
		draw_rect(Rect2(gx, sy + 2, 1, sh - 4), Color("#1E152E"))
	for gy in range(sy + 14, sy + sh - 4, 18):
		draw_rect(Rect2(sx + 2, gy, sw - 4, 1), Color("#1E152E"))

	var mid_y := sy + int(sh / 2)
	draw_rect(Rect2(sx + 2, mid_y, sw - 4, 1), Color("#2E2146"))

	var inner_x0 := sx + 4
	var inner_w := sw - 8
	var min_y := sy + 4
	var max_y := sy + sh - 5

	# Target wave (fixed reference)
	var target_col := Color("#39D98A") if aligned else Color("#D4A5FF")
	var prev_ty := -1
	for i in range(inner_w):
		var nx := float(i) / float(maxi(1, inner_w - 1))
		var ty := clampi(mid_y - _eval_wave_offset(nx, _target_base_phase, 1.0, 21.0), min_y, max_y)
		if prev_ty == -1:
			draw_rect(Rect2(inner_x0 + i, ty, 1, 2), target_col)
		else:
			var y0 := mini(prev_ty, ty)
			var y1 := maxi(prev_ty, ty)
			draw_rect(Rect2(inner_x0 + i, y0, 1, maxi(2, y1 - y0 + 1)), target_col)
		prev_ty = ty

	# Player adjustable wave
	var player_col := Color("#FF3B4E")
	if aligned:
		player_col = Color("#39D98A")
	elif abs_diff <= _lock_tolerance * 2.2:
		player_col = Color("#F4C95D")

	var p_phase := _target_base_phase + diff * TAU * 1.15
	var p_freq := 1.0 + diff * 0.30
	var p_amp := 21.0 + diff * 4.5

	var prev_py := -1
	for i in range(inner_w):
		var nx := float(i) / float(maxi(1, inner_w - 1))
		var py := clampi(mid_y - _eval_wave_offset(nx, p_phase, p_freq, p_amp), min_y, max_y)
		if prev_py == -1:
			draw_rect(Rect2(inner_x0 + i, py, 1, 1), player_col)
		else:
			var py0 := mini(prev_py, py)
			var py1 := maxi(prev_py, py)
			draw_rect(Rect2(inner_x0 + i, py0, 1, maxi(1, py1 - py0 + 1)), player_col)
		prev_py = py


func _draw_lock_progress_bar() -> void:
	var rx := LOCK_BAR_RECT.position.x
	var ry := LOCK_BAR_RECT.position.y
	var rw := LOCK_BAR_RECT.size.x
	var rh := LOCK_BAR_RECT.size.y

	var ratio := clampf(_hold_elapsed / maxf(0.001, _hold_required), 0.0, 1.0)
	var border_col := Color("#39D98A") if ratio > 0.01 else Color("#475263")
	draw_pixel_box(LOCK_BAR_RECT, border_col, Color("#12161F"))

	var fill_w := roundi(float(rw - 2) * ratio)
	if fill_w > 0:
		draw_rect(Rect2(rx + 1, ry + 1, fill_w, rh - 2), Color("#39D98A"))
		for sx in range(rx + 6, rx + 1 + fill_w, 8):
			draw_rect(Rect2(sx, ry + 1, 1, rh - 2), Color("#142820"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var pct := clampi(roundi(ratio * 100.0), 0, 100)
		var txt := tr("MG_WAVE_LOCKED") if is_finished else GameState.tr_fmt("MG_WAVE_LOCKING", {"pct": str(pct)})
		var tw := int(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := rx + int((rw - tw) / 2)
		draw_rect(Rect2(tx - 3, ry + 2, tw + 6, rh - 4), Color(0.05, 0.07, 0.12, 0.80))
		var tcol := Color("#39D98A") if ratio >= 0.99 else Color("#E8ECF2")
		draw_string(font, Vector2(tx, ry + 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


func _draw_phase_slider() -> void:
	var tx := TRACK_RECT.position.x
	var ty := TRACK_RECT.position.y
	var tw := TRACK_RECT.size.x
	var th := TRACK_RECT.size.y

	draw_pixel_box(TRACK_RECT, Color("#475263"), Color("#141822"))

	# Center horizontal slider slot & analog scale ticks
	var rail_y := ty + int(th / 2)
	draw_rect(Rect2(tx + 10, rail_y - 2, tw - 20, 4), Color("#0B1020"))
	draw_rect(Rect2(tx + 10, rail_y - 2, tw - 20, 1), Color("#2A313D"))

	for sx in range(tx + 14, tx + tw - 12, 12):
		draw_rect(Rect2(sx, ty + 5, 1, 4), Color("#475263"))
		draw_rect(Rect2(sx, ty + th - 9, 1, 4), Color("#475263"))

	# Tactile thumb fader knob (28x32 px >= 28x28 px)
	var kx := _get_knob_center_x() - int(KNOB_W / 2)
	var ky := ty + int((th - KNOB_H) / 2)
	var knob_border := Color("#39D98A") if _was_aligned else (Color("#E09F3E") if _dragging else Color("#C9D1DC"))
	var knob_fill := Color("#2A313D") if not _dragging else Color("#343D4C")

	draw_rect(Rect2(kx + 1, ky + 1, KNOB_W, KNOB_H), Color("#070A10"))
	draw_pixel_box(Rect2i(kx, ky, KNOB_W, KNOB_H), knob_border, knob_fill)

	# Grip ridges + center phosphor indicator stripe on fader cap
	for gx in [kx + 7, kx + KNOB_W - 8]:
		draw_rect(Rect2(gx, ky + 6, 1, KNOB_H - 12), Color("#475263"))
	var center_col := Color("#39D98A") if _was_aligned else Color("#D4A5FF")
	draw_rect(Rect2(kx + int(KNOB_W / 2) - 1, ky + 4, 2, KNOB_H - 8), center_col)
