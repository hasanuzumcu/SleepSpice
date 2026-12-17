extends "res://scripts/minigames/base_minigame.gd"

const PAD_RECTS: Array[Rect2i] = [
	Rect2i(20, 28, 98, 58),
	Rect2i(130, 28, 98, 58),
	Rect2i(20, 96, 98, 58),
	Rect2i(130, 96, 98, 58)
]

const PAD_COLORS: Array[Color] = [
	Color("#39D98A"),
	Color("#F4C95D"),
	Color("#D4A5FF"),
	Color("#FF4D4D")
]

const TONE_PITCHES: Array[float] = [0.75, 0.94, 1.12, 1.34]

const STATE_INTRO_WAIT := 0
const STATE_PLAYBACK := 1
const STATE_INPUT := 2
const STATE_RETRY_WAIT := 3
const STATE_DONE := 4

const INTRO_WAIT_SEC := 0.36
const PLAY_LIT_SEC := 0.34
const PLAY_GAP_SEC := 0.16
const INPUT_LIT_SEC := 0.22
const ERROR_FLASH_SEC := 0.30
const RETRY_WAIT_SEC := 0.60

var _rng := RandomNumberGenerator.new()
var _sequence_length: int = 4
var _max_mistakes: int = 2
var _sequence: Array[int] = []

var _state: int = STATE_INTRO_WAIT
var _state_timer: float = 0.0
var _play_idx: int = 0
var _play_lit: bool = false
var _input_idx: int = 0
var _mistakes: int = 0

var _lit_pad: int = -1
var _lit_timer: float = 0.0
var _error_pad: int = -1
var _error_flash_timer: float = 0.0


func _on_setup(cfg: Dictionary) -> void:
	_rng.randomize()

	var raw_len := 4
	if cfg.has("sequence_length"):
		raw_len = int(cfg.get("sequence_length", 4))
	elif cfg.has("min_steps") or cfg.has("max_steps"):
		var min_steps := clampi(int(cfg.get("min_steps", 3)), 3, 5)
		var max_steps := clampi(int(cfg.get("max_steps", 5)), min_steps, 5)
		raw_len = _rng.randi_range(min_steps, max_steps)

	_sequence_length = clampi(raw_len, 3, 5)
	_max_mistakes = maxi(1, int(cfg.get("max_mistakes", 2)))

	_sequence.clear()
	for i in range(_sequence_length):
		var step := _rng.randi_range(0, 3)
		if _sequence.size() >= 2 and step == _sequence[_sequence.size() - 1] and step == _sequence[_sequence.size() - 2]:
			step = (step + _rng.randi_range(1, 3)) % 4
		_sequence.append(step)

	_state = STATE_INTRO_WAIT
	_state_timer = INTRO_WAIT_SEC
	_play_idx = 0
	_play_lit = false
	_input_idx = 0
	_mistakes = 0
	_lit_pad = -1
	_lit_timer = 0.0
	_error_pad = -1
	_error_flash_timer = 0.0


func _on_start() -> void:
	_state = STATE_INTRO_WAIT
	_state_timer = INTRO_WAIT_SEC
	emit_prompt_key("MG_TONES_WATCH", Color("#D4A5FF"))
	queue_redraw()


func _on_cancel() -> void:
	_state = STATE_DONE
	_state_timer = 0.0
	_play_lit = false
	_lit_pad = -1
	_lit_timer = 0.0
	_error_pad = -1
	_error_flash_timer = 0.0


func _process(delta: float) -> void:
	var dirty := false

	if _lit_timer > 0.0:
		_lit_timer = maxf(0.0, _lit_timer - delta)
		if _lit_timer <= 0.0 and _state != STATE_PLAYBACK:
			_lit_pad = -1
		dirty = true

	if _error_flash_timer > 0.0:
		_error_flash_timer = maxf(0.0, _error_flash_timer - delta)
		if _error_flash_timer <= 0.0:
			_error_pad = -1
		dirty = true

	if not is_finished:
		match _state:
			STATE_INTRO_WAIT:
				_state_timer -= delta
				if _state_timer <= 0.0:
					_enter_playback()
					dirty = true
			STATE_PLAYBACK:
				_state_timer -= delta
				if _state_timer <= 0.0:
					if _play_lit:
						_play_lit = false
						_lit_pad = -1
						_lit_timer = 0.0
						_state_timer = PLAY_GAP_SEC
					else:
						_play_idx += 1
						if _play_idx >= _sequence.size():
							_enter_input()
						else:
							_trigger_playback_step()
					dirty = true
			STATE_RETRY_WAIT:
				_state_timer -= delta
				if _state_timer <= 0.0:
					emit_prompt_key("MG_TONES_WATCH", Color("#D4A5FF"))
					_enter_playback()
					dirty = true

	if dirty:
		queue_redraw()


