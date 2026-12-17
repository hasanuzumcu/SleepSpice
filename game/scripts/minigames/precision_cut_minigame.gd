extends "res://scripts/minigames/base_minigame.gd"

const STRIP_RECT := Rect2i(16, 42, 216, 48)
const BTN_RECT := Rect2i(16, 118, 216, 40)
const ZONE_WIDTHS := [42, 34]

var _rng := RandomNumberGenerator.new()
var _required_cuts: int = 2
var _max_errors: int = 2
var _base_speed: float = 124.0
var _zone_width_bonus: int = 0

var _cuts_done: int = 0
var _errors: int = 0
var _cursor_x: float = 20.0
var _cursor_dir: float = 1.0
var _zone_x: int = 96
var _zone_w: int = 42

var _cut_marks: Array[int] = []
var _miss_marks: Array[int] = []
var _flash_timer: float = 0.0
var _flash_col: Color = Color("#39D98A")
var _shake_timer: float = 0.0
var _pulse_accum: float = 0.0

var strike_button: Button = null


func _ready() -> void:
	super._ready()
	_build_strike_button()


func _build_strike_button() -> void:
	strike_button = Button.new()
	strike_button.position = Vector2(BTN_RECT.position.x, BTN_RECT.position.y)
	strike_button.size = Vector2(BTN_RECT.size.x, BTN_RECT.size.y)
	strike_button.custom_minimum_size = Vector2(BTN_RECT.size.x, BTN_RECT.size.y)
	strike_button.focus_mode = Control.FOCUS_NONE
	strike_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	strike_button.pressed.connect(_attempt_cut)
	add_child(strike_button)
	_refresh_button_caption()


func _on_setup(cfg: Dictionary) -> void:
	_rng.randomize()
	_required_cuts = maxi(1, int(cfg.get("required_cuts", 2)))
	_max_errors = maxi(1, int(cfg.get("max_errors", 2)))
	_base_speed = maxf(60.0, float(cfg.get("cursor_speed", 124.0)))
	_zone_width_bonus = clampi(int(cfg.get("zone_width_bonus", 0)), -8, 24)

	_cuts_done = 0
	_errors = 0
	_cut_marks.clear()
	_miss_marks.clear()
	_cursor_x = float(STRIP_RECT.position.x + 6)
	_cursor_dir = 1.0
	_flash_timer = 0.0
	_shake_timer = 0.0
	_place_anomaly_zone(0)
	_refresh_button_caption()


func _on_start() -> void:
	_refresh_button_caption()
	_emit_stats_prompt()


func _place_anomaly_zone(stage: int) -> void:
	var w_idx := mini(stage, ZONE_WIDTHS.size() - 1)
	_zone_w = clampi(int(ZONE_WIDTHS[w_idx]) + _zone_width_bonus, 22, 66)
	var min_x := STRIP_RECT.position.x + 26
	var max_x := maxi(min_x, STRIP_RECT.position.x + STRIP_RECT.size.x - 26 - _zone_w)
	if stage == 0:
		var lo := mini(max_x, min_x + 18)
		var hi := maxi(lo, max_x - 10)
		_zone_x = _rng.randi_range(lo, hi)
	else:
		# Shift zone noticeably for the second cut
		var mid := STRIP_RECT.position.x + int(STRIP_RECT.size.x / 2)
		if _zone_x + int(_zone_w / 2) >= mid:
			var hi := clampi(mid - _zone_w - 4, min_x, max_x)
			_zone_x = _rng.randi_range(min_x, hi)
		else:
			var lo := clampi(mid + 4, min_x, max_x)
			_zone_x = _rng.randi_range(lo, max_x)


func _refresh_button_caption() -> void:
	if strike_button == null:
		return
	strike_button.text = GameState.tr_fmt("MG_CUT_BTN", {
		"cur": str(mini(_cuts_done + 1, _required_cuts)),
		"total": str(_required_cuts)
	})
	strike_button.disabled = is_finished


