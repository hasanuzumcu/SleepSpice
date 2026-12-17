extends "res://scripts/minigames/base_minigame.gd"

const CRT_RECT := Rect2i(12, 20, 224, 92)
const BTN_RECT := Rect2i(14, 120, 220, 40)
const TARGET_X := 124

var _rng := RandomNumberGenerator.new()
var _required_hits: int = 4
var _max_misses: int = 2
var _scroll_speed: float = 88.0
var _window_width: float = 32.0
var _scope_upgraded: bool = false

var _hits: int = 0
var _misses: int = 0
var _accuracy_sum: float = 0.0
var _peaks: Array[Dictionary] = []

var _flash_timer: float = 0.0
var _flash_col: Color = Color("#39D98A")
var _shake_timer: float = 0.0
var _pulse_accum: float = 0.0

var catch_button: Button = null


func _ready() -> void:
	super._ready()
	_build_catch_button()


func _build_catch_button() -> void:
	catch_button = Button.new()
	catch_button.position = Vector2(BTN_RECT.position.x, BTN_RECT.position.y)
	catch_button.size = Vector2(BTN_RECT.size.x, BTN_RECT.size.y)
	catch_button.custom_minimum_size = Vector2(BTN_RECT.size.x, BTN_RECT.size.y)
	catch_button.focus_mode = Control.FOCUS_NONE
	catch_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	catch_button.pressed.connect(_attempt_pulse_lock)
	add_child(catch_button)
	_refresh_button_caption()


func _on_setup(cfg: Dictionary) -> void:
	_rng.randomize()
	_required_hits = maxi(1, int(cfg.get("required_hits", 4)))
	_max_misses = maxi(1, int(cfg.get("max_misses", 2)))
	_scroll_speed = maxf(30.0, float(cfg.get("scroll_speed", 88.0)))
	_window_width = clampf(float(cfg.get("window_width", 32.0)), 18.0, 68.0)
	_scope_upgraded = bool(cfg.get("scope_upgraded", false))

	_hits = 0
	_misses = 0
	_accuracy_sum = 0.0
	_flash_timer = 0.0
	_shake_timer = 0.0
	_pulse_accum = 0.0
	_peaks.clear()

	var spawn_x := float(CRT_RECT.position.x + CRT_RECT.size.x + 8)
	for i in range(4):
		_peaks.append({
			"x": spawn_x,
			"hit": false,
			"amp": _rng.randi_range(26, 32)
		})
		spawn_x += _rng.randf_range(88.0, 118.0)

	_refresh_button_caption()


func _on_start() -> void:
	_refresh_button_caption()
	emit_prompt_key("MG_REM_HINT", Color("#D4A5FF"))
	queue_redraw()


func _on_cancel() -> void:
	if catch_button != null:
		catch_button.disabled = true


func _refresh_button_caption() -> void:
	if catch_button == null:
		return
	catch_button.text = GameState.tr_fmt("MG_REM_BTN", {
		"cur": str(mini(_hits + 1, _required_hits)),
		"total": str(_required_hits)
	})
	catch_button.disabled = is_finished


func _process(delta: float) -> void:
	_pulse_accum += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)

	if not is_finished:
		var left_kill_x := float(CRT_RECT.position.x - 28)
		var kept: Array[Dictionary] = []
		var rightmost_x := float(CRT_RECT.position.x + CRT_RECT.size.x)
		var has_rightmost := false

		for peak in _peaks:
			var nx := float(peak["x"]) - _scroll_speed * delta
			peak["x"] = nx
			if nx >= left_kill_x:
				kept.append(peak)
				if not has_rightmost or nx > rightmost_x:
					rightmost_x = nx
					has_rightmost = true

		_peaks = kept
		if not has_rightmost:
			rightmost_x = float(CRT_RECT.position.x + CRT_RECT.size.x + 8)
			_peaks.append({
				"x": rightmost_x,
				"hit": false,
				"amp": _rng.randi_range(26, 32)
			})

		var spawn_limit := float(CRT_RECT.position.x + CRT_RECT.size.x + 128)
		while rightmost_x < spawn_limit:
			rightmost_x += _rng.randf_range(88.0, 118.0)
			_peaks.append({
				"x": rightmost_x,
				"hit": false,
				"amp": _rng.randi_range(26, 32)
			})

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and st.position.y < 118.0:
			_attempt_pulse_lock()
			accept_event()
	elif event is InputEventScreenDrag:
		pass
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.position.y < 118.0:
			_attempt_pulse_lock()
			accept_event()
	elif event is InputEventMouseMotion:
		pass


