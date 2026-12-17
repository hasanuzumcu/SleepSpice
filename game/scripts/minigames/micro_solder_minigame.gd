extends "res://scripts/minigames/base_minigame.gd"

const HEAT_GAUGE_RECT := Rect2i(14, 20, 220, 16)
const BOARD_RECT := Rect2i(14, 42, 220, 120)
const JOINT_RECTS: Array[Rect2i] = [
	Rect2i(22, 62, 60, 76),
	Rect2i(94, 48, 60, 76),
	Rect2i(166, 64, 60, 76)
]

var _joint_count: int = 3
var _max_burns: int = 2
var _heat_speed: float = 0.78
var _zone_min: float = 0.60
var _zone_max: float = 0.88

var _joint_sealed: Array[bool] = []
var _joint_burn_flash: Array[float] = []
var _active_joint: int = -1
var _heat: float = 0.0
var _burns: int = 0
var _early_releases: int = 0
var _sealed_count: int = 0

var _tick_accum: float = 0.0
var _flash_timer: float = 0.0
var _flash_col: Color = Color("#39D98A")
var _pulse_accum: float = 0.0


func _on_setup(cfg: Dictionary) -> void:
	_joint_count = 3
	_max_burns = maxi(1, int(cfg.get("max_burns", 2)))
	_heat_speed = maxf(0.20, float(cfg.get("heat_speed", 0.78)))
	_zone_min = clampf(float(cfg.get("zone_min", 0.60)), 0.20, 0.80)
	_zone_max = clampf(float(cfg.get("zone_max", 0.88)), _zone_min + 0.10, 0.96)

	_joint_sealed.clear()
	_joint_burn_flash.clear()
	for i in range(_joint_count):
		_joint_sealed.append(false)
		_joint_burn_flash.append(0.0)

	_active_joint = -1
	_heat = 0.0
	_burns = 0
	_early_releases = 0
	_sealed_count = 0
	_tick_accum = 0.0
	_flash_timer = 0.0
	_pulse_accum = 0.0


func _on_start() -> void:
	emit_prompt_key("MG_SOLDER_HINT", Color("#E09F3E"))
	queue_redraw()


func _on_cancel() -> void:
	_active_joint = -1
	_heat = 0.0
	_tick_accum = 0.0


func _process(delta: float) -> void:
	_pulse_accum += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	for i in range(_joint_burn_flash.size()):
		if _joint_burn_flash[i] > 0.0:
			_joint_burn_flash[i] = maxf(0.0, _joint_burn_flash[i] - delta)

	if not is_finished and _active_joint != -1:
		_heat += _heat_speed * delta
		_tick_accum += delta
		if _tick_accum >= 0.14:
			_tick_accum = 0.0
			AudioManager.play_tape_tick()
			Input.vibrate_handheld(10)

		if _heat >= 1.0:
			_trigger_burn(_active_joint)

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_on_pointer_down(st.position)
		else:
			_on_pointer_up()
		accept_event()
	elif event is InputEventScreenDrag:
		if _active_joint != -1:
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_pointer_down(mb.position)
			else:
				_on_pointer_up()
			accept_event()
	elif event is InputEventMouseMotion:
		if _active_joint != -1:
			accept_event()


func _on_pointer_down(pos: Vector2) -> void:
	if is_finished or _active_joint != -1:
		return

	var hit_idx := _hit_test_joint(pos)
	if hit_idx == -1 or _joint_sealed[hit_idx]:
		return

	_active_joint = hit_idx
	_heat = 0.0
	_tick_accum = 0.0
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	emit_prompt_key("MG_SOLDER_HEATING", Color("#E09F3E"))
	queue_redraw()


