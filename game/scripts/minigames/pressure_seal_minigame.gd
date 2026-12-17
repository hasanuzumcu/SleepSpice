extends "res://scripts/minigames/base_minigame.gd"

const PROGRESS_RECT := Rect2i(16, 6, 216, 12)
const CLAMP_RECT := Rect2i(16, 24, 98, 86)
const GAUGE_RECT := Rect2i(122, 24, 110, 86)
const HOLD_RECT := Rect2i(16, 118, 216, 42)

const PROMPT_HINT := 0
const PROMPT_IN_ZONE := 1
const PROMPT_TOO_HIGH := 2
const PROMPT_TOO_LOW := 3
const PROMPT_DONE := 4

var _seal_required: float = 2.5
var _zone_min: float = 0.46
var _zone_max: float = 0.74

var _pressure: float = 0.0
var _velocity: float = 0.0
var _seal_elapsed: float = 0.0
var _time: float = 0.0
var _tick_accum: float = 0.0
var _is_holding: bool = false

var _prompt_mode: int = PROMPT_HINT
var _last_pct: int = -1


func _on_setup(cfg: Dictionary) -> void:
	_seal_required = maxf(0.5, float(cfg.get("seal_seconds", 2.5)))
	_zone_min = clampf(float(cfg.get("zone_min", 0.46)), 0.15, 0.75)
	_zone_max = clampf(float(cfg.get("zone_max", 0.74)), _zone_min + 0.12, 0.92)

	_pressure = 0.0
	_velocity = 0.0
	_seal_elapsed = 0.0
	_time = 0.0
	_tick_accum = 0.0
	_is_holding = false
	_prompt_mode = PROMPT_HINT
	_last_pct = -1


func _on_start() -> void:
	emit_prompt_key("MG_SEAL_HINT", Color("#E09F3E"))
	queue_redraw()


func _on_cancel() -> void:
	_is_holding = false


func _process(delta: float) -> void:
	if not is_finished:
		_time += delta
		var target_vel := 0.68 if _is_holding else -0.56
		_velocity = move_toward(_velocity, target_vel, 3.6 * delta)
		var tremor := (sin(_time * 18.0) * 0.042 + cos(_time * 31.0) * 0.028) * (
			1.0 if (_is_holding or _pressure > 0.12) else 0.15
		)
		_pressure = clampf(_pressure + (_velocity + tremor) * delta, 0.0, 1.0)
		if _pressure <= 0.0 and _velocity < 0.0:
			_velocity = 0.0
		elif _pressure >= 1.0 and _velocity > 0.0:
			_velocity = 0.0

		var in_zone := (_pressure >= _zone_min and _pressure <= _zone_max)
		if in_zone:
			_seal_elapsed = minf(_seal_required, _seal_elapsed + delta)
			_tick_accum += delta
			if _tick_accum >= 0.18:
				_tick_accum = 0.0
				AudioManager.play_tape_tick()
				Input.vibrate_handheld(10)

			var pct := clampi(roundi((_seal_elapsed / _seal_required) * 100.0), 0, 100)
			if _prompt_mode != PROMPT_IN_ZONE or pct != _last_pct:
				_prompt_mode = PROMPT_IN_ZONE
				_last_pct = pct
				emit_prompt_key("MG_SEAL_PROGRESS", Color("#39D98A"), {"pct": str(pct)})

			if _seal_elapsed >= _seal_required:
				_prompt_mode = PROMPT_DONE
				AudioManager.play_result_tone(true)
				AudioManager.haptic_light()
				emit_prompt_key("MG_SEAL_DONE", Color("#39D98A"))
				complete_minigame(true, 1.0, 0.26)
		else:
			_tick_accum = 0.0
			if _pressure > _zone_max:
				if _prompt_mode != PROMPT_TOO_HIGH:
					_prompt_mode = PROMPT_TOO_HIGH
					emit_prompt_key("MG_SEAL_TOO_HIGH", Color("#E09F3E"))
			elif _seal_elapsed > 0.05:
				if _prompt_mode != PROMPT_TOO_LOW:
					_prompt_mode = PROMPT_TOO_LOW
					emit_prompt_key("MG_SEAL_TOO_LOW", Color("#8A95A6"))

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_set_holding(st.pressed)
		accept_event()
	elif event is InputEventScreenDrag:
		if _is_holding:
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_set_holding(mb.pressed)
			accept_event()
	elif event is InputEventMouseMotion:
		if _is_holding:
			accept_event()


