extends "res://scripts/minigames/base_minigame.gd"

const PROGRESS_BAR_RECT := Rect2i(18, 6, 212, 12)
const HEAD_RECT := Rect2i(34, 42, 180, 82)
const CLEAN_ZONE := Rect2i(46, 50, 156, 66)

var _rng := RandomNumberGenerator.new()
var _scrub_radius: float = 20.0
var _scrub_power: float = 0.042

var _grime_cells: Array[Dictionary] = []
var _dragging: bool = false
var _swab_pos: Vector2 = Vector2(124.0, 138.0)
var _last_pos: Vector2 = Vector2(124.0, 138.0)
var _scrub_tick_accum: float = 0.0
var _swab_smudge: float = 0.0
var _pulse_accum: float = 0.0


func _on_setup(cfg: Dictionary) -> void:
	_rng.randomize()
	_scrub_radius = maxf(10.0, float(cfg.get("scrub_radius", 20.0)))
	_scrub_power = maxf(0.01, float(cfg.get("scrub_power", 0.042)))

	_grime_cells.clear()
	_dragging = false
	_swab_pos = Vector2(124.0, 138.0)
	_last_pos = _swab_pos
	_scrub_tick_accum = 0.0
	_swab_smudge = 0.0
	_pulse_accum = 0.0

	# 4x4 staggered grid across CLEAN_ZONE with small random integer jitter
	var min_gx := CLEAN_ZONE.position.x + 8
	var max_gx := CLEAN_ZONE.position.x + CLEAN_ZONE.size.x - 8
	var min_gy := CLEAN_ZONE.position.y + 8
	var max_gy := CLEAN_ZONE.position.y + CLEAN_ZONE.size.y - 8

	for row in range(4):
		var stagger_x := -5 if (row % 2 == 0) else 5
		for col in range(4):
			var base_x := CLEAN_ZONE.position.x + 20 + col * 38 + stagger_x
			var base_y := CLEAN_ZONE.position.y + 9 + row * 16
			var gx := clampi(base_x + _rng.randi_range(-4, 4), min_gx, max_gx)
			var gy := clampi(base_y + _rng.randi_range(-3, 3), min_gy, max_gy)
			_grime_cells.append({
				"pos": Vector2i(gx, gy),
				"dirt": 1.0
			})


func _on_start() -> void:
	emit_prompt_key("MG_CLEAN_HINT", Color("#F4C95D"))


func _process(delta: float) -> void:
	_pulse_accum += delta
	if is_finished or _dragging:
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
		if _dragging:
			_on_pointer_move(mm.position)
			accept_event()


func _on_pointer_down(pos: Vector2) -> void:
	_dragging = true
	_swab_pos = pos
	_last_pos = pos
	AudioManager.play_btn_click()
	queue_redraw()


func _on_pointer_move(pos: Vector2) -> void:
	if not _dragging or is_finished:
		return

	var move_dist := pos.distance_to(_last_pos)
	_last_pos = pos
	_swab_pos = pos

	if move_dist > 0.4:
		var cleaned_amount := 0.0
		for i in range(_grime_cells.size()):
			var cell: Dictionary = _grime_cells[i]
			var dirt := float(cell["dirt"])
			if dirt <= 0.0:
				continue
			var cell_pos := Vector2(cell["pos"] as Vector2i)
			var dist := pos.distance_to(cell_pos)
			if dist <= _scrub_radius:
				var weight := clampf(1.0 - (dist / _scrub_radius) * 0.6, 0.35, 1.0)
				var next_dirt := maxf(0.0, dirt - move_dist * _scrub_power * weight)
				cleaned_amount += (dirt - next_dirt)
				cell["dirt"] = next_dirt

		var cleanliness := _compute_cleanliness()
		var all_low := _are_all_cells_clean()
		var pct := clampi(roundi(cleanliness * 100.0), 0, 100)

		if cleaned_amount > 0.0:
			_swab_smudge = minf(1.0, _swab_smudge + cleaned_amount * 0.14)
			_scrub_tick_accum += move_dist
			if _scrub_tick_accum >= 18.0:
				_scrub_tick_accum = fmod(_scrub_tick_accum, 18.0)
				if cleanliness < 0.985 and not all_low:
					AudioManager.play_tape_tick()
					AudioManager.haptic_light()
					emit_prompt_key("MG_CLEAN_PROGRESS", Color("#F4C95D"), {"pct": str(pct)})

		if cleanliness >= 0.985 or all_low:
			for cell in _grime_cells:
				cell["dirt"] = 0.0
			AudioManager.play_result_tone(true)
			AudioManager.haptic_light()
			emit_prompt_key("MG_CLEAN_DONE", Color("#39D98A"))
			complete_minigame(true, 1.0, 0.26)

	queue_redraw()