func _enter_playback() -> void:
	_state = STATE_PLAYBACK
	_play_idx = 0
	if _sequence.is_empty():
		_enter_input()
		return
	_trigger_playback_step()


func _trigger_playback_step() -> void:
	var pad_idx := _sequence[_play_idx]
	_play_lit = true
	_lit_pad = pad_idx
	_lit_timer = PLAY_LIT_SEC
	_state_timer = PLAY_LIT_SEC
	_play_pad_tone(pad_idx)
	AudioManager.haptic_light()


func _enter_input() -> void:
	_state = STATE_INPUT
	_input_idx = 0
	_play_lit = false
	_lit_pad = -1
	_lit_timer = 0.0
	_emit_input_prompt()


func _emit_input_prompt() -> void:
	emit_prompt_key("MG_TONES_INPUT", Color("#E8ECF2"), {
		"cur": str(_input_idx),
		"total": str(_sequence.size())
	})


func _play_pad_tone(pad_idx: int) -> void:
	AudioManager.play_sfx("overheat_beep", 0.0, -2.0, TONE_PITCHES[pad_idx])


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_handle_pointer_press(st.position)
			accept_event()
	elif event is InputEventScreenDrag:
		pass
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_handle_pointer_press(mb.position)
			accept_event()
	elif event is InputEventMouseMotion:
		pass


func _handle_pointer_press(pos: Vector2) -> void:
	if is_finished or _state != STATE_INPUT:
		return

	var pad_idx := _hit_test_pad(pos)
	if pad_idx == -1:
		return

	if pad_idx == _sequence[_input_idx]:
		_lit_pad = pad_idx
		_lit_timer = INPUT_LIT_SEC
		_error_pad = -1
		_error_flash_timer = 0.0
		_play_pad_tone(pad_idx)
		AudioManager.haptic_light()
		_input_idx += 1

		if _input_idx >= _sequence.size():
			_state = STATE_DONE
			AudioManager.play_result_tone(true)
			emit_prompt_key("MG_TONES_DONE", Color("#39D98A"))
			var score := 1.0 if _mistakes == 0 else 0.7
			complete_minigame(true, score, 0.28)
		else:
			_emit_input_prompt()
	else:
		_mistakes += 1
		_lit_pad = -1
		_lit_timer = 0.0
		_error_pad = pad_idx
		_error_flash_timer = ERROR_FLASH_SEC
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		report_mistake()

		if _mistakes < _max_mistakes:
			_input_idx = 0
			_state = STATE_RETRY_WAIT
			_state_timer = RETRY_WAIT_SEC
			emit_prompt_key("MG_TONES_RETRY", Color("#E09F3E"))
		else:
			_state = STATE_DONE
			AudioManager.play_result_tone(false)
			emit_prompt_key("MG_TONES_FAIL", Color("#FF3B4E"))
			complete_minigame(false, 0.0, 0.28)

	queue_redraw()


func _hit_test_pad(pos: Vector2) -> int:
	for i in range(PAD_RECTS.size()):
		var r := PAD_RECTS[i]
		if Rect2(r.position.x, r.position.y, r.size.x, r.size.y).has_point(pos):
			return i
	return -1


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	# Top row (y: 6..18): centered sequence progress LEDs + right-aligned red mistake LEDs
	var led_w := 10
	var led_h := 8
	var led_stride := 14
	var total_led_w := _sequence_length * led_stride - (led_stride - led_w)
	var led_start_x := int((w - total_led_w) / 2)

	for i in range(_sequence_length):
		var lx := led_start_x + i * led_stride
		var is_completed := (_state == STATE_INPUT or _state == STATE_DONE) and (i < _input_idx)
		var is_playing := (_state == STATE_PLAYBACK and _play_lit and i == _play_idx)
		var border_col := Color("#2A313D")
		var fill_col := Color("#12161F")
		var core_col := Color("#12161F")
		if is_completed:
			border_col = Color("#39D98A")
			fill_col = Color("#142820")
			core_col = Color("#39D98A")
		elif is_playing:
			border_col = Color("#D4A5FF")
			fill_col = Color("#241836")
			core_col = Color("#D4A5FF")

		draw_pixel_box(Rect2i(lx, 8, led_w, led_h), border_col, fill_col)
		if is_completed or is_playing:
			draw_rect(Rect2(lx + 3, 10, 4, 4), core_col)

	for j in range(_max_mistakes):
		var rx := w - 26 - (_max_mistakes - 1 - j) * 14
		var lit_err := (j < _mistakes)
		draw_pixel_box(
			Rect2i(rx, 8, 10, 8),
			Color("#FF3B4E") if lit_err else Color("#2A313D"),
			Color("#351018") if lit_err else Color("#12161F")
		)
		if lit_err:
			draw_rect(Rect2(rx + 3, 10, 4, 4), Color("#FF3B4E"))

	# Housing bezel around 2x2 pad matrix
	var housing_border := Color("#FF3B4E") if _error_flash_timer > 0.0 else Color("#2A313D")
	draw_pixel_box(Rect2i(12, 22, 224, 138), housing_border, Color("#111621"))

	# 4 large 2x2 pixel pads
	for i in range(PAD_RECTS.size()):
		_draw_pad(i)