func _on_pointer_up() -> void:
	if is_finished or _active_joint == -1:
		return

	var joint_idx := _active_joint
	var final_heat := _heat

	if final_heat >= _zone_min and final_heat <= _zone_max:
		_active_joint = -1
		_heat = 0.0
		_tick_accum = 0.0
		_joint_sealed[joint_idx] = true
		_sealed_count += 1
		_flash_col = Color("#39D98A")
		_flash_timer = 0.22
		AudioManager.play_btn_click()
		AudioManager.play_tape_tick()
		AudioManager.haptic_light()

		if _sealed_count >= _joint_count:
			AudioManager.play_result_tone(true)
			emit_prompt_key("MG_SOLDER_DONE", Color("#39D98A"))
			var score := clampf(1.0 - float(_burns) * 0.25 - float(_early_releases) * 0.08, 0.45, 1.0)
			queue_redraw()
			complete_minigame(true, score, 0.26)
		else:
			emit_prompt_key("MG_SOLDER_SEALED", Color("#39D98A"), {
				"cur": str(_sealed_count),
				"total": str(_joint_count)
			})
			queue_redraw()
	elif final_heat > _zone_max:
		_trigger_burn(joint_idx)
	else:
		_active_joint = -1
		_heat = 0.0
		_tick_accum = 0.0
		_early_releases += 1
		AudioManager.play_tape_tick()
		report_mistake()
		emit_prompt_key("MG_SOLDER_EARLY", Color("#E09F3E"))
		queue_redraw()


func _trigger_burn(joint_idx: int) -> void:
	_active_joint = -1
	_heat = 0.0
	_tick_accum = 0.0
	_burns += 1
	_flash_col = Color("#FF3B4E")
	_flash_timer = 0.28
	if joint_idx >= 0 and joint_idx < _joint_burn_flash.size():
		_joint_burn_flash[joint_idx] = 0.50

	AudioManager.play_anomaly_buzz()
	AudioManager.haptic_error()
	report_mistake()

	if _burns >= _max_burns:
		AudioManager.play_result_tone(false)
		emit_prompt_key("MG_SOLDER_FAIL", Color("#FF3B4E"))
		queue_redraw()
		complete_minigame(false, 0.0, 0.28)
	else:
		emit_prompt_key("MG_SOLDER_BURNED", Color("#FF3B4E"), {
			"burns": str(_burns),
			"max_burns": str(_max_burns)
		})
		queue_redraw()


func _hit_test_joint(pos: Vector2) -> int:
	for i in range(JOINT_RECTS.size()):
		if Rect2(JOINT_RECTS[i]).has_point(pos):
			return i
	return -1


func _joint_pad_center(idx: int) -> Vector2i:
	var r := JOINT_RECTS[idx]
	return Vector2i(r.position.x + int(r.size.x / 2), r.position.y + int(r.size.y / 2))


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	_draw_top_leds_and_stats(w)
	_draw_heat_gauge()
	_draw_circuit_board()
	_draw_soldering_iron()