func _process(delta: float) -> void:
	_pulse_accum += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)

	if not is_finished:
		var speed_mult := 1.0 + float(_cuts_done) * 0.18
		var left_bound := float(STRIP_RECT.position.x + 2)
		var right_bound := float(STRIP_RECT.position.x + STRIP_RECT.size.x - 3)
		_cursor_x += _cursor_dir * _base_speed * speed_mult * delta
		if _cursor_x >= right_bound:
			_cursor_x = right_bound
			_cursor_dir = -1.0
			AudioManager.play_tape_tick()
		elif _cursor_x <= left_bound:
			_cursor_x = left_bound
			_cursor_dir = 1.0
			AudioManager.play_tape_tick()

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and st.position.y < float(BTN_RECT.position.y - 2):
			_attempt_cut()
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.position.y < float(BTN_RECT.position.y - 2):
			_attempt_cut()
			accept_event()


func _attempt_cut() -> void:
	if is_finished:
		return

	var cursor_px := _get_cursor_px()
	var in_zone := (cursor_px >= _zone_x - 1 and cursor_px <= _zone_x + _zone_w)

	if in_zone:
		_cuts_done += 1
		_cut_marks.append(cursor_px)
		_flash_col = Color("#39D98A")
		_flash_timer = 0.20
		AudioManager.play_btn_click()
		AudioManager.play_tape_tick()
		AudioManager.haptic_light()

		if _cuts_done >= _required_cuts:
			_refresh_button_caption()
			AudioManager.play_result_tone(true)
			emit_prompt_key("MG_CUT_DONE", Color("#39D98A"))
			var score := 1.0 if _errors == 0 else 0.65
			complete_minigame(true, score, 0.26)
		else:
			_place_anomaly_zone(_cuts_done)
			_refresh_button_caption()
			emit_prompt_key("MG_CUT_HIT", Color("#39D98A"))
	else:
		_errors += 1
		_miss_marks.append(cursor_px)
		_flash_col = Color("#FF3B4E")
		_flash_timer = 0.24
		_shake_timer = 0.14
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		report_mistake()

		if _errors >= _max_errors:
			if strike_button != null:
				strike_button.disabled = true
			AudioManager.play_result_tone(false)
			emit_prompt_key("MG_CUT_FAIL", Color("#FF3B4E"))
			complete_minigame(false, 0.0, 0.28)
		else:
			emit_prompt_key("MG_CUT_MISS", Color("#FF3B4E"))

	queue_redraw()


func _emit_stats_prompt() -> void:
	emit_prompt_key("MG_CUT_STATS", Color("#E8ECF2"), {
		"cuts": str(_cuts_done),
		"max_cuts": str(_required_cuts),
		"errs": str(_errors),
		"max_errs": str(_max_errors)
	})


