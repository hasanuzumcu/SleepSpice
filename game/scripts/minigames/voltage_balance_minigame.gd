extends "res://scripts/minigames/base_minigame.gd"

const METER_RECT := Rect2i(12, 4, 224, 34)
const CONFIRM_RECT := Rect2i(14, 129, 220, 32)
const SWITCH_COUNT := 5
const SWITCH_W := 40
const SWITCH_H := 78
const SWITCH_Y := 44
const SWITCH_X0 := 14
const SWITCH_STRIDE := 45

const POS_POOL: Array[int] = [2, 3, 4, 5, 6, 7, 8]
const NEG_POOL: Array[int] = [-1, -2, -3]

var _rng := RandomNumberGenerator.new()
var _auto_lock_sec: float = 0.5
var _switch_values: Array[int] = []
var _switch_on: Array[bool] = []
var _optimal_mask: Array[bool] = []
var _target_voltage: int = 0
var _current_voltage: int = 0

var _lock_elapsed: float = 0.0
var _last_lock_pct: int = -1
var _tick_accum: float = 0.0
var _wrong_confirms: int = 0
var _mismatch_flash: float = 0.0
var _confirm_pressed: bool = false
var _pulse_accum: float = 0.0


func _on_setup(cfg: Dictionary) -> void:
	_rng.randomize()
	_auto_lock_sec = maxf(0.15, float(cfg.get("auto_lock_sec", 0.5)))

	var diff_lvl := 0
	if cfg.has("difficulty_level"):
		diff_lvl = int(cfg.get("difficulty_level", 0))
	elif GameState != null:
		diff_lvl = GameState.get_night_difficulty_level()

	_generate_puzzle(diff_lvl)

	_lock_elapsed = 0.0
	_last_lock_pct = -1
	_tick_accum = 0.0
	_wrong_confirms = 0
	_mismatch_flash = 0.0
	_confirm_pressed = false
	_pulse_accum = 0.0


func _on_start() -> void:
	emit_prompt_key("MG_VOLT_HINT", Color("#E09F3E"))
	queue_redraw()


func _on_cancel() -> void:
	_confirm_pressed = false


func _generate_puzzle(diff_lvl: int) -> void:
	var pos_pool := POS_POOL.duplicate()
	var neg_pool := NEG_POOL.duplicate()
	_shuffle_int_array(pos_pool)
	_shuffle_int_array(neg_pool)

	var pos_count := 3 if diff_lvl >= 2 else 4
	var neg_count := SWITCH_COUNT - pos_count

	_switch_values.clear()
	for i in range(pos_count):
		_switch_values.append(int(pos_pool[i]))
	for j in range(neg_count):
		_switch_values.append(int(neg_pool[j]))
	_shuffle_int_array(_switch_values)

	# Collect all subsets of size 2..4 whose sum > 0
	var candidates: Array[Array] = []
	for mask in range(1, 32):
		var popcount := 0
		var mask_sum := 0
		var bits: Array[bool] = []
		for i in range(SWITCH_COUNT):
			var on := ((mask >> i) & 1) == 1
			bits.append(on)
			if on:
				popcount += 1
				mask_sum += _switch_values[i]
		if popcount >= 2 and popcount <= 4 and mask_sum > 0:
			candidates.append(bits)

	if candidates.is_empty():
		_optimal_mask = [true, true, false, false, false]
	else:
		_optimal_mask = candidates[_rng.randi_range(0, candidates.size() - 1)]

	_target_voltage = 0
	for i in range(SWITCH_COUNT):
		if bool(_optimal_mask[i]):
			_target_voltage += _switch_values[i]

	_switch_on = [false, false, false, false, false]
	if diff_lvl >= 1:
		var distractors: Array[int] = []
		var fallback_distractors: Array[int] = []
		for i in range(SWITCH_COUNT):
			if _switch_values[i] != _target_voltage:
				fallback_distractors.append(i)
				if not bool(_optimal_mask[i]):
					distractors.append(i)
		var pool: Array[int] = distractors if not distractors.is_empty() else fallback_distractors
		if not pool.is_empty():
			var chosen := pool[_rng.randi_range(0, pool.size() - 1)]
			_switch_on[chosen] = true

	_recompute_voltage()