func _draw_top_leds_and_stats(w: int) -> void:
	for i in range(_joint_count):
		var lit_s := _joint_sealed[i]
		draw_pixel_box(
			Rect2i(14 + i * 13, 6, 10, 8),
			Color("#39D98A") if lit_s else Color("#2A313D"),
			Color("#163026") if lit_s else Color("#12161F")
		)
		if lit_s:
			draw_rect(Rect2(17 + i * 13, 8, 4, 4), Color("#39D98A"))

	for j in range(_max_burns):
		var lit_b := (j < _burns)
		var rx := w - 24 - (_max_burns - 1 - j) * 13
		draw_pixel_box(
			Rect2i(rx, 6, 10, 8),
			Color("#FF3B4E") if lit_b else Color("#2A313D"),
			Color("#351018") if lit_b else Color("#12161F")
		)
		if lit_b:
			draw_rect(Rect2(rx + 3, 8, 4, 4), Color("#FF3B4E"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var stat_txt := GameState.tr_fmt("MG_SOLDER_STATS", {
			"cur": str(_sealed_count),
			"total": str(_joint_count),
			"burns": str(_burns),
			"max_burns": str(_max_burns)
		})
		var tw := int(font.get_string_size(stat_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := int((w - tw) / 2)
		var tcol := Color("#FF3B4E") if (_burns > 0 and _flash_timer > 0.0) else Color("#C9D1DC")
		draw_string(font, Vector2(tx, 14), stat_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


func _draw_heat_gauge() -> void:
	var gx := HEAT_GAUGE_RECT.position.x
	var gy := HEAT_GAUGE_RECT.position.y
	var gw := HEAT_GAUGE_RECT.size.x
	var gh := HEAT_GAUGE_RECT.size.y

	var in_green := (_active_joint != -1 and _heat >= _zone_min and _heat <= _zone_max)
	var in_burn := (_active_joint != -1 and _heat > _zone_max)

	var frame_col := Color("#475263")
	if _flash_timer > 0.0:
		frame_col = _flash_col
	elif in_green:
		frame_col = Color("#39D98A")
	elif in_burn:
		frame_col = Color("#FF3B4E")
	elif _active_joint != -1:
		frame_col = Color("#E09F3E")

	draw_pixel_box(HEAT_GAUGE_RECT, frame_col, Color("#111621"))

	var inner_x := gx + 2
	var inner_y := gy + 2
	var inner_w := gw - 4
	var inner_h := gh - 4

	var x_zmin := inner_x + roundi(_zone_min * float(inner_w))
	var x_zmax := inner_x + roundi(_zone_max * float(inner_w))
	var cold_w := maxi(1, x_zmin - inner_x)
	var green_w := maxi(2, x_zmax - x_zmin)
	var burn_w := maxi(1, (inner_x + inner_w) - x_zmax)

	# Cold zone (left)
	draw_rect(Rect2(inner_x, inner_y, cold_w, inner_h), Color("#141923"))
	draw_rect(Rect2(inner_x, inner_y, cold_w, 1), Color("#2A313D"))

	# Green solder target zone (middle-right)
	var green_fill := Color("#1E4635") if in_green else Color("#142C22")
	draw_rect(Rect2(x_zmin, inner_y, green_w, inner_h), green_fill)
	draw_rect(Rect2(x_zmin, inner_y, green_w, 2), Color("#39D98A"))
	draw_rect(Rect2(x_zmin, inner_y + inner_h - 2, green_w, 2), Color("#39D98A"))
	draw_rect(Rect2(x_zmin, inner_y, 2, inner_h), Color("#39D98A"))
	draw_rect(Rect2(x_zmax - 2, inner_y, 2, inner_h), Color("#39D98A"))

	# Burn danger zone (right)
	draw_rect(Rect2(x_zmax, inner_y, burn_w, inner_h), Color("#351018"))
	draw_rect(Rect2(x_zmax, inner_y, burn_w, 2), Color("#FF3B4E"))
	draw_rect(Rect2(x_zmax, inner_y + inner_h - 2, burn_w, 2), Color("#FF3B4E"))

	# Live heat fill bar & crisp pixel needle
	var clamped_heat := clampf(_heat, 0.0, 1.0)
	var needle_x := clampi(inner_x + roundi(clamped_heat * float(inner_w - 1)), inner_x, inner_x + inner_w - 1)
	if _active_joint != -1 and clamped_heat > 0.005:
		var fill_col := Color("#E09F3E")
		if in_green:
			fill_col = Color("#39D98A")
		elif in_burn:
			fill_col = Color("#FF3B4E")
		var fill_w := maxi(1, needle_x - inner_x)
		draw_rect(Rect2(inner_x, inner_y + 4, fill_w, inner_h - 8), fill_col)

	var needle_col := Color("#E8ECF2")
	if in_green:
		needle_col = Color("#39D98A")
	elif in_burn:
		needle_col = Color("#FF3B4E")
	elif _active_joint != -1:
		needle_col = Color("#F4C95D")

	draw_rect(Rect2(needle_x - 1, gy - 1, 3, 3), needle_col)
	draw_rect(Rect2(needle_x, gy + 1, 1, gh - 2), needle_col)
	draw_rect(Rect2(needle_x - 1, gy + gh - 2, 3, 3), needle_col)


func _draw_circuit_board() -> void:
	var bx := BOARD_RECT.position.x
	var by := BOARD_RECT.position.y
	var bw := BOARD_RECT.size.x
	var bh := BOARD_RECT.size.y

	var board_border := _flash_col if _flash_timer > 0.0 else Color("#2A313D")
	draw_rect(Rect2(bx + 2, by + 2, bw, bh), Color("#060910"))
	draw_pixel_box(BOARD_RECT, board_border, Color("#0E1D1B"))

	# Corner PCB brass mounting holes
	for pt in [
		Vector2i(bx + 4, by + 4),
		Vector2i(bx + bw - 8, by + 4),
		Vector2i(bx + 4, by + bh - 8),
		Vector2i(bx + bw - 8, by + bh - 8)
	]:
		draw_rect(Rect2(pt.x, pt.y, 4, 4), Color("#8C621F"))
		draw_rect(Rect2(pt.x + 1, pt.y + 1, 2, 2), Color("#0B1020"))

	# Decorative PCB bus traces connecting the 3 joints
	var p0 := _joint_pad_center(0)
	var p1 := _joint_pad_center(1)
	var p2 := _joint_pad_center(2)

	var trace_01_col := Color("#39D98A") if (_joint_sealed[0] and _joint_sealed[1]) else Color("#1D3D35")
	var trace_12_col := Color("#39D98A") if (_joint_sealed[1] and _joint_sealed[2]) else Color("#1D3D35")
	draw_pixel_cable(Vector2i(bx + 4, p0.y), Vector2i(p0.x - 14, p0.y), Color("#39D98A") if _joint_sealed[0] else Color("#1D3D35"), 2)
	draw_pixel_cable(Vector2i(p0.x + 14, p0.y), Vector2i(p1.x - 14, p0.y), trace_01_col, 2)
	draw_pixel_cable(Vector2i(p1.x - 14, p0.y), Vector2i(p1.x - 14, p1.y), trace_01_col, 2)
	draw_pixel_cable(Vector2i(p1.x + 14, p1.y), Vector2i(p2.x - 14, p1.y), trace_12_col, 2)
	draw_pixel_cable(Vector2i(p2.x - 14, p1.y), Vector2i(p2.x - 14, p2.y), trace_12_col, 2)
	draw_pixel_cable(Vector2i(p2.x + 14, p2.y), Vector2i(bx + bw - 4, p2.y), Color("#39D98A") if _joint_sealed[2] else Color("#1D3D35"), 2)

	# Small decorative IC chips on PCB background
	draw_pixel_box(Rect2i(bx + 18, by + 10, 22, 12), Color("#2A313D"), Color("#12161F"))
	draw_pixel_box(Rect2i(bx + bw - 42, by + bh - 20, 24, 12), Color("#2A313D"), Color("#12161F"))

	# 3 interactive solder joint pads
	for i in range(_joint_count):
		_draw_solder_joint(i)


func _draw_solder_joint(idx: int) -> void:
	var r := JOINT_RECTS[idx]
	var c := _joint_pad_center(idx)
	var sealed := _joint_sealed[idx]
	var is_active := (_active_joint == idx)
	var burn_flash := (_joint_burn_flash[idx] > 0.0)
	var pulse_on := (fmod(_pulse_accum, 0.32) < 0.16)

	var frame_col := Color("#2A313D")
	var pad_bg := Color("#121D1B")
	if sealed:
		frame_col = Color("#39D98A")
		pad_bg = Color("#142820")
	elif burn_flash:
		frame_col = Color("#FF3B4E")
		pad_bg = Color("#351018")
	elif is_active:
		if _heat >= _zone_min and _heat <= _zone_max:
			frame_col = Color("#39D98A")
		elif _heat > _zone_max:
			frame_col = Color("#FF3B4E")
		else:
			frame_col = Color("#E09F3E")
		pad_bg = Color("#1C222B")
	elif pulse_on:
		frame_col = Color("#8C621F")

	draw_pixel_box(r, frame_col, pad_bg)

	# Copper traces entering left and right of pad
	draw_rect(Rect2(r.position.x + 2, c.y - 2, 14, 4), Color("#8C621F"))
	draw_rect(Rect2(r.position.x + r.size.x - 16, c.y - 2, 14, 4), Color("#8C621F"))

	# Outer copper ring around solder pad (28x28 visual pad inside 60x76 hitbox)
	var pad_box := Rect2i(c.x - 14, c.y - 14, 28, 28)
	var copper_col := Color("#39D98A") if sealed else (Color("#FF3B4E") if burn_flash else Color("#E09F3E"))
	draw_pixel_box(pad_box, copper_col, Color("#0B1020"))
	draw_pixel_box(Rect2i(c.x - 11, c.y - 11, 22, 22), copper_col.darkened(0.35), Color("#141923"))

	if sealed:
		# Smooth shiny silver-tin solder dome
		draw_pixel_box(Rect2i(c.x - 8, c.y - 8, 16, 16), Color("#8A95A6"), Color("#C9D1DC"))
		draw_rect(Rect2(c.x - 5, c.y - 5, 6, 4), Color("#E8ECF2"))
		draw_rect(Rect2(c.x - 2, c.y - 2, 4, 4), Color("#39D98A"))
	else:
		# Broken split leads with dark crack gap
		draw_rect(Rect2(c.x - 10, c.y - 3, 7, 6), Color("#8A95A6"))
		draw_rect(Rect2(c.x + 3, c.y - 3, 7, 6), Color("#8A95A6"))
		draw_rect(Rect2(c.x - 2, c.y - 5, 4, 10), Color("#0B1020"))
		# Tiny crack / heat glow in center
		if is_active:
			var glow_col := Color("#39D98A") if (_heat >= _zone_min and _heat <= _zone_max) else (
				Color("#FF3B4E") if _heat > _zone_max else Color("#F4C95D")
			)
			var bead_half := clampi(roundi(_heat * 7.0), 1, 7)
			draw_rect(Rect2(c.x - bead_half, c.y - bead_half, bead_half * 2, bead_half * 2), glow_col)
			if pulse_on:
				draw_rect(Rect2(c.x - 9, c.y - 9, 2, 2), Color("#F4C95D"))
				draw_rect(Rect2(c.x + 7, c.y + 7, 2, 2), Color("#F4C95D"))
		elif burn_flash:
			draw_rect(Rect2(c.x - 6, c.y - 6, 12, 12), Color("#351018"))
			draw_rect(Rect2(c.x - 3, c.y - 3, 6, 6), Color("#FF3B4E"))
		else:
			var crack_col := Color("#FF4D4D") if pulse_on else Color("#8F1D2C")
			draw_rect(Rect2(c.x - 1, c.y - 3, 2, 6), crack_col)

	# Bottom status bar inside joint card
	var ind_col := Color("#39D98A") if sealed else (Color("#FF3B4E") if burn_flash else (Color("#F4C95D") if is_active else Color("#475263")))
	draw_rect(Rect2(r.position.x + 10, r.position.y + r.size.y - 10, r.size.x - 20, 4), ind_col)


func _draw_soldering_iron() -> void:
	var tip_pt := Vector2i(214, 54)
	if _active_joint != -1:
		tip_pt = _joint_pad_center(_active_joint)

	var is_heating := (_active_joint != -1)
	var tip_col := Color("#8A95A6")
	if is_heating:
		if _heat >= _zone_min and _heat <= _zone_max:
			tip_col = Color("#39D98A")
		elif _heat > _zone_max:
			tip_col = Color("#FF3B4E")
		else:
			tip_col = Color("#F4C95D")

	# Diagonal pixel soldering iron extending up-right from tip_pt
	var shaft_end := Vector2i(tip_pt.x + 14, tip_pt.y - 18)
	var grip_end := Vector2i(tip_pt.x + 26, tip_pt.y - 34)

	# Dark outline pass
	draw_pixel_cable(tip_pt, shaft_end, Color("#060910"), 5)
	draw_pixel_cable(shaft_end, grip_end, Color("#060910"), 8)

	# Metallic barrel & insulated handle
	draw_pixel_cable(shaft_end, grip_end, Color("#2A313D"), 6)
	draw_pixel_cable(shaft_end, grip_end - Vector2i(2, -2), Color("#E09F3E"), 2)
	draw_pixel_cable(tip_pt + Vector2i(3, -4), shaft_end, Color("#C9D1DC"), 3)

	# Heated soldering tip touching pad
	draw_pixel_cable(tip_pt, tip_pt + Vector2i(4, -5), tip_col, 3)
	draw_rect(Rect2(tip_pt.x - 1, tip_pt.y - 1, 3, 3), Color("#E8ECF2") if is_heating else tip_col)
