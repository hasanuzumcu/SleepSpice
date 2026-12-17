extends "res://scripts/minigames/base_minigame.gd"

const TENSION_BAR_RECT := Rect2i(18, 6, 212, 12)
const CASSETTE_RECT := Rect2i(26, 22, 196, 96)
const REEL_CENTER := Vector2(124.0, 80.0)
const DEADZONE_RADIUS := 10.0
const RATCHET_STEP_RAD := PI / 6.0
const MAX_TAPE_SAG_PX := 38.0

var _target_turns: float = 3.0
var _target_radians: float = 3.0 * TAU
var _wind_speed_mult: float = 1.0

var _accum_radians: float = 0.0
var _ccw_accum: float = 0.0
var _last_ratchet_step: int = 0
var _reel_angle: float = 0.0

var _dragging: bool = false
var _waiting_deadzone_exit: bool = false
var _prev_angle: float = 0.0
var _pointer_pos: Vector2 = Vector2(124.0, 44.0)

var _pulse_accum: float = 0.0
var _cw_warn_timer: float = 0.0


func _on_setup(cfg: Dictionary) -> void:
	_target_turns = maxf(1.0, float(cfg.get("target_turns", 3.0)))
	_target_radians = _target_turns * TAU
	_wind_speed_mult = clampf(float(cfg.get("wind_speed_mult", 1.0)), 0.5, 2.5)

	_accum_radians = 0.0
	_ccw_accum = 0.0
	_last_ratchet_step = 0
	_reel_angle = -PI * 0.35
	_dragging = false
	_waiting_deadzone_exit = false
	_prev_angle = 0.0
	_pointer_pos = REEL_CENTER + Vector2(cos(_reel_angle), sin(_reel_angle)) * 36.0
	_pulse_accum = 0.0
	_cw_warn_timer = 0.0


func _on_start() -> void:
	emit_prompt_key("MG_REWIND_HINT", Color("#F4C95D"))


func _process(delta: float) -> void:
	_pulse_accum += delta
	if _cw_warn_timer > 0.0:
		_cw_warn_timer = maxf(0.0, _cw_warn_timer - delta)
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
		var sd := event as InputEventScreenDrag
		_on_pointer_move(sd.position)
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
		var mm := event as InputEventMouseMotion
		if _dragging or _waiting_deadzone_exit:
			_on_pointer_move(mm.position)
			accept_event()


func _on_pointer_down(pos: Vector2) -> void:
	_pointer_pos = pos
	if pos.distance_to(REEL_CENTER) >= DEADZONE_RADIUS:
		_dragging = true
		_waiting_deadzone_exit = false
		_prev_angle = atan2(pos.y - REEL_CENTER.y, pos.x - REEL_CENTER.x)
		AudioManager.play_btn_click()
	else:
		_dragging = false
		_waiting_deadzone_exit = true
	queue_redraw()


func _on_pointer_move(pos: Vector2) -> void:
	if is_finished:
		return
	_pointer_pos = pos
	var dist := pos.distance_to(REEL_CENTER)

	if _waiting_deadzone_exit:
		if dist >= DEADZONE_RADIUS:
			_waiting_deadzone_exit = false
			_dragging = true
			_prev_angle = atan2(pos.y - REEL_CENTER.y, pos.x - REEL_CENTER.x)
			AudioManager.play_btn_click()
		queue_redraw()
		return

	if not _dragging or dist < DEADZONE_RADIUS:
		return

	var cur_angle := atan2(pos.y - REEL_CENTER.y, pos.x - REEL_CENTER.x)
	var delta_angle := clampf(wrapf(cur_angle - _prev_angle, -PI, PI), -0.85, 0.85)
	_prev_angle = cur_angle

	# Clockwise in Godot 2D (+Y down) is delta_angle > 0.0
	if delta_angle > 0.0:
		_accum_radians = minf(_target_radians, _accum_radians + delta_angle * _wind_speed_mult)
		_ccw_accum = 0.0
		_reel_angle = wrapf(_reel_angle + delta_angle, 0.0, TAU)
	else:
		_accum_radians = maxf(0.0, _accum_radians + delta_angle * 0.25)
		_reel_angle = wrapf(_reel_angle + delta_angle * 0.25, 0.0, TAU)
		_ccw_accum += absf(delta_angle)
		if _ccw_accum >= 0.9:
			emit_prompt_key("MG_REWIND_CW", Color("#E09F3E"))
			AudioManager.play_tape_tick()
			_ccw_accum = 0.0
			_cw_warn_timer = 0.45

	var ratio := clampf(_accum_radians / maxf(0.001, _target_radians), 0.0, 1.0)
	var pct := clampi(roundi(ratio * 100.0), 0, 100)
	var ratchet_step := int(floor(_accum_radians / RATCHET_STEP_RAD))
	if ratchet_step != _last_ratchet_step:
		var advanced := (ratchet_step > _last_ratchet_step)
		_last_ratchet_step = ratchet_step
		if advanced and _accum_radians < _target_radians:
			AudioManager.play_tape_tick()
			AudioManager.haptic_light()
			emit_prompt_key("MG_REWIND_PROGRESS", Color("#39D98A"), {"pct": str(pct)})

	if _accum_radians >= _target_radians:
		AudioManager.play_result_tone(true)
		AudioManager.haptic_light()
		emit_prompt_key("MG_REWIND_DONE", Color("#39D98A"))
		complete_minigame(true, 1.0, 0.26)

	queue_redraw()


