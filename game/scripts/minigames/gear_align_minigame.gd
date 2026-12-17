extends "res://scripts/minigames/base_minigame.gd"

const GEAR_COUNT := 3
const SNAP_DURATION := 0.10
const SNAP_SPEED := (PI * 0.5) / SNAP_DURATION

const HEADER_RECT := Rect2i(14, 4, 220, 18)
const GEAR_CENTERS: Array[Vector2i] = [
	Vector2i(48, 92),
	Vector2i(124, 92),
	Vector2i(200, 92)
]
const GEAR_HITBOXES: Array[Rect2i] = [
	Rect2i(14, 46, 68, 88),
	Rect2i(90, 46, 68, 88),
	Rect2i(166, 46, 68, 88)
]
const LEGEND_RECTS: Array[Rect2i] = [
	Rect2i(14, 142, 68, 16),
	Rect2i(90, 142, 68, 16),
	Rect2i(166, 142, 68, 16)
]
const LEGEND_KEYS: Array[String] = [
	"MG_GEAR_LINK_12",
	"MG_GEAR_LINK_23",
	"MG_GEAR_LINK_3"
]

var _rng := RandomNumberGenerator.new()
var _steps: Array[int] = [0, 0, 0]
var _visual_angles: Array[float] = [0.0, 0.0, 0.0]
var _target_angles: Array[float] = [0.0, 0.0, 0.0]
var _tap_flash: Array[float] = [0.0, 0.0, 0.0]

var _optimal_taps: int = 2
var _taps_used: int = 0
var _pulse_accum: float = 0.0


func _on_setup(cfg: Dictionary) -> void:
	_rng.randomize()
	var scramble_steps := maxi(2, int(cfg.get("scramble_steps", 3)))

	_scramble_puzzle(scramble_steps)

	_visual_angles.clear()
	_target_angles.clear()
	_tap_flash.clear()
	for i in range(GEAR_COUNT):
		var a := float(_steps[i]) * (PI * 0.5)
		_visual_angles.append(a)
		_target_angles.append(a)
		_tap_flash.append(0.0)

	_optimal_taps = _compute_optimal_taps(_steps)
	_taps_used = 0
	_pulse_accum = 0.0


func _on_start() -> void:
	emit_prompt_key("MG_GEAR_HINT", Color("#E09F3E"))
	queue_redraw()


func _scramble_puzzle(scramble_steps: int) -> void:
	for _attempt in range(48):
		var candidate: Array[int] = [0, 0, 0]
		for _s in range(scramble_steps):
			var g := _rng.randi_range(0, GEAR_COUNT - 1)
			_apply_reverse_move(candidate, g)
		if _count_nonzero(candidate) >= 2 and _compute_optimal_taps(candidate) >= 2:
			_steps = candidate
			return

	# Deterministic valid fallback satisfying >= 2 non-zero gears and optimal_taps >= 2
	if scramble_steps <= 2:
		_steps = [3, 0, 1]
	else:
		_steps = [3, 2, 1]


func _apply_reverse_move(arr: Array[int], gear_idx: int) -> void:
	match gear_idx:
		0:
			arr[0] = (arr[0] + 3) % 4
			arr[1] = (arr[1] + 1) % 4
		1:
			arr[1] = (arr[1] + 3) % 4
			arr[2] = (arr[2] + 1) % 4
		2:
			arr[2] = (arr[2] + 3) % 4


func _count_nonzero(arr: Array[int]) -> int:
	var c := 0
	for v in arr:
		if v != 0:
			c += 1
	return c


func _compute_optimal_taps(arr: Array[int]) -> int:
	# Triangular mod-4 inverse for forward coupling:
	# Gear 0: (+1, +3, 0), Gear 1: (0, +1, +3), Gear 2: (0, 0, +1)
	var x0 := posmod(-arr[0], 4)
	var x1 := posmod(x0 - arr[1], 4)
	var x2 := posmod(x1 - arr[2], 4)
	return x0 + x1 + x2


func _count_aligned() -> int:
	var aligned := 0
	for v in _steps:
		if v == 0:
			aligned += 1
	return aligned


func _process(delta: float) -> void:
	_pulse_accum += delta
	for i in range(GEAR_COUNT):
		_visual_angles[i] = move_toward(_visual_angles[i], _target_angles[i], SNAP_SPEED * delta)
		if _tap_flash[i] > 0.0:
			_tap_flash[i] = maxf(0.0, _tap_flash[i] - delta)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_on_pointer_press(st.position)
		accept_event()
	elif event is InputEventScreenDrag:
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_on_pointer_press(mb.position)
		accept_event()
	elif event is InputEventMouseMotion:
		pass