func _attempt_pulse_lock() -> void:
	if is_finished:
		return

	var closest_idx := -1
	var best_dist := 99999.0
	for i in range(_peaks.size()):
		if bool(_peaks[i].get("hit", false)):
			continue
		var d := absf(float(_peaks[i]["x"]) - float(TARGET_X))
		if d < best_dist:
			best_dist = d
			closest_idx = i

	var half_win := float(_window_width) * 0.5 + 1.0
	if closest_idx != -1 and best_dist <= half_win:
		_peaks[closest_idx]["hit"] = true
		_hits += 1
		var norm_err := clampf(best_dist / maxf(1.0, half_win), 0.0, 1.0)
		var hit_acc := lerpf(1.0, 0.70, norm_err)
		_accuracy_sum += hit_acc
		_flash_col = Color("#39D98A")
		_flash_timer = 0.20
		AudioManager.play_btn_click()
		AudioManager.play_tape_tick()
		AudioManager.haptic_light()

		if _hits >= _required_hits:
			AudioManager.play_result_tone(true)
			emit_prompt_key("MG_REM_DONE", Color("#39D98A"))
			var avg_acc := _accuracy_sum / float(maxi(1, _hits))
			var score := clampf(avg_acc - float(_misses) * 0.15, 0.45, 1.0)
			complete_minigame(true, score, 0.26)
			_refresh_button_caption()
		else:
			_refresh_button_caption()
			emit_prompt_key("MG_REM_HIT", Color("#39D98A"), {
				"cur": str(_hits),
				"total": str(_required_hits)
			})
	else:
		_misses += 1
		_flash_col = Color("#FF3B4E")
		_flash_timer = 0.24
		_shake_timer = 0.16
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		report_mistake()

		if _misses >= _max_misses:
			if catch_button != null:
				catch_button.disabled = true
			AudioManager.play_result_tone(false)
			emit_prompt_key("MG_REM_FAIL", Color("#FF3B4E"))
			complete_minigame(false, 0.0, 0.28)
		else:
			emit_prompt_key("MG_REM_MISS", Color("#FF3B4E"))

	queue_redraw()


func _has_peak_in_window() -> bool:
	var half_win := float(_window_width) * 0.5 + 1.0
	for peak in _peaks:
		if not bool(peak.get("hit", false)) and absf(float(peak["x"]) - float(TARGET_X)) <= half_win:
			return true
	return false


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	_draw_top_hud(w)
	_draw_crt_scope()