func _on_pointer_up() -> void:
	_dragging = false
	_waiting_deadzone_exit = false
	queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	var ratio := clampf(_accum_radians / maxf(0.001, _target_radians), 0.0, 1.0)
	_draw_tension_bar(ratio)
	_draw_loose_tape(ratio)
	_draw_cassette_shell(ratio)
	_draw_cw_pixel_arrows(ratio)
	_draw_pencil_and_crank(ratio)


func _draw_tension_bar(ratio: float) -> void:
	var rx := TENSION_BAR_RECT.position.x
	var ry := TENSION_BAR_RECT.position.y
	var rw := TENSION_BAR_RECT.size.x
	var rh := TENSION_BAR_RECT.size.y

	var border_col := Color("#39D98A") if ratio >= 0.99 else (Color("#E09F3E") if _cw_warn_timer > 0.0 else Color("#475263"))
	draw_pixel_box(TENSION_BAR_RECT, border_col, Color("#12161F"))

	var fill_w := roundi(float(rw - 2) * ratio)
	if fill_w > 0:
		var fill_col := Color("#39D98A") if ratio >= 0.99 else (Color("#F4C95D") if ratio >= 0.5 else Color("#E09F3E"))
		draw_rect(Rect2(rx + 1, ry + 1, fill_w, rh - 2), fill_col)
		for sx in range(rx + 6, rx + 1 + fill_w, 8):
			draw_rect(Rect2(sx, ry + 1, 1, rh - 2), Color("#1A1F28"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var pct := clampi(roundi(ratio * 100.0), 0, 100)
		var txt := tr("MG_REWIND_DONE") if is_finished else GameState.tr_fmt("MG_REWIND_PROGRESS", {"pct": str(pct)})
		var tw := int(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := rx + int((rw - tw) / 2)
		draw_rect(Rect2(tx - 3, ry + 1, tw + 6, rh - 2), Color(0.05, 0.07, 0.12, 0.80))
		var tcol := Color("#39D98A") if ratio >= 0.99 else Color("#E8ECF2")
		draw_string(font, Vector2(tx, ry + 9), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


func _draw_cassette_shell(ratio: float) -> void:
	var cx := CASSETTE_RECT.position.x
	var cy := CASSETTE_RECT.position.y
	var cw := CASSETTE_RECT.size.x
	var ch := CASSETTE_RECT.size.y

	# Drop shadow and outer shell
	draw_rect(Rect2(cx + 2, cy + 2, cw, ch), Color("#060910"))
	var shell_border := Color("#39D98A") if is_finished else Color("#475263")
	draw_pixel_box(CASSETTE_RECT, shell_border, Color("#1D2330"))
	draw_rect(Rect2(cx + 2, cy + 2, cw - 4, 2), Color("#2B3344"))

	# Top cassette label plate
	draw_pixel_box(Rect2i(cx + 12, cy + 6, cw - 24, 15), Color("#2A313D"), Color("#141923"))
	draw_rect(Rect2(cx + 14, cy + 8, cw - 28, 3), Color("#E09F3E"))
	draw_rect(Rect2(cx + 14, cy + 13, cw - 28, 2), Color("#38271D"))
	draw_rect(Rect2(cx + 14, cy + 17, 46, 2), Color("#F4C95D"))

	# Corner screws
	for sc in [
		Vector2i(cx + 4, cy + 4),
		Vector2i(cx + cw - 7, cy + 4),
		Vector2i(cx + 4, cy + ch - 7),
		Vector2i(cx + cw - 7, cy + ch - 7)
	]:
		draw_rect(Rect2(sc.x, sc.y, 3, 3), Color("#475263"))
		draw_rect(Rect2(sc.x + 1, sc.y + 1, 1, 1), Color("#0B1020"))

	# Recessed cassette window
	draw_pixel_box(Rect2i(cx + 24, cy + 25, cw - 48, 58), Color("#2A313D"), Color("#0B1020"))

	# Left & right tape guide spools inside window corners
	for side_x in [cx + 42, cx + cw - 42]:
		_draw_pixel_disk(side_x, 80, 9, Color("#2A313D"))
		_draw_pixel_disk(side_x, 80, 6, Color("#12161F"))
		draw_rect(Rect2(side_x - 2, 78, 4, 4), Color("#475263"))

	# Bottom cassette bridge & exit guides
	draw_pixel_box(Rect2i(cx + 30, cy + ch - 12, cw - 60, 12), Color("#2A313D"), Color("#141822"))
	for gx in [64, 184]:
		draw_rect(Rect2(gx - 3, cy + ch - 8, 6, 6), Color("#8A95A6"))
		draw_rect(Rect2(gx - 1, cy + ch - 6, 2, 2), Color("#0B1020"))

	# Growing magnetic tape spool around REEL_CENTER (124, 80)
	var rcx := int(REEL_CENTER.x)
	var rcy := int(REEL_CENTER.y)
	var spool_r := 15 + roundi(ratio * 13.0)
	_draw_pixel_disk(rcx, rcy, spool_r, Color("#38271D"))
	_draw_pixel_ring(rcx, rcy, spool_r, Color("#593F2E"))
	if spool_r >= 20:
		_draw_pixel_ring(rcx, rcy, spool_r - 4, Color("#4A3426"))

	# Rotating 6-tooth pixel hub
	_draw_pixel_disk(rcx, rcy, 12, Color("#475263"))
	_draw_pixel_disk(rcx, rcy, 10, Color("#C9D1DC"))
	_draw_pixel_disk(rcx, rcy, 6, Color("#181C24"))

	for i in range(6):
		var a := _reel_angle + float(i) * (TAU / 6.0)
		var tx := rcx + roundi(cos(a) * 8.0)
		var ty := rcy + roundi(sin(a) * 8.0)
		draw_rect(Rect2(tx - 1, ty - 1, 3, 3), Color("#E8ECF2"))
		var nx := rcx + roundi(cos(a) * 12.0)
		var ny := rcy + roundi(sin(a) * 12.0)
		draw_rect(Rect2(nx - 1, ny - 1, 2, 2), Color("#F4C95D") if _dragging else Color("#8A95A6"))


func _draw_loose_tape(ratio: float) -> void:
	var sag := (1.0 - ratio) * MAX_TAPE_SAG_PX
	var left_x := 64
	var right_x := 184
	var top_y := 118
	var segs := 12

	var prev_pt := Vector2i(left_x, top_y)
	for i in range(1, segs + 1):
		var u := float(i) / float(segs)
		var px := left_x + roundi(float(right_x - left_x) * u)
		var curve := 4.0 * u * (1.0 - u)
		var py := top_y + roundi(sag * curve)
		py = clampi(py, 118, 163)
		var cur_pt := Vector2i(px, py)

		draw_pixel_cable(prev_pt, cur_pt, Color("#060910"), 5)
		draw_pixel_cable(prev_pt, cur_pt, Color("#38271D"), 3)
		draw_pixel_cable(prev_pt + Vector2i(0, -1), cur_pt + Vector2i(0, -1), Color("#593F2E"), 1)
		prev_pt = cur_pt


func _draw_cw_pixel_arrows(ratio: float) -> void:
	var rcx := int(REEL_CENTER.x)
	var rcy := int(REEL_CENTER.y)
	var blink := (fmod(_pulse_accum, 0.6) < 0.3)

	var active_col := Color("#39D98A") if ratio >= 0.99 else (
		Color("#E09F3E") if _cw_warn_timer > 0.0 else (Color("#F4C95D") if blink else Color("#8C621F"))
	)
	var dim_col := Color("#475263")

	# Dashed pixel orbit track
	for step_i in range(24):
		var ang := float(step_i) * (TAU / 24.0)
		var ox := rcx + roundi(cos(ang) * 36.0)
		var oy := rcy + roundi(sin(ang) * 36.0)
		draw_rect(Rect2(ox, oy, 1, 1), Color("#475263"))

	# Four clockwise directional pixel arrows around the reel (right-down, left-down, left-up, right-up)
	# Top-right -> down-right
	_draw_pixel_arrow(rcx + 36, rcy - 18, Vector2i(0, 1), active_col if not _dragging else dim_col)
	# Bottom-left -> up-left
	_draw_pixel_arrow(rcx - 36, rcy + 18, Vector2i(0, -1), active_col if not _dragging else dim_col)
	# Top -> right
	_draw_pixel_arrow(rcx - 6, rcy - 36, Vector2i(1, 0), active_col)
	# Bottom -> left
	_draw_pixel_arrow(rcx + 6, rcy + 36, Vector2i(-1, 0), active_col)


func _draw_pixel_arrow(px: int, py: int, dir: Vector2i, col: Color) -> void:
	if dir.x != 0:
		# Horizontal stem + head
		draw_rect(Rect2(px - 3, py, 7, 1), col)
		var tip_x := px + dir.x * 4
		draw_rect(Rect2(tip_x, py, 1, 1), col)
		draw_rect(Rect2(tip_x - dir.x, py - 1, 1, 3), col)
		draw_rect(Rect2(tip_x - dir.x * 2, py - 2, 1, 5), col)
	else:
		# Vertical stem + head
		draw_rect(Rect2(px, py - 3, 1, 7), col)
		var tip_y := py + dir.y * 4
		draw_rect(Rect2(px, tip_y, 1, 1), col)
		draw_rect(Rect2(px - 1, tip_y - dir.y, 3, 1), col)
		draw_rect(Rect2(px - 2, tip_y - dir.y * 2, 5, 1), col)


func _draw_pencil_and_crank(ratio: float) -> void:
	var dir := Vector2(cos(_reel_angle), sin(_reel_angle))
	var perp := Vector2(-dir.y, dir.x)

	# Pixel-art hexagonal yellow/amber pencil extending from hub center as crank handle
	# Pass 1: 1px dark outline so diagonal steps never clip inner facets
	for step_i in range(4, 36):
		var base := REEL_CENTER + dir * float(step_i)
		var half_w := 1 if step_i < 7 else 2
		for w_off in range(-half_w - 1, half_w + 2):
			var pt := base + perp * float(w_off)
			draw_rect(Rect2(roundi(pt.x), roundi(pt.y), 1, 1), Color("#0B1020"))

	# Pass 2: Hexagonal shaft facets, ferrule, and red eraser
	for step_i in range(4, 36):
		var base := REEL_CENTER + dir * float(step_i)
		var half_w := 1 if step_i < 7 else 2
		for w_off in range(-half_w, half_w + 1):
			var pt := base + perp * float(w_off)
			var ix := roundi(pt.x)
			var iy := roundi(pt.y)

			var col := Color("#E09F3E")
			if step_i < 6:
				col = Color("#2A313D")
			elif step_i < 10:
				col = Color("#D9B382") if w_off <= 0 else Color("#8C621F")
			elif step_i < 28:
				# 3 hexagonal shaft facets
				if w_off < 0:
					col = Color("#F4C95D")
				elif w_off == 0:
					col = Color("#E09F3E")
				else:
					col = Color("#8C621F")
			elif step_i < 31:
				# Metal ferrule
				col = Color("#E8ECF2") if w_off <= 0 else Color("#8A95A6")
			else:
				# Pink/red eraser
				col = Color("#FF4D4D") if w_off <= 0 else Color("#B82E3A")

			draw_rect(Rect2(ix, iy, 1, 1), col)

	# Orbiting crank indicator around the pencil eraser grip
	var crank_pos := REEL_CENTER + dir * 36.0
	var kx := roundi(crank_pos.x)
	var ky := roundi(crank_pos.y)
	var ind_col := Color("#39D98A") if ratio >= 0.99 else (Color("#E8ECF2") if _dragging else Color("#F4C95D"))
	draw_pixel_box(Rect2i(kx - 5, ky - 5, 10, 10), ind_col, Color(0.05, 0.07, 0.12, 0.45))
	draw_rect(Rect2(kx - 1, ky - 1, 2, 2), ind_col)


func _draw_pixel_disk(cx: int, cy: int, radius: int, col: Color) -> void:
	for dy in range(-radius, radius + 1):
		var dx := int(floor(sqrt(maxf(0.0, float(radius * radius - dy * dy)))))
		draw_rect(Rect2(cx - dx, cy + dy, dx * 2 + 1, 1), col)


func _draw_pixel_ring(cx: int, cy: int, radius: int, col: Color) -> void:
	for i in range(48):
		var a := float(i) * (TAU / 48.0)
		var px := cx + roundi(cos(a) * float(radius))
		var py := cy + roundi(sin(a) * float(radius))
		draw_rect(Rect2(px, py, 1, 1), col)