func _set_holding(active: bool) -> void:
	if active == _is_holding:
		return
	_is_holding = active
	if _is_holding:
		AudioManager.play_btn_click()
		AudioManager.haptic_light()
	queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	var in_zone := (_pressure >= _zone_min and _pressure <= _zone_max)
	var too_high := (_pressure > _zone_max)

	_draw_progress_bar(in_zone, too_high)
	_draw_thermal_clamp(in_zone, too_high)
	_draw_barometer_gauge(in_zone, too_high)
	_draw_hold_pedal(in_zone, too_high)


func _draw_progress_bar(in_zone: bool, too_high: bool) -> void:
	var rx := PROGRESS_RECT.position.x
	var ry := PROGRESS_RECT.position.y
	var rw := PROGRESS_RECT.size.x
	var rh := PROGRESS_RECT.size.y

	var ratio := clampf(_seal_elapsed / maxf(0.001, _seal_required), 0.0, 1.0)
	var border_col := Color("#475263")
	if is_finished or in_zone:
		border_col = Color("#39D98A")
	elif too_high:
		border_col = Color("#E09F3E")

	draw_pixel_box(PROGRESS_RECT, border_col, Color("#12161F"))

	var fill_w := roundi(float(rw - 2) * ratio)
	if fill_w > 0:
		var fill_col := Color("#39D98A") if (in_zone or is_finished) else Color("#2B8F64")
		draw_rect(Rect2(rx + 1, ry + 1, fill_w, rh - 2), fill_col)
		for sx in range(rx + 7, rx + 1 + fill_w, 8):
			draw_rect(Rect2(sx, ry + 1, 1, rh - 2), Color("#142820"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var pct := clampi(roundi(ratio * 100.0), 0, 100)
		var txt := tr("MG_SEAL_DONE") if is_finished else GameState.tr_fmt("MG_SEAL_PROGRESS", {"pct": str(pct)})
		var tw := int(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := rx + int((rw - tw) / 2)
		draw_rect(Rect2(tx - 3, ry + 1, tw + 6, rh - 2), Color(0.043, 0.063, 0.125, 0.82))
		var tcol := Color("#39D98A") if (is_finished or in_zone) else Color("#E8ECF2")
		draw_string(font, Vector2(tx, ry + 9), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


func _draw_thermal_clamp(in_zone: bool, too_high: bool) -> void:
	var cx := CLAMP_RECT.position.x
	var cy := CLAMP_RECT.position.y
	var cw := CLAMP_RECT.size.x
	var ch := CLAMP_RECT.size.y

	var frame_col := Color("#2A313D")
	if in_zone:
		frame_col = Color("#39D98A")
	elif too_high:
		frame_col = Color("#FF3B4E")
	draw_pixel_box(CLAMP_RECT, frame_col, Color("#111621"))

	# Lower steel anvil bed
	var bed_y := cy + 64
	draw_rect(Rect2(cx + 4, bed_y, cw - 8, ch - 66), Color("#1D2430"))
	draw_rect(Rect2(cx + 4, bed_y, cw - 8, 2), Color("#475263"))

	# Magnetic tape strip resting on anvil bed
	var tape_x := cx + 8
	var tape_y := bed_y - 12
	var tape_w := cw - 16
	var tape_h := 12
	draw_rect(Rect2(tape_x, tape_y, tape_w, tape_h), Color("#38271D"))
	draw_rect(Rect2(tape_x, tape_y, tape_w, 2), Color("#593F2E"))
	draw_rect(Rect2(tape_x, tape_y + tape_h - 2, tape_w, 2), Color("#221711"))
	draw_rect(Rect2(tape_x + 2, tape_y + 4, tape_w - 4, 4), Color("#1D1614"))
	for px in range(tape_x + 4, tape_x + tape_w - 4, 10):
		draw_rect(Rect2(px, tape_y + 2, 4, 1), Color("#11151D"))
		draw_rect(Rect2(px, tape_y + tape_h - 3, 4, 1), Color("#11151D"))

	# Center splice seam on the tape
	var seam_x := cx + int(cw / 2) - 1
	var seam_col := Color("#39D98A") if in_zone else Color("#8A95A6")
	draw_rect(Rect2(seam_x, tape_y + 1, 2, tape_h - 2), seam_col)

	# Upper fixed hydraulic cylinder mount
	draw_rect(Rect2(cx + 22, cy + 3, cw - 44, 6), Color("#2A313D"))
	draw_rect(Rect2(cx + 26, cy + 4, cw - 52, 4), Color("#475263"))

	# Movable thermal clamp head (travels 0..22 px downward with pressure)
	var travel := roundi(_pressure * 22.0)
	var head_x := cx + 21
	var head_y := cy + 10 + travel
	var head_w := cw - 42
	var head_h := 20

	# Twin vertical guide rods
	var rod_h := maxi(2, head_y - (cy + 8))
	draw_rect(Rect2(cx + 30, cy + 8, 4, rod_h), Color("#475263"))
	draw_rect(Rect2(cx + cw - 34, cy + 8, 4, rod_h), Color("#475263"))
	draw_rect(Rect2(cx + 31, cy + 8, 1, rod_h), Color("#8A95A6"))
	draw_rect(Rect2(cx + cw - 33, cy + 8, 1, rod_h), Color("#8A95A6"))

	# Clamp body
	var head_border := Color("#C9D1DC") if _is_holding else Color("#475263")
	draw_pixel_box(Rect2i(head_x, head_y, head_w, head_h), head_border, Color("#222A38"))
	draw_rect(Rect2(head_x + 4, head_y + 3, head_w - 8, 3), Color("#141923"))

	# Heating element strip on bottom of clamp head
	var pulse_on := (fmod(_time, 0.24) < 0.12)
	var heat_col := Color("#475263")
	if in_zone:
		heat_col = Color("#39D98A") if pulse_on else Color("#F4C95D")
	elif too_high:
		heat_col = Color("#FF3B4E") if pulse_on else Color("#E09F3E")
	elif _is_holding:
		heat_col = Color("#E09F3E")

	draw_rect(Rect2(head_x + 4, head_y + head_h - 4, head_w - 8, 3), heat_col)

	# Green/amber thermal seal glow on tape seam when in_zone (or finished)
	if in_zone or is_finished:
		var glow_primary := Color("#39D98A") if pulse_on else Color("#E09F3E")
		var glow_secondary := Color("#F4C95D") if pulse_on else Color("#39D98A")
		draw_rect(Rect2(head_x + 2, tape_y - 2, head_w - 4, 2), glow_primary)
		draw_rect(Rect2(seam_x - 10, tape_y, 22, 2), glow_secondary)
		draw_rect(Rect2(seam_x - 6, tape_y + 2, 14, 8), Color(0.224, 0.851, 0.541, 0.45))
		draw_rect(Rect2(seam_x - 14, tape_y - 3, 4, 2), glow_secondary)
		draw_rect(Rect2(seam_x + 12, tape_y - 3, 4, 2), glow_secondary)
	elif too_high:
		var warn_col := Color("#FF3B4E") if pulse_on else Color("#E09F3E")
		draw_rect(Rect2(head_x + 2, tape_y - 1, head_w - 4, 1), warn_col)


func _draw_barometer_gauge(in_zone: bool, too_high: bool) -> void:
	var gx := GAUGE_RECT.position.x
	var gy := GAUGE_RECT.position.y
	var gw := GAUGE_RECT.size.x
	var gh := GAUGE_RECT.size.y

	var frame_col := Color("#2A313D")
	if in_zone:
		frame_col = Color("#39D98A")
	elif too_high:
		frame_col = Color("#FF3B4E")
	draw_pixel_box(GAUGE_RECT, frame_col, Color("#111621"))

	var bar_x := gx + 20
	var bar_y := gy + 8
	var bar_w := 24
	var bar_h := gh - 16
	var y_bottom := bar_y + bar_h

	var y_zone_min := bar_y + bar_h - roundi(_zone_min * float(bar_h))
	var y_zone_max := bar_y + bar_h - roundi(_zone_max * float(bar_h))

	# Outer recessed column border
	draw_pixel_box(Rect2i(bar_x - 1, bar_y - 1, bar_w + 2, bar_h + 2), Color("#475263"), Color("#0B1020"))

	# Red high band (top)
	var high_h := maxi(0, y_zone_max - bar_y)
	if high_h > 0:
		draw_rect(Rect2(bar_x, bar_y, bar_w, high_h), Color("#351018"))
		draw_rect(Rect2(bar_x, bar_y, 2, high_h), Color("#FF3B4E"))

	# Green target band (_zone_min .. _zone_max)
	var target_h := maxi(1, y_zone_min - y_zone_max)
	var zone_fill := Color("#1E4635") if in_zone else Color("#142C22")
	draw_rect(Rect2(bar_x, y_zone_max, bar_w, target_h), zone_fill)
	draw_rect(Rect2(bar_x, y_zone_max, 2, target_h), Color("#39D98A"))
	draw_rect(Rect2(bar_x + bar_w - 2, y_zone_max, 2, target_h), Color("#39D98A"))
	draw_rect(Rect2(bar_x, y_zone_max, bar_w, 1), Color("#39D98A"))
	draw_rect(Rect2(bar_x, y_zone_min - 1, bar_w, 1), Color("#39D98A"))

	# Low zone (bottom)
	var low_h := maxi(0, y_bottom - y_zone_min)
	if low_h > 0:
		draw_rect(Rect2(bar_x, y_zone_min, bar_w, low_h), Color("#141923"))
		draw_rect(Rect2(bar_x, y_zone_min, 2, low_h), Color("#475263"))

	# Pressure fill inside column
	var fill_h := roundi(_pressure * float(bar_h))
	if fill_h > 0:
		var mercury_col := Color("#8A95A6")
		if in_zone:
			mercury_col = Color("#39D98A")
		elif too_high:
			mercury_col = Color("#FF3B4E")
		elif _is_holding:
			mercury_col = Color("#E09F3E")
		draw_rect(Rect2(bar_x + 7, y_bottom - fill_h, bar_w - 14, fill_h), mercury_col)

	# Left scale tick marks
	for step_i in range(0, 11):
		var ty := bar_y + roundi(float(step_i) * float(bar_h) / 10.0)
		var tick_w := 6 if (step_i % 5 == 0) else 3
		draw_rect(Rect2(bar_x - 2 - tick_w, ty, tick_w, 1), Color("#475263"))

	# Trembling pixel needle + mechanical pivot arm on the right
	var needle_y := clampi(y_bottom - roundi(_pressure * float(bar_h)), bar_y, y_bottom - 1)
	var needle_col := Color("#E8ECF2")
	if in_zone:
		needle_col = Color("#39D98A")
	elif too_high:
		needle_col = Color("#FF3B4E")
	elif _is_holding:
		needle_col = Color("#E09F3E")

	var pivot := Vector2i(gx + gw - 16, gy + int(gh / 2))
	var tip := Vector2i(bar_x + bar_w + 5, needle_y)
	draw_pixel_cable(pivot, tip, Color("#0B1020"), 4)
	draw_pixel_cable(pivot, tip, needle_col, 2)

	# Pivot hub
	draw_pixel_box(Rect2i(pivot.x - 4, pivot.y - 4, 8, 8), Color("#8A95A6"), Color("#1E2634"))
	draw_rect(Rect2(pivot.x - 1, pivot.y - 1, 2, 2), needle_col)

	# Horizontal pixel pointer across barometer column
	draw_rect(Rect2(bar_x - 2, needle_y - 1, bar_w + 7, 2), needle_col)
	draw_rect(Rect2(bar_x + bar_w + 3, needle_y - 2, 2, 4), needle_col)


func _draw_hold_pedal(in_zone: bool, too_high: bool) -> void:
	var px := HOLD_RECT.position.x
	var py := HOLD_RECT.position.y + (1 if _is_holding else 0)
	var pw := HOLD_RECT.size.x
	var ph := HOLD_RECT.size.y

	# Drop shadow beneath pedal
	draw_rect(Rect2(px + 1, HOLD_RECT.position.y + 2, pw, HOLD_RECT.size.y), Color("#060910"))

	var border_col := Color("#475263")
	var fill_col := Color("#161D28")
	var txt_col := Color("#E8ECF2")
	if in_zone:
		border_col = Color("#39D98A")
		fill_col = Color("#183228") if _is_holding else Color("#14261E")
		txt_col = Color("#39D98A")
	elif too_high:
		border_col = Color("#FF3B4E")
		fill_col = Color("#35141C") if _is_holding else Color("#241118")
		txt_col = Color("#FF3B4E")
	elif _is_holding:
		border_col = Color("#E09F3E")
		fill_col = Color("#24201A")
		txt_col = Color("#F4C95D")

	draw_pixel_box(Rect2i(px, py, pw, ph), border_col, fill_col)

	if not _is_holding:
		draw_rect(Rect2(px + 2, py + 2, pw - 4, 1), Color("#2A313D"))

	# Tactile pedal grip ridges on left and right edges
	for offset_x in [8, 13, pw - 14, pw - 9]:
		draw_rect(Rect2(px + offset_x, py + 8, 1, ph - 16), border_col.darkened(0.35))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var btn_txt := tr("MG_SEAL_HOLD_BTN")
		var tw := int(font.get_string_size(btn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var ascent := int(font.get_ascent(fsize))
		var tx := px + int((pw - tw) / 2)
		var ty := py + int((ph + ascent) / 2) - 1
		draw_string(font, Vector2(tx, ty), btn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)