func _draw_top_hud(w: int) -> void:
	for i in range(_required_hits):
		var lit_h := (i < _hits)
		draw_pixel_box(
			Rect2i(12 + i * 10, 6, 8, 8),
			Color("#39D98A") if lit_h else Color("#2A313D"),
			Color("#163026") if lit_h else Color("#12161F")
		)
		if lit_h:
			draw_rect(Rect2(14 + i * 10, 8, 4, 4), Color("#39D98A"))

	for j in range(_max_misses):
		var lit_m := (j < _misses)
		var rx := w - 20 - (_max_misses - 1 - j) * 10
		draw_pixel_box(
			Rect2i(rx, 6, 8, 8),
			Color("#FF3B4E") if lit_m else Color("#2A313D"),
			Color("#351018") if lit_m else Color("#12161F")
		)
		if lit_m:
			draw_rect(Rect2(rx + 2, 8, 4, 4), Color("#FF3B4E"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var stat_txt := GameState.tr_fmt("MG_REM_STATS", {
			"hits": str(_hits),
			"max_hits": str(_required_hits),
			"miss": str(_misses),
			"max_miss": str(_max_misses)
		})
		var tw := int(font.get_string_size(stat_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := int((w - tw) / 2)
		draw_string(font, Vector2(tx, 14), stat_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("#C9D1DC"))


func _draw_crt_scope() -> void:
	var shake_x := 0
	if _shake_timer > 0.0:
		shake_x = 1 if (int(_shake_timer * 60.0) % 2 == 0) else -1

	var sx := CRT_RECT.position.x + shake_x
	var sy := CRT_RECT.position.y
	var sw := CRT_RECT.size.x
	var sh := CRT_RECT.size.y

	var peak_in_win := _has_peak_in_window()
	var bezel_col := Color("#6B3FA0")
	if _flash_timer > 0.0:
		bezel_col = _flash_col
	elif peak_in_win:
		bezel_col = Color("#39D98A")

	draw_pixel_box(Rect2i(sx, sy, sw, sh), bezel_col, Color("#110B1A"))

	# CRT phosphor graticule grid
	for gx in range(sx + 16, sx + sw - 4, 20):
		draw_rect(Rect2(gx, sy + 2, 1, sh - 4), Color("#1E152E"))
	for gy in range(sy + 14, sy + sh - 4, 18):
		draw_rect(Rect2(sx + 2, gy, sw - 4, 1), Color("#1E152E"))

	var mid_y := sy + 56
	draw_rect(Rect2(sx + 2, mid_y, sw - 4, 1), Color("#2E2146"))

	# Center target window
	var win_w := roundi(_window_width)
	var win_x := TARGET_X - int(win_w / 2) + shake_x
	var win_y := 24
	var win_h := 84
	var win_tint := Color(0.224, 0.851, 0.541, 0.16 if peak_in_win else 0.08)
	draw_rect(Rect2(win_x, win_y, win_w, win_h), win_tint)

	var brk_col := Color("#39D98A")
	var brk_len := 7
	# Top-left & top-right brackets
	draw_rect(Rect2(win_x, win_y, brk_len, 2), brk_col)
	draw_rect(Rect2(win_x, win_y, 2, brk_len), brk_col)
	draw_rect(Rect2(win_x + win_w - brk_len, win_y, brk_len, 2), brk_col)
	draw_rect(Rect2(win_x + win_w - 2, win_y, 2, brk_len), brk_col)
	# Bottom-left & bottom-right brackets
	draw_rect(Rect2(win_x, win_y + win_h - 2, brk_len, 2), brk_col)
	draw_rect(Rect2(win_x, win_y + win_h - brk_len, 2, brk_len), brk_col)
	draw_rect(Rect2(win_x + win_w - brk_len, win_y + win_h - 2, brk_len, 2), brk_col)
	draw_rect(Rect2(win_x + win_w - 2, win_y + win_h - brk_len, 2, brk_len), brk_col)

	# Side guide rails
	for ry in range(win_y + 10, win_y + win_h - 10, 6):
		draw_rect(Rect2(win_x, ry, 1, 3), Color("#1E5940"))
		draw_rect(Rect2(win_x + win_w - 1, ry, 1, 3), Color("#1E5940"))

	# Center target tick at x=124
	var center_x := TARGET_X + shake_x
	for dy in range(win_y + 4, win_y + win_h - 4, 5):
		draw_rect(Rect2(center_x, dy, 1, 2), Color("#2B7A58"))

	if _scope_upgraded:
		draw_rect(Rect2(win_x + 2, win_y + 2, 2, 2), Color("#D4A5FF"))
		draw_rect(Rect2(win_x + win_w - 4, win_y + 2, 2, 2), Color("#D4A5FF"))

	# Clip-bounded REM baseline & heartbeat peaks
	var inner_left := sx + 2
	var inner_right := sx + sw - 3
	draw_rect(Rect2(inner_left, mid_y, inner_right - inner_left + 1, 1), Color("#6B3FA0"))

	var half_win := float(_window_width) * 0.5 + 1.0
	for peak in _peaks:
		var px := roundi(float(peak["x"])) + shake_x
		if px + 10 < inner_left or px - 10 > inner_right:
			continue
		var is_hit := bool(peak.get("hit", false))
		var in_win := (not is_hit) and absf(float(peak["x"]) - float(TARGET_X)) <= half_win
		var amp := int(peak.get("amp", 28))

		var col := Color("#D4A5FF")
		var tip_col := Color("#E8ECF2")
		if is_hit:
			col = Color("#39D98A")
			tip_col = Color("#39D98A")
		elif in_win:
			col = Color("#39D98A")
			tip_col = Color("#E8ECF2")

		_draw_rem_spike(px, mid_y, amp, inner_left, inner_right, sy + 4, sy + sh - 5, col, tip_col)


func _draw_rem_spike(
	px: int,
	mid_y: int,
	amp: int,
	min_x: int,
	max_x: int,
	min_y: int,
	max_y: int,
	col: Color,
	tip_col: Color
) -> void:
	# Stepped pixel REM/ECG pulse profile relative to px
	var samples := [
		[-8, 0],
		[-7, -2],
		[-6, -3],
		[-5, -2],
		[-4, 4],
		[-3, 6],
		[-2, -roundi(float(amp) * 0.48)],
		[-1, -amp],
		[0, -amp - 2],
		[1, -roundi(float(amp) * 0.55)],
		[2, 9],
		[3, 10],
		[4, 4],
		[5, 0],
		[6, -3],
		[7, -4],
		[8, -2],
		[9, 0]
	]

	var prev_x := -9999
	var prev_y := mid_y
	for s in samples:
		var x := px + int(s[0])
		var y := clampi(mid_y + int(s[1]), min_y, max_y)
		if x >= min_x and x <= max_x:
			if prev_x != -9999:
				var y0 := mini(prev_y, y)
				var y1 := maxi(prev_y, y)
				draw_rect(Rect2(x, y0, 1, maxi(2, y1 - y0 + 1)), col)
			else:
				draw_rect(Rect2(x, y, 1, 2), col)
		prev_x = x
		prev_y = y

	# Bright 3x3 phosphor cap at spike crest
	var crest_y := clampi(mid_y - amp - 2, min_y + 1, max_y - 1)
	if px >= min_x + 1 and px <= max_x - 1:
		draw_rect(Rect2(px - 1, crest_y - 1, 3, 3), tip_col)