func _draw_pad(pad_idx: int) -> void:
	var r := PAD_RECTS[pad_idx]
	var base_col := PAD_COLORS[pad_idx]
	var is_lit := (_lit_pad == pad_idx and (_lit_timer > 0.0 or (_state == STATE_PLAYBACK and _play_lit)))
	var is_err := (_error_pad == pad_idx and _error_flash_timer > 0.0)

	# Crisp drop shadow
	draw_rect(Rect2(r.position.x + 1, r.position.y + 1, r.size.x, r.size.y), Color("#060910"))

	var border_col := base_col.darkened(0.35)
	var fill_col := Color("#141923")
	var sym_col := base_col
	var inner_bg := fill_col

	if is_err:
		border_col = Color("#FF3B4E")
		fill_col = Color("#4A121C")
		sym_col = Color("#FF3B4E")
		inner_bg = fill_col
	elif is_lit:
		border_col = Color("#E8ECF2")
		fill_col = base_col
		sym_col = Color("#0B1020")
		inner_bg = fill_col

	draw_pixel_box(r, border_col, fill_col)

	if is_lit:
		draw_pixel_box(
			Rect2i(r.position.x + 2, r.position.y + 2, r.size.x - 4, r.size.y - 4),
			base_col.lightened(0.35),
			fill_col
		)
	else:
		# Subtle recessed inner bevel and corner rivets
		draw_rect(Rect2(r.position.x + 2, r.position.y + 2, r.size.x - 4, 1), Color("#1E2634"))
		draw_rect(Rect2(r.position.x + 4, r.position.y + 4, 2, 2), base_col.darkened(0.5))
		draw_rect(Rect2(r.position.x + r.size.x - 6, r.position.y + 4, 2, 2), base_col.darkened(0.5))

	var cx := r.position.x + int(r.size.x / 2)
	var cy := r.position.y + int(r.size.y / 2)
	_draw_pad_symbol(pad_idx, cx, cy, sym_col, inner_bg, is_lit)


func _draw_pad_symbol(
	pad_idx: int,
	cx: int,
	cy: int,
	sym_col: Color,
	inner_bg: Color,
	is_lit: bool
) -> void:
	match pad_idx:
		0:
			# Hollow Square Gate
			draw_rect(Rect2(cx - 10, cy - 10, 20, 3), sym_col)
			draw_rect(Rect2(cx - 10, cy + 7, 20, 3), sym_col)
			draw_rect(Rect2(cx - 10, cy - 7, 3, 14), sym_col)
			draw_rect(Rect2(cx + 7, cy - 7, 3, 14), sym_col)
			if is_lit:
				draw_rect(Rect2(cx - 2, cy - 2, 4, 4), sym_col)
		1:
			# Pixel Cross (+)
			draw_rect(Rect2(cx - 10, cy - 2, 20, 4), sym_col)
			draw_rect(Rect2(cx - 2, cy - 10, 4, 20), sym_col)
		2:
			# Dual Wave Bars (=)
			draw_rect(Rect2(cx - 11, cy - 6, 22, 4), sym_col)
			draw_rect(Rect2(cx - 11, cy + 2, 22, 4), sym_col)
		3:
			# Stepped Pixel Diamond
			draw_rect(Rect2(cx - 2, cy - 10, 4, 2), sym_col)
			draw_rect(Rect2(cx - 4, cy - 8, 8, 2), sym_col)
			draw_rect(Rect2(cx - 6, cy - 6, 12, 2), sym_col)
			draw_rect(Rect2(cx - 8, cy - 4, 16, 2), sym_col)
			draw_rect(Rect2(cx - 10, cy - 2, 20, 4), sym_col)
			draw_rect(Rect2(cx - 8, cy + 2, 16, 2), sym_col)
			draw_rect(Rect2(cx - 6, cy + 4, 12, 2), sym_col)
			draw_rect(Rect2(cx - 4, cy + 6, 8, 2), sym_col)
			draw_rect(Rect2(cx - 2, cy + 8, 4, 2), sym_col)
			if not is_lit:
				draw_rect(Rect2(cx - 2, cy - 2, 4, 4), inner_bg)