func _on_pointer_up() -> void:
	_dragging = false
	queue_redraw()


func _compute_cleanliness() -> float:
	if _grime_cells.is_empty():
		return 1.0
	var total_dirt := 0.0
	for cell in _grime_cells:
		total_dirt += float(cell["dirt"])
	return clampf(1.0 - (total_dirt / float(_grime_cells.size())), 0.0, 1.0)


func _are_all_cells_clean() -> bool:
	for cell in _grime_cells:
		if float(cell["dirt"]) > 0.02:
			return false
	return true


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	var cleanliness := _compute_cleanliness()
	_draw_progress_bar(cleanliness)
	_draw_transport_and_head(cleanliness)
	_draw_grime_cells()
	_draw_cotton_swab()


func _draw_progress_bar(cleanliness: float) -> void:
	var rx := PROGRESS_BAR_RECT.position.x
	var ry := PROGRESS_BAR_RECT.position.y
	var rw := PROGRESS_BAR_RECT.size.x
	var rh := PROGRESS_BAR_RECT.size.y

	var done := is_finished or cleanliness >= 0.985
	var border_col := Color("#39D98A") if done else Color("#475263")
	draw_pixel_box(PROGRESS_BAR_RECT, border_col, Color("#12161F"))

	var fill_w := roundi(float(rw - 2) * cleanliness)
	if fill_w > 0:
		var fill_col := Color("#39D98A") if done else Color("#F4C95D")
		draw_rect(Rect2(rx + 1, ry + 1, fill_w, rh - 2), fill_col)
		for sx in range(rx + 6, rx + 1 + fill_w, 8):
			draw_rect(Rect2(sx, ry + 1, 1, rh - 2), Color("#1A1F28"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var pct := clampi(roundi(cleanliness * 100.0), 0, 100)
		var txt := tr("MG_CLEAN_DONE") if is_finished else GameState.tr_fmt("MG_CLEAN_PROGRESS", {"pct": str(pct)})
		var tw := int(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := rx + int((rw - tw) / 2)
		draw_rect(Rect2(tx - 3, ry + 1, tw + 6, rh - 2), Color(0.05, 0.07, 0.12, 0.80))
		var tcol := Color("#39D98A") if done else Color("#E8ECF2")
		draw_string(font, Vector2(tx, ry + 9), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


func _draw_transport_and_head(cleanliness: float) -> void:
	var hx := HEAD_RECT.position.x
	var hy := HEAD_RECT.position.y
	var hw := HEAD_RECT.size.x
	var hh := HEAD_RECT.size.y

	# Subtle magnetic tape ribbon entering from left and right rollers
	draw_rect(Rect2(0, 74, hx, 18), Color("#221711"))
	draw_rect(Rect2(0, 76, hx, 14), Color("#38271D"))
	draw_rect(Rect2(hx + hw, 74, int(size.x) - (hx + hw), 18), Color("#221711"))
	draw_rect(Rect2(hx + hw, 76, int(size.x) - (hx + hw), 14), Color("#38271D"))

	# Left & right metallic tape guide rollers
	for rx in [14, 222]:
		draw_rect(Rect2(rx + 1, 55, 12, 56), Color("#060910"))
		draw_pixel_box(Rect2i(rx, 54, 12, 56), Color("#475263"), Color("#8A95A6"))
		draw_rect(Rect2(rx + 2, 56, 3, 52), Color("#C9D1DC"))
		draw_rect(Rect2(rx + 8, 56, 2, 52), Color("#5E697A"))
		draw_pixel_box(Rect2i(rx + 2, 50, 8, 4), Color("#475263"), Color("#2A313D"))
		draw_pixel_box(Rect2i(rx + 2, 110, 8, 4), Color("#475263"), Color("#2A313D"))

	# Top mounting bridge
	draw_pixel_box(Rect2i(hx + 22, hy - 8, hw - 44, 9), Color("#475263"), Color("#2A313D"))
	for sx in [hx + 30, hx + hw - 34]:
		draw_rect(Rect2(sx, hy - 5, 4, 4), Color("#8A95A6"))
		draw_rect(Rect2(sx + 1, hy - 4, 2, 2), Color("#0B1020"))

	# Copper coil base beneath read head
	var base_y := hy + hh - 1
	draw_pixel_box(Rect2i(hx + 10, base_y, hw - 20, 15), Color("#475263"), Color("#181C24"))
	for coil_x in [hx + 22, hx + hw - 64]:
		draw_pixel_box(Rect2i(coil_x, base_y + 2, 42, 11), Color("#8C621F"), Color("#E09F3E"))
		for rib_x in range(coil_x + 3, coil_x + 39, 4):
			draw_rect(Rect2(rib_x, base_y + 3, 1, 9), Color("#8C621F"))
		draw_rect(Rect2(coil_x + 1, base_y + 3, 40, 2), Color("#F4C95D"))

	# Drop shadow & metallic read head housing
	draw_rect(Rect2(hx + 2, hy + 2, hw, hh), Color("#060910"))
	draw_pixel_box(HEAD_RECT, Color("#475263"), Color("#8A95A6"))

	# Bevel highlights on metallic steel face
	draw_rect(Rect2(hx + 1, hy + 1, hw - 2, 3), Color("#C9D1DC"))
	draw_rect(Rect2(hx + 1, hy + 1, 3, hh - 2), Color("#C9D1DC"))
	draw_rect(Rect2(hx + 2, hy + hh - 4, hw - 4, 3), Color("#5E697A"))
	draw_rect(Rect2(hx + hw - 4, hy + 2, 3, hh - 4), Color("#5E697A"))

	# Brushed contact face (CLEAN_ZONE)
	draw_pixel_box(CLEAN_ZONE, Color("#5E697A"), Color("#9BA5B6"))
	draw_rect(Rect2(CLEAN_ZONE.position.x + 2, CLEAN_ZONE.position.y + 8, CLEAN_ZONE.size.x - 4, 4), Color("#C9D1DC"))
	draw_rect(Rect2(CLEAN_ZONE.position.x + 2, CLEAN_ZONE.position.y + 38, CLEAN_ZONE.size.x - 4, 2), Color("#C9D1DC"))

	# 2px center magnetic gap slit
	var slit_x := hx + int(hw / 2) - 1
	draw_rect(Rect2(slit_x - 1, hy + 4, 1, hh - 8), Color("#C9D1DC"))
	draw_rect(Rect2(slit_x, hy + 4, 2, hh - 8), Color("#0B1020"))
	draw_rect(Rect2(slit_x + 2, hy + 4, 1, hh - 8), Color("#5E697A"))

	# Pixel gleam crosses at 100% cleanliness
	if is_finished or cleanliness >= 0.985:
		var gleam_col := Color("#E8ECF2") if fmod(_pulse_accum, 0.4) < 0.2 else Color("#39D98A")
		for gp in [
			Vector2i(64, 62),
			Vector2i(104, 98),
			Vector2i(146, 66),
			Vector2i(184, 94)
		]:
			draw_rect(Rect2(gp.x - 3, gp.y, 7, 1), gleam_col)
			draw_rect(Rect2(gp.x, gp.y - 3, 1, 7), gleam_col)
			draw_rect(Rect2(gp.x - 1, gp.y - 1, 3, 3), Color("#E8ECF2"))


func _draw_grime_cells() -> void:
	for cell in _grime_cells:
		var d := float(cell["dirt"])
		if d <= 0.01:
			continue
		var p := cell["pos"] as Vector2i
		var scale_f := sqrt(clampf(d, 0.0, 1.0))

		var w1 := maxi(2, roundi(22.0 * scale_f))
		var h1 := maxi(2, roundi(14.0 * scale_f))
		draw_rect(Rect2(p.x - int(w1 / 2), p.y - int(h1 / 2), w1, h1), Color("#8C621F"))

		var w2 := maxi(1, roundi(16.0 * scale_f))
		var h2 := maxi(1, roundi(10.0 * scale_f))
		draw_rect(Rect2(p.x - int(w2 / 2), p.y - int(h2 / 2), w2, h2), Color("#38271D"))

		if d > 0.15:
			var w3 := maxi(1, roundi(9.0 * scale_f))
			var h3 := maxi(1, roundi(6.0 * scale_f))
			draw_rect(Rect2(p.x - int(w3 / 2), p.y - int(h3 / 2), w3, h3), Color("#1C150A"))

		if d > 0.4:
			var off_x := maxi(3, roundi(9.0 * scale_f))
			var off_y := maxi(2, roundi(5.0 * scale_f))
			draw_rect(Rect2(p.x - off_x, p.y - off_y, 2, 2), Color("#38271D"))
			draw_rect(Rect2(p.x + off_x - 1, p.y + off_y - 1, 2, 2), Color("#8C621F"))


func _draw_cotton_swab() -> void:
	var sx := clampi(roundi(_swab_pos.x), 8, int(size.x) - 8)
	var sy := clampi(roundi(_swab_pos.y), 24, int(size.y) - 8)

	# Stick extending downward-right from the cotton swab head
	var stick_start := Vector2i(sx + 1, sy + 7)
	var stick_end := Vector2i(sx + 11, sy + 28)
	draw_pixel_cable(stick_start, stick_end, Color("#475263"), 4)
	draw_pixel_cable(stick_start, stick_end, Color("#C9D1DC"), 2)

	# 12x16 cotton tip centered at rounded _swab_pos
	var tip_x := sx - 6
	var tip_y := sy - 8
	draw_rect(Rect2(tip_x, tip_y, 12, 16), Color("#475263"))
	draw_rect(Rect2(tip_x + 1, tip_y + 1, 10, 14), Color("#C9D1DC"))
	draw_rect(Rect2(tip_x + 1, tip_y + 1, 8, 12), Color("#E8ECF2"))

	# Subtle oxide smudge pixels accumulated as dirt is picked up
	if _swab_smudge > 0.12:
		draw_rect(Rect2(sx - 3, sy - 4, 2, 2), Color("#8C621F"))
		draw_rect(Rect2(sx + 1, sy - 1, 2, 2), Color("#8C621F"))
	if _swab_smudge > 0.40:
		draw_rect(Rect2(sx - 2, sy - 2, 3, 2), Color("#38271D"))
		draw_rect(Rect2(sx + 1, sy + 2, 2, 2), Color("#8C621F"))
	if _swab_smudge > 0.72:
		draw_rect(Rect2(sx - 1, sy - 5, 2, 2), Color("#1C150A"))
		draw_rect(Rect2(sx - 4, sy + 1, 2, 2), Color("#38271D"))

	# Active scrub corner brackets when dragging
	if _dragging:
		var brk_col := Color("#F4C95D")
		draw_rect(Rect2(tip_x - 2, tip_y - 2, 3, 1), brk_col)
		draw_rect(Rect2(tip_x - 2, tip_y - 2, 1, 3), brk_col)
		draw_rect(Rect2(tip_x + 11, tip_y - 2, 3, 1), brk_col)
		draw_rect(Rect2(tip_x + 13, tip_y - 2, 1, 3), brk_col)
		draw_rect(Rect2(tip_x - 2, tip_y + 17, 3, 1), brk_col)
		draw_rect(Rect2(tip_x - 2, tip_y + 15, 1, 3), brk_col)
		draw_rect(Rect2(tip_x + 11, tip_y + 17, 3, 1), brk_col)
		draw_rect(Rect2(tip_x + 13, tip_y + 15, 1, 3), brk_col)