func _shuffle_int_array(arr: Array[int]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _recompute_voltage() -> void:
	var total := 0
	for i in range(SWITCH_COUNT):
		if _switch_on[i]:
			total += _switch_values[i]
	_current_voltage = total


func _switch_rect(idx: int) -> Rect2i:
	return Rect2i(SWITCH_X0 + idx * SWITCH_STRIDE, SWITCH_Y, SWITCH_W, SWITCH_H)


func _process(delta: float) -> void:
	_pulse_accum += delta
	if _mismatch_flash > 0.0:
		_mismatch_flash = maxf(0.0, _mismatch_flash - delta)

	if not is_finished:
		if _current_voltage == _target_voltage:
			_lock_elapsed = minf(_auto_lock_sec, _lock_elapsed + delta)
			_tick_accum += delta
			if _tick_accum >= 0.16:
				_tick_accum = 0.0
				AudioManager.play_tape_tick()
				Input.vibrate_handheld(10)

			var pct := clampi(roundi((_lock_elapsed / maxf(0.001, _auto_lock_sec)) * 100.0), 0, 100)
			if pct != _last_lock_pct:
				_last_lock_pct = pct
				emit_prompt_key("MG_VOLT_LOCKING", Color("#39D98A"), {"pct": str(pct)})

			if _lock_elapsed >= _auto_lock_sec:
				_complete_win()
		else:
			_lock_elapsed = 0.0
			_last_lock_pct = -1
			_tick_accum = 0.0

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_on_pointer_down(st.position)
		else:
			_on_pointer_up(st.position)
		accept_event()
	elif event is InputEventScreenDrag:
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_pointer_down(mb.position)
			else:
				_on_pointer_up(mb.position)
			accept_event()
	elif event is InputEventMouseMotion:
		if _confirm_pressed:
			var mm := event as InputEventMouseMotion
			var inside_confirm := Rect2(CONFIRM_RECT).has_point(mm.position)
			if not inside_confirm:
				_confirm_pressed = false
				queue_redraw()
			accept_event()


func _on_pointer_down(pos: Vector2) -> void:
	for i in range(SWITCH_COUNT):
		if Rect2(_switch_rect(i)).has_point(pos):
			_toggle_switch(i)
			return

	if Rect2(CONFIRM_RECT).has_point(pos):
		_confirm_pressed = true
		queue_redraw()


func _on_pointer_up(pos: Vector2) -> void:
	if not _confirm_pressed:
		return
	_confirm_pressed = false
	if Rect2(CONFIRM_RECT).has_point(pos):
		_on_confirm_pressed()
	queue_redraw()


func _toggle_switch(idx: int) -> void:
	if is_finished:
		return
	var was_balanced := (_current_voltage == _target_voltage)
	_switch_on[idx] = not _switch_on[idx]
	_recompute_voltage()
	_lock_elapsed = 0.0
	_last_lock_pct = -1
	_tick_accum = 0.0

	AudioManager.play_btn_click()
	AudioManager.play_tape_tick()
	AudioManager.haptic_light()

	if was_balanced and _current_voltage != _target_voltage:
		emit_prompt_key("MG_VOLT_HINT", Color("#E09F3E"))
	queue_redraw()


func _on_confirm_pressed() -> void:
	if is_finished:
		return
	if _current_voltage == _target_voltage:
		_complete_win()
	else:
		_wrong_confirms += 1
		_mismatch_flash = 0.30
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		report_mistake()
		emit_prompt_key("MG_VOLT_MISMATCH", Color("#FF3B4E"))
		queue_redraw()


func _complete_win() -> void:
	if is_finished:
		return
	AudioManager.play_result_tone(true)
	AudioManager.haptic_light()
	emit_prompt_key("MG_VOLT_DONE", Color("#39D98A"))
	var score := clampf(1.0 - float(_wrong_confirms) * 0.18, 0.45, 1.0)
	queue_redraw()
	complete_minigame(true, score, 0.26)


func _format_voltage(val: int) -> String:
	if val > 0:
		return GameState.tr_fmt("MG_VOLT_VAL_POS", {"v": str(val)})
	if val < 0:
		return GameState.tr_fmt("MG_VOLT_VAL_NEG", {"v": str(absi(val))})
	return tr("MG_VOLT_VAL_ZERO")


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	var balanced := (_current_voltage == _target_voltage)
	_draw_top_meter(balanced)
	_draw_switches(balanced)
	_draw_confirm_button(balanced)


func _draw_top_meter(balanced: bool) -> void:
	var mx := METER_RECT.position.x
	var my := METER_RECT.position.y
	var mw := METER_RECT.size.x

	var border_col := Color("#475263")
	if _mismatch_flash > 0.0:
		border_col = Color("#FF3B4E")
	elif balanced or is_finished:
		border_col = Color("#39D98A")
	draw_pixel_box(METER_RECT, border_col, Color("#111621"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var readout := GameState.tr_fmt("MG_VOLT_READOUT", {
			"target": _format_voltage(_target_voltage),
			"cur": _format_voltage(_current_voltage)
		})
		var tw := int(font.get_string_size(readout, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := mx + int((mw - tw) / 2)
		var txt_col := Color("#39D98A") if (balanced or is_finished) else (Color("#FF3B4E") if _mismatch_flash > 0.0 else Color("#E8ECF2"))
		draw_string(font, Vector2(tx, my + 11), readout, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)

	# Voltage bar (range from min_possible to max_possible)
	var min_v := -4
	var max_v := 12
	for sv in _switch_values:
		if sv < 0:
			min_v += sv
		else:
			max_v += sv
	min_v = mini(min_v, mini(_current_voltage, _target_voltage) - 2)
	max_v = maxi(max_v, maxi(_current_voltage, _target_voltage) + 2)
	var span := maxi(1, max_v - min_v)

	var bar_x := mx + 8
	var bar_y := my + 15
	var bar_w := mw - 16
	var bar_h := 9
	draw_pixel_box(Rect2i(bar_x, bar_y, bar_w, bar_h), Color("#2A313D"), Color("#0B1020"))

	var inner_x := bar_x + 1
	var inner_w := bar_w - 2
	var zero_x := inner_x + clampi(roundi(float(0 - min_v) / float(span) * float(inner_w - 1)), 0, inner_w - 1)
	var cur_x := inner_x + clampi(roundi(float(_current_voltage - min_v) / float(span) * float(inner_w - 1)), 0, inner_w - 1)
	var tgt_x := inner_x + clampi(roundi(float(_target_voltage - min_v) / float(span) * float(inner_w - 1)), 0, inner_w - 1)

	# Fill from 0V to current voltage
	var fill_x0 := mini(zero_x, cur_x)
	var fill_x1 := maxi(zero_x, cur_x)
	var fill_w := maxi(2, fill_x1 - fill_x0 + 1)
	var bar_col := Color("#39D98A") if (balanced or is_finished) else (
		Color("#FF3B4E") if (_current_voltage < 0 or _mismatch_flash > 0.0) else Color("#F4C95D")
	)
	draw_rect(Rect2(fill_x0, bar_y + 2, fill_w, bar_h - 4), bar_col)

	# Zero reference tick
	draw_rect(Rect2(zero_x, bar_y + 1, 1, bar_h - 2), Color("#8A95A6"))

	# Target voltage marker bracket
	var tgt_col := Color("#39D98A") if (balanced or is_finished) else Color("#E8ECF2")
	draw_rect(Rect2(tgt_x - 1, bar_y - 1, 3, 2), tgt_col)
	draw_rect(Rect2(tgt_x, bar_y + 1, 1, bar_h - 2), tgt_col)
	draw_rect(Rect2(tgt_x - 1, bar_y + bar_h - 1, 3, 2), tgt_col)

	# Auto-lock 0.5s progress strip
	var lock_x := mx + 8
	var lock_y := my + 27
	var lock_w := mw - 16
	var lock_h := 4
	draw_rect(Rect2(lock_x, lock_y, lock_w, lock_h), Color("#181C24"))
	var ratio := 1.0 if is_finished else clampf(_lock_elapsed / maxf(0.001, _auto_lock_sec), 0.0, 1.0)
	var lock_fill := roundi(float(lock_w) * ratio)
	if lock_fill > 0:
		draw_rect(Rect2(lock_x, lock_y, lock_fill, lock_h), Color("#39D98A"))


func _draw_switches(balanced: bool) -> void:
	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size

	for i in range(SWITCH_COUNT):
		var r := _switch_rect(i)
		var sx := r.position.x
		var sy := r.position.y
		var sw := r.size.x
		var sh := r.size.y
		var val := _switch_values[i]
		var is_on := _switch_on[i]
		var is_pos := (val > 0)

		# Drop shadow
		draw_rect(Rect2(sx + 1, sy + 1, sw, sh), Color("#060910"))

		var border_col := Color("#2A313D")
		var fill_col := Color("#12161F")
		if is_on:
			if balanced or is_finished:
				border_col = Color("#39D98A")
				fill_col = Color("#142820")
			elif is_pos:
				border_col = Color("#F4C95D")
				fill_col = Color("#241F14")
			else:
				border_col = Color("#FF4D4D")
				fill_col = Color("#2D1218")

		draw_pixel_box(r, border_col, fill_col)

		# Power trace wire connecting switch bottom toward confirm bar
		var wire_col := border_col if is_on else Color("#2A313D")
		draw_rect(Rect2(sx + int(sw / 2) - 1, sy + sh, 2, 5), wire_col)

		# Top LED indicator
		var led_x := sx + int(sw / 2) - 4
		var led_y := sy + 5
		var led_col := border_col if is_on else Color("#2A313D")
		draw_pixel_box(Rect2i(led_x, led_y, 8, 6), led_col, Color("#0B1020"))
		if is_on:
			draw_rect(Rect2(led_x + 2, led_y + 2, 4, 2), led_col)

		# Recessed toggle channel
		var slot_x := sx + 11
		var slot_y := sy + 15
		var slot_w := sw - 22
		var slot_h := 40
		draw_pixel_box(Rect2i(slot_x, slot_y, slot_w, slot_h), Color("#2A313D"), Color("#0B1020"))

		# Tactile rocker handle (up when ON, down when OFF)
		var knob_x := sx + 7
		var knob_w := sw - 14
		var knob_h := 16
		var knob_y := (slot_y + 2) if is_on else (slot_y + slot_h - knob_h - 2)
		var knob_border := Color("#E8ECF2") if is_on else Color("#475263")
		var knob_fill := Color("#2A313D") if is_on else Color("#1D2330")
		draw_pixel_box(Rect2i(knob_x, knob_y, knob_w, knob_h), knob_border, knob_fill)
		draw_rect(Rect2(knob_x + 2, knob_y + 2, knob_w - 4, 2), Color("#C9D1DC") if is_on else Color("#475263"))
		draw_rect(Rect2(knob_x + 5, knob_y + 7, knob_w - 10, 2), border_col if is_on else Color("#475263"))
		draw_rect(Rect2(knob_x + 5, knob_y + 11, knob_w - 10, 1), Color("#0B1020"))

		# Voltage value badge at bottom of switch
		draw_pixel_box(Rect2i(sx + 4, sy + 59, sw - 8, 14), Color("#2A313D"), Color("#0B1020"))
		if font != null:
			var vtxt := _format_voltage(val)
			var tw := int(font.get_string_size(vtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
			var tx := sx + int((sw - tw) / 2)
			var vcol := Color("#39D98A") if (is_on and balanced) else (
				Color("#F4C95D") if is_pos else Color("#FF4D4D")
			)
			if not is_on:
				vcol = vcol.darkened(0.20)
			draw_string(font, Vector2(tx, sy + 69), vtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, vcol)


func _draw_confirm_button(balanced: bool) -> void:
	var bx := CONFIRM_RECT.position.x
	var by := CONFIRM_RECT.position.y + (1 if _confirm_pressed else 0)
	var bw := CONFIRM_RECT.size.x
	var bh := CONFIRM_RECT.size.y

	draw_rect(Rect2(bx + 1, CONFIRM_RECT.position.y + 2, bw, bh), Color("#060910"))

	var border_col := Color("#E09F3E")
	var fill_col := Color("#161D28")
	var txt_col := Color("#E8ECF2")

	if _mismatch_flash > 0.0:
		border_col = Color("#FF3B4E")
		fill_col = Color("#351018")
		txt_col = Color("#FF3B4E")
	elif balanced or is_finished:
		var pulse := (fmod(_pulse_accum, 0.36) < 0.18)
		border_col = Color("#39D98A")
		fill_col = Color("#1A3A2B") if (pulse or _confirm_pressed) else Color("#142820")
		txt_col = Color("#39D98A")
	elif _confirm_pressed:
		border_col = Color("#F4C95D")
		fill_col = Color("#24201A")
		txt_col = Color("#F4C95D")

	draw_pixel_box(Rect2i(bx, by, bw, bh), border_col, fill_col)
	if not _confirm_pressed:
		draw_rect(Rect2(bx + 2, by + 2, bw - 4, 1), border_col.darkened(0.4))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var caption := tr("MG_VOLT_CONFIRM_BTN")
		var tw := int(font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var ascent := int(font.get_ascent(fsize))
		var tx := bx + int((bw - tw) / 2)
		var ty := by + int((bh + ascent) / 2) - 1
		draw_string(font, Vector2(tx, ty), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)