func _on_pointer_press(pos: Vector2) -> void:
	if is_finished:
		return
	for i in range(GEAR_COUNT):
		if Rect2(GEAR_HITBOXES[i]).has_point(pos):
			_tap_gear(i)
			return


func _tap_gear(gear_idx: int) -> void:
	_taps_used += 1
	_tap_flash[gear_idx] = 0.16

	match gear_idx:
		0:
			_steps[0] = (_steps[0] + 1) % 4
			_steps[1] = (_steps[1] + 3) % 4
			_target_angles[0] += PI * 0.5
			_target_angles[1] -= PI * 0.5
			_tap_flash[1] = 0.12
		1:
			_steps[1] = (_steps[1] + 1) % 4
			_steps[2] = (_steps[2] + 3) % 4
			_target_angles[1] += PI * 0.5
			_target_angles[2] -= PI * 0.5
			_tap_flash[2] = 0.12
		2:
			_steps[2] = (_steps[2] + 1) % 4
			_target_angles[2] += PI * 0.5

	AudioManager.play_btn_click()
	AudioManager.play_tape_tick()
	AudioManager.haptic_light()

	if _steps[0] == 0 and _steps[1] == 0 and _steps[2] == 0:
		AudioManager.play_result_tone(true)
		emit_prompt_key("MG_GEAR_DONE", Color("#39D98A"))
		var extra_taps := maxi(0, _taps_used - _optimal_taps)
		var score := clampf(1.0 - float(extra_taps) * 0.08, 0.50, 1.0)
		queue_redraw()
		complete_minigame(true, score, 0.28)
	else:
		var aligned := _count_aligned()
		emit_prompt_key(
			"MG_GEAR_PROGRESS",
			Color("#39D98A") if aligned > 0 else Color("#E8ECF2"),
			{"cur": str(aligned)}
		)
		queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	_draw_header()
	_draw_coupling_bridges()
	for i in range(GEAR_COUNT):
		_draw_target_bracket(i)
		_draw_cassette_gear(i)
	_draw_linkage_legend()