func _get_cursor_px() -> int:
	return clampi(
		roundi(_cursor_x),
		STRIP_RECT.position.x + 2,
		STRIP_RECT.position.x + STRIP_RECT.size.x - 3
	)


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	# Top LED counters: left = cuts (green), right = errors (red)
	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var stat_txt := GameState.tr_fmt("MG_CUT_STATS", {
			"cuts": str(_cuts_done),
			"max_cuts": str(_required_cuts),
			"errs": str(_errors),
			"max_errs": str(_max_errors)
		})
		var tw := int(font.get_string_size(stat_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		draw_string(font, Vector2(int((w - tw) / 2), 16), stat_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("#C9D1DC"))

	for i in range(_required_cuts):
		var lit_c := (i < _cuts_done)
		draw_pixel_box(
			Rect2i(16 + i * 13, 8, 10, 8),
			Color("#39D98A") if lit_c else Color("#2A313D"),
			Color("#163026") if lit_c else Color("#12161F")
		)
		if lit_c:
			draw_rect(Rect2(19 + i * 13, 10, 4, 4), Color("#39D98A"))

	for j in range(_max_errors):
		var lit_e := (j < _errors)
		var rx := w - 26 - (_max_errors - 1 - j) * 13
		draw_pixel_box(
			Rect2i(rx, 8, 10, 8),
			Color("#FF3B4E") if lit_e else Color("#2A313D"),
			Color("#351018") if lit_e else Color("#12161F")
		)
		if lit_e:
			draw_rect(Rect2(rx + 3, 10, 4, 4), Color("#FF3B4E"))

	var shake_x := 0
	if _shake_timer > 0.0:
		shake_x = 1 if (int(_shake_timer * 60.0) % 2 == 0) else -1

	var sx := STRIP_RECT.position.x + shake_x
	var sy := STRIP_RECT.position.y
	var sw := STRIP_RECT.size.x
	var sh := STRIP_RECT.size.y

	# Metal cutting guide rail behind strip
	draw_pixel_box(Rect2i(sx - 4, sy - 6, sw + 8, sh + 12), Color("#2A313D"), Color("#12161F"))

	# Horizontal magnetic film strip
	draw_rect(Rect2(sx, sy, sw, sh), Color("#38271D"))
	draw_rect(Rect2(sx, sy, sw, 2), Color("#593F2E"))
	draw_rect(Rect2(sx, sy + sh - 2, sw, 2), Color("#221711"))

	# Sprocket perforations
	for px in range(sx + 4, sx + sw - 4, 10):
		draw_rect(Rect2(px, sy + 4, 5, 3), Color("#11151D"))
		draw_rect(Rect2(px, sy + sh - 7, 5, 3), Color("#11151D"))

	# Inner magnetic oxide track
	var ox_y := sy + 10
	var ox_h := sh - 20
	draw_rect(Rect2(sx + 2, ox_y, sw - 4, ox_h), Color("#1D1614"))
	for tx in range(sx + 6, sx + sw - 6, 8):
		draw_rect(Rect2(tx, ox_y + int(ox_h / 2), 4, 1), Color("#39D98A"))

	# Red anomaly target zone
	var zx := _zone_x + shake_x
	var pulse_bright := (fmod(_pulse_accum, 0.36) < 0.18)
	draw_rect(Rect2(zx, ox_y, _zone_w, ox_h), Color("#4A121C"))
	draw_rect(Rect2(zx, ox_y, 1, ox_h), Color("#FF3B4E"))
	draw_rect(Rect2(zx + _zone_w - 1, ox_y, 1, ox_h), Color("#FF3B4E"))
	draw_rect(Rect2(zx, ox_y, _zone_w, 1), Color("#FF3B4E"))
	draw_rect(Rect2(zx, ox_y + ox_h - 1, _zone_w, 1), Color("#FF3B4E"))

	var glitch_col := Color("#FF4D4D") if pulse_bright else Color("#8F1D2C")
	for gx in range(zx + 3, zx + _zone_w - 2, 4):
		var bar_h := 6 + ((gx * 7) % 14)
		var bar_y := ox_y + int((ox_h - bar_h) / 2)
		draw_rect(Rect2(gx, bar_y, 2, bar_h), glitch_col)

	# Previous miss marks (dim red nicks)
	for mx in _miss_marks:
		draw_rect(Rect2(mx + shake_x, ox_y + 2, 1, ox_h - 4), Color("#8F1D2C"))

	# Completed clean razor cuts (crisp green splice lines)
	for cx_mark in _cut_marks:
		draw_rect(Rect2(cx_mark + shake_x - 1, sy + 2, 3, sh - 4), Color("#0B1020"))
		draw_rect(Rect2(cx_mark + shake_x, sy + 1, 1, sh - 2), Color("#39D98A"))

	# Hit / Miss border flash
	if _flash_timer > 0.0:
		draw_rect(Rect2(sx - 4, sy - 6, sw + 8, 1), _flash_col)
		draw_rect(Rect2(sx - 4, sy + sh + 5, sw + 8, 1), _flash_col)

	# 1px Sharp Razor Cursor + Upper/Lower Steel Carriage
	var cur_px := _get_cursor_px() + shake_x
	var over_target := (cur_px - shake_x >= _zone_x - 1 and cur_px - shake_x <= _zone_x + _zone_w)
	var blade_col := Color("#39D98A") if over_target else Color("#E8ECF2")

	# Top razor carriage mount (7x7)
	draw_rect(Rect2(cur_px - 3, sy - 11, 7, 7), Color("#475263"))
	draw_rect(Rect2(cur_px - 2, sy - 10, 5, 5), blade_col)
	# Bottom guide notch
	draw_rect(Rect2(cur_px - 2, sy + sh + 4, 5, 4), Color("#475263"))
	draw_rect(Rect2(cur_px, sy + sh + 4, 1, 3), blade_col)
	# Exact 1px vertical razor blade slicing across the strip
	draw_rect(Rect2(cur_px, sy - 4, 1, sh + 8), blade_col)