func _draw_header() -> void:
	var aligned := _count_aligned()
	var all_ok := (aligned == GEAR_COUNT)
	draw_pixel_box(HEADER_RECT, Color("#39D98A") if all_ok else Color("#2A313D"), Color("#111621"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var txt := tr("MG_GEAR_DONE") if is_finished else GameState.tr_fmt("MG_GEAR_PROGRESS", {"cur": str(aligned)})
		var tw := int(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := HEADER_RECT.position.x + int((HEADER_RECT.size.x - tw) / 2)
		var tcol := Color("#39D98A") if all_ok else Color("#E8ECF2")
		draw_string(font, Vector2(tx, HEADER_RECT.position.y + 12), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


func _draw_coupling_bridges() -> void:
	# Mechanical coupling bars between Gear 0 <-> Gear 1 and Gear 1 <-> Gear 2
	for pair_idx in range(2):
		var c0 := GEAR_CENTERS[pair_idx]
		var c1 := GEAR_CENTERS[pair_idx + 1]
		var mid_x := int((c0.x + c1.x) / 2)
		var y := c0.y
		var active := (_tap_flash[pair_idx] > 0.0)
		var bar_col := Color("#F4C95D") if active else Color("#475263")
		draw_rect(Rect2(c0.x + 24, y - 3, (c1.x - 24) - (c0.x + 24), 6), Color("#181C24"))
		draw_rect(Rect2(c0.x + 24, y - 1, (c1.x - 24) - (c0.x + 24), 2), bar_col)
		# Center coupling node box
		draw_pixel_box(Rect2i(mid_x - 4, y - 5, 8, 10), bar_col, Color("#12161F"))
		draw_rect(Rect2(mid_x - 1, y - 2, 2, 4), Color("#E09F3E") if active else Color("#8A95A6"))


func _draw_target_bracket(gear_idx: int) -> void:
	var c := GEAR_CENTERS[gear_idx]
	var aligned := (_steps[gear_idx] == 0)
	var pulse := (fmod(_pulse_accum, 0.5) < 0.25)
	var col := Color("#39D98A") if aligned else (Color("#39D98A") if pulse else Color("#2B8F64"))

	# Target bracket zone y = 28..42 centered above gear center (48/124/200, 92)
	draw_pixel_box(Rect2i(c.x - 9, 28, 18, 10), col, Color("#142820") if aligned else Color("#0F1D19"))
	# Downward alignment chevron pointing at 12 o'clock notch
	draw_rect(Rect2(c.x - 4, 38, 9, 1), col)
	draw_rect(Rect2(c.x - 3, 39, 7, 1), col)
	draw_rect(Rect2(c.x - 2, 40, 5, 1), col)
	draw_rect(Rect2(c.x - 1, 41, 3, 1), col)
	draw_rect(Rect2(c.x, 42, 1, 1), col)

	# Inner notch target indicator LED inside bracket
	draw_rect(Rect2(c.x - 2, 31, 4, 4), Color("#39D98A") if aligned else Color("#1D3D35"))


func _draw_cassette_gear(gear_idx: int) -> void:
	var r := GEAR_HITBOXES[gear_idx]
	var c := GEAR_CENTERS[gear_idx]
	var aligned := (_steps[gear_idx] == 0)
	var flash := (_tap_flash[gear_idx] > 0.0)
	var angle := _visual_angles[gear_idx]

	# Subtle card bezel behind gear
	var box_border := Color("#39D98A") if aligned else (Color("#F4C95D") if flash else Color("#2A313D"))
	draw_pixel_box(r, box_border, Color("#111621"))

	# Outer shadow disk
	_draw_pixel_disk(c.x + 1, c.y + 2, 24, Color("#060910"))

	# 12 rotating gear teeth
	var tooth_col := Color("#39D98A") if aligned else (Color("#F4C95D") if flash else Color("#8A95A6"))
	for t in range(12):
		var ta := angle + float(t) * (TAU / 12.0)
		var tx := c.x + roundi(cos(ta) * 25.0)
		var ty := c.y + roundi(sin(ta) * 25.0)
		draw_rect(Rect2(tx - 2, ty - 2, 5, 5), Color("#0B1020"))
		draw_rect(Rect2(tx - 1, ty - 1, 3, 3), tooth_col)

	# Gear body & cassette reel recess
	_draw_pixel_disk(c.x, c.y, 23, Color("#39D98A") if aligned else Color("#475263"))
	_draw_pixel_disk(c.x, c.y, 21, Color("#1D2330"))
	_draw_pixel_disk(c.x, c.y, 16, Color("#0B1020"))

	# 4 rotating cassette spokes (index 0 at local -PI/2 is the alignment spoke)
	for k in range(4):
		var sa := angle - PI * 0.5 + float(k) * (PI * 0.5)
		var is_notch_spoke := (k == 0)
		var spoke_col := Color("#475263")
		if is_notch_spoke:
			spoke_col = Color("#39D98A") if aligned else Color("#F4C95D")
		var end_pt := Vector2i(c.x + roundi(cos(sa) * 19.0), c.y + roundi(sin(sa) * 19.0))
		draw_pixel_cable(c, end_pt, spoke_col, 3 if is_notch_spoke else 2)

	# Bright alignment notch tip on spoke 0 (reaches tooth rim at radius 22..27)
	var notch_dir := Vector2(cos(angle - PI * 0.5), sin(angle - PI * 0.5))
	var notch_pt := Vector2i(
		c.x + roundi(notch_dir.x * 23.0),
		c.y + roundi(notch_dir.y * 23.0)
	)
	var notch_col := Color("#39D98A") if aligned else Color("#F4C95D")
	draw_rect(Rect2(notch_pt.x - 4, notch_pt.y - 4, 8, 8), Color("#0B1020"))
	draw_rect(Rect2(notch_pt.x - 3, notch_pt.y - 3, 6, 6), notch_col)
	draw_rect(Rect2(notch_pt.x - 1, notch_pt.y - 1, 2, 2), Color("#E8ECF2"))

	# Center cassette reel hub
	_draw_pixel_disk(c.x, c.y, 7, Color("#C9D1DC") if aligned else Color("#8A95A6"))
	_draw_pixel_disk(c.x, c.y, 4, Color("#12161F"))
	draw_rect(Rect2(c.x - 1, c.y - 1, 2, 2), notch_col)


func _draw_linkage_legend() -> void:
	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size

	for i in range(GEAR_COUNT):
		var lr := LEGEND_RECTS[i]
		var aligned := (_steps[i] == 0)
		var border_col := Color("#39D98A") if aligned else Color("#2A313D")
		draw_pixel_box(lr, border_col, Color("#12161F"))

		if font != null:
			var txt := tr(LEGEND_KEYS[i])
			var tw := int(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
			var tx := lr.position.x + int((lr.size.x - tw) / 2)
			var tcol := Color("#39D98A") if aligned else (Color("#E09F3E") if i < 2 else Color("#8A95A6"))
			draw_string(font, Vector2(tx, lr.position.y + 11), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


func _draw_pixel_disk(cx: int, cy: int, radius: int, col: Color) -> void:
	for dy in range(-radius, radius + 1):
		var dx := int(floor(sqrt(maxf(0.0, float(radius * radius - dy * dy)))))
		draw_rect(Rect2(cx - dx, cy + dy, dx * 2 + 1, 1), col)
