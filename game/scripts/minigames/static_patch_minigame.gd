extends "res://scripts/minigames/base_minigame.gd"

const FILM_RECT := Rect2i(14, 22, 220, 138)
const SCENE_RECT := Rect2i(18, 35, 212, 112)
const SPAWN_ZONE := Rect2i(36, 46, 176, 90)
const MIN_LEAK_DIST := 44.0

const STATE_PENDING := 0
const STATE_ACTIVE := 1
const STATE_SEALED := 2

var _rng := RandomNumberGenerator.new()
var _leak_count: int = 6
var _growth_rate: float = 0.34
var _spawn_interval: float = 0.78
var _motor_upgraded: bool = false

var _leaks: Array[Dictionary] = []
var _next_spawn_idx: int = 0
var _spawn_timer: float = 0.15
var _sealed_count: int = 0

var _pulse_accum: float = 0.0
var _patch_flash: float = 0.0
var _overflow_flash: float = 0.0
var _overflow_idx: int = -1
var _warn_prompt_active: bool = false


func _on_setup(cfg: Dictionary) -> void:
	_rng.randomize()
	_leak_count = maxi(1, int(cfg.get("leak_count", 6)))
	_growth_rate = maxf(0.10, float(cfg.get("growth_rate", 0.34)))
	_spawn_interval = maxf(0.20, float(cfg.get("spawn_interval", 0.78)))
	_motor_upgraded = bool(cfg.get("motor_upgraded", false))

	_next_spawn_idx = 0
	_spawn_timer = 0.15
	_sealed_count = 0
	_pulse_accum = 0.0
	_patch_flash = 0.0
	_overflow_flash = 0.0
	_overflow_idx = -1
	_warn_prompt_active = false

	_leaks.clear()
	var pts := _generate_leak_points(_leak_count)
	for pt in pts:
		_leaks.append({
			"pos": pt,
			"state": STATE_PENDING,
			"growth": 0.08,
			"seal_growth": 0.0,
			"seed": _rng.randi_range(0, 9999)
		})


func _generate_leak_points(count: int) -> Array[Vector2i]:
	var min_x := SPAWN_ZONE.position.x
	var max_x := SPAWN_ZONE.position.x + SPAWN_ZONE.size.x
	var min_y := SPAWN_ZONE.position.y
	var max_y := SPAWN_ZONE.position.y + SPAWN_ZONE.size.y

	for _attempt in range(24):
		var chosen: Array[Vector2i] = []
		for _i in range(count):
			var placed := false
			for _try in range(180):
				var cx := _rng.randi_range(min_x, max_x)
				var cy := _rng.randi_range(min_y, max_y)
				var cand := Vector2i(cx, cy)
				if _is_far_enough(cand, chosen, MIN_LEAK_DIST):
					chosen.append(cand)
					placed = true
					break
			if not placed:
				break
		if chosen.size() == count:
			return chosen

	# Deterministic staggered 3x2 fallback inside SPAWN_ZONE (pairwise dist >= 44 px)
	var base_pts: Array[Vector2i] = [
		Vector2i(min_x + 16, min_y + 18),
		Vector2i(min_x + 88, min_y + 18),
		Vector2i(min_x + 160, min_y + 18),
		Vector2i(min_x + 16, min_y + 72),
		Vector2i(min_x + 88, min_y + 72),
		Vector2i(min_x + 160, min_y + 72)
	]
	for i in range(base_pts.size()):
		var jx := _rng.randi_range(-4, 4)
		var jy := _rng.randi_range(-4, 4)
		base_pts[i] = Vector2i(
			clampi(base_pts[i].x + jx, min_x, max_x),
			clampi(base_pts[i].y + jy, min_y, max_y)
		)
	for i in range(base_pts.size() - 1, 0, -1):
		var k := _rng.randi_range(0, i)
		var tmp := base_pts[i]
		base_pts[i] = base_pts[k]
		base_pts[k] = tmp

	var result: Array[Vector2i] = []
	for i in range(count):
		if i < base_pts.size():
			result.append(base_pts[i])
		else:
			result.append(Vector2i(_rng.randi_range(min_x, max_x), _rng.randi_range(min_y, max_y)))
	return result


func _is_far_enough(cand: Vector2i, existing: Array[Vector2i], min_dist: float) -> bool:
	var min_dist_sq := min_dist * min_dist
	for pt in existing:
		var dx := float(cand.x - pt.x)
		var dy := float(cand.y - pt.y)
		if (dx * dx + dy * dy) < min_dist_sq:
			return false
	return true


func _on_start() -> void:
	emit_prompt_key("MG_STATIC_HINT", Color("#FF4D4D"))
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_accum += delta
	if _patch_flash > 0.0:
		_patch_flash = maxf(0.0, _patch_flash - delta)
	if _overflow_flash > 0.0:
		_overflow_flash = maxf(0.0, _overflow_flash - delta)

	if not is_finished:
		if _next_spawn_idx < _leaks.size():
			if _count_active_leaks() == 0 and _spawn_timer > 0.16:
				_spawn_timer = 0.16
			_spawn_timer -= delta
			while _spawn_timer <= 0.0 and _next_spawn_idx < _leaks.size():
				_leaks[_next_spawn_idx]["state"] = STATE_ACTIVE
				_leaks[_next_spawn_idx]["growth"] = 0.08
				_next_spawn_idx += 1
				_spawn_timer += _spawn_interval
				AudioManager.play_tape_tick()

		var has_warn := false
		for i in range(_leaks.size()):
			if int(_leaks[i]["state"]) != STATE_ACTIVE:
				continue
			var g := float(_leaks[i]["growth"]) + _growth_rate * delta
			_leaks[i]["growth"] = g
			if g >= 1.0:
				_trigger_overflow(i)
				queue_redraw()
				return
			if g >= 0.72:
				has_warn = true

		if has_warn and not _warn_prompt_active:
			_warn_prompt_active = true
			emit_prompt_key("MG_STATIC_WARN", Color("#FF3B4E"))
		elif not has_warn and _warn_prompt_active:
			_warn_prompt_active = false

	queue_redraw()


func _count_active_leaks() -> int:
	var c := 0
	for leak in _leaks:
		if int(leak["state"]) == STATE_ACTIVE:
			c += 1
	return c


func _get_highest_active_growth() -> float:
	var max_g := 0.0
	for leak in _leaks:
		if int(leak["state"]) == STATE_ACTIVE:
			max_g = maxf(max_g, float(leak["growth"]))
	return max_g


func _trigger_overflow(leak_idx: int) -> void:
	_leaks[leak_idx]["growth"] = 1.0
	_overflow_idx = leak_idx
	_overflow_flash = 0.34
	AudioManager.play_anomaly_buzz()
	AudioManager.play_result_tone(false)
	AudioManager.haptic_error()
	report_mistake()
	emit_prompt_key("MG_STATIC_FAIL", Color("#FF3B4E"))
	complete_minigame(false, 0.0, 0.30)


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_try_seal_at(st.position)
			accept_event()
	elif event is InputEventScreenDrag:
		pass
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_try_seal_at(mb.position)
			accept_event()
	elif event is InputEventMouseMotion:
		pass


func _try_seal_at(tap_pos: Vector2) -> void:
	if is_finished:
		return

	var best_idx := -1
	var best_dist_sq := 999999.0
	for i in range(_leaks.size()):
		if int(_leaks[i]["state"]) != STATE_ACTIVE:
			continue
		var pt := _leaks[i]["pos"] as Vector2i
		var g := float(_leaks[i]["growth"])
		var half := maxi(18, roundi(12.0 + g * 14.0))
		var hit_rect := Rect2(pt.x - half, pt.y - half, half * 2, half * 2)
		if hit_rect.has_point(tap_pos):
			var dx := tap_pos.x - float(pt.x)
			var dy := tap_pos.y - float(pt.y)
			var d2 := dx * dx + dy * dy
			if d2 < best_dist_sq:
				best_dist_sq = d2
				best_idx = i

	if best_idx == -1:
		return

	var sealed_growth := float(_leaks[best_idx]["growth"])
	_leaks[best_idx]["state"] = STATE_SEALED
	_leaks[best_idx]["seal_growth"] = sealed_growth
	_sealed_count += 1
	_patch_flash = 0.14
	AudioManager.play_btn_click()
	AudioManager.play_tape_tick()
	AudioManager.haptic_light()

	if _sealed_count >= _leaks.size():
		AudioManager.play_result_tone(true)
		emit_prompt_key("MG_STATIC_DONE", Color("#39D98A"))
		var margin_sum := 0.0
		for leak in _leaks:
			margin_sum += clampf(1.0 - float(leak.get("seal_growth", 0.5)), 0.0, 1.0)
		var avg_margin := margin_sum / float(maxi(1, _leaks.size()))
		var score := clampf(0.45 + avg_margin * 0.65, 0.45, 1.0)
		complete_minigame(true, score, 0.26)
	else:
		if _get_highest_active_growth() >= 0.72:
			_warn_prompt_active = true
			emit_prompt_key("MG_STATIC_WARN", Color("#FF3B4E"))
		else:
			_warn_prompt_active = false
			emit_prompt_key("MG_STATIC_SEALED", Color("#39D98A"), {
				"cur": str(_sealed_count),
				"total": str(_leaks.size())
			})

	queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))

	_draw_top_hud(w)
	_draw_film_frame()
	_draw_leaks()


func _draw_top_hud(w: int) -> void:
	for i in range(_leak_count):
		var lit := (i < _sealed_count)
		draw_pixel_box(
			Rect2i(14 + i * 11, 6, 8, 8),
			Color("#39D98A") if lit else Color("#2A313D"),
			Color("#163026") if lit else Color("#12161F")
		)
		if lit:
			draw_rect(Rect2(16 + i * 11, 8, 4, 4), Color("#39D98A"))

	var high_g := _get_highest_active_growth()
	if _overflow_idx != -1:
		high_g = 1.0
	var pct := clampi(roundi(high_g * 100.0), 0, 100)
	var stat_col := Color("#C9D1DC")
	if _overflow_idx != -1 or pct >= 72:
		stat_col = Color("#FF3B4E")
	elif pct >= 45:
		stat_col = Color("#E09F3E")
	elif _sealed_count >= _leak_count:
		stat_col = Color("#39D98A")

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var stat_txt := GameState.tr_fmt("MG_STATIC_STATS", {
			"cur": str(_sealed_count),
			"total": str(_leak_count),
			"pct": str(pct)
		})
		var tw := int(font.get_string_size(stat_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := maxi(84, w - 14 - tw)
		draw_string(font, Vector2(tx, 14), stat_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, stat_col)


func _draw_film_frame() -> void:
	var fx := FILM_RECT.position.x
	var fy := FILM_RECT.position.y
	var fw := FILM_RECT.size.x
	var fh := FILM_RECT.size.y

	var border_col := Color("#475263")
	if _overflow_flash > 0.0 or _overflow_idx != -1:
		border_col = Color("#FF3B4E")
	elif _patch_flash > 0.0 or (is_finished and _sealed_count >= _leak_count):
		border_col = Color("#39D98A")

	draw_pixel_box(FILM_RECT, border_col, Color("#12161F"))

	# Top & bottom film sprocket rails
	draw_rect(Rect2(fx + 2, fy + 2, fw - 4, 10), Color("#181C24"))
	draw_rect(Rect2(fx + 2, fy + fh - 12, fw - 4, 10), Color("#181C24"))
	for sx in range(fx + 6, fx + fw - 8, 14):
		draw_rect(Rect2(sx, fy + 4, 7, 5), Color("#0B1020"))
		draw_rect(Rect2(sx, fy + fh - 9, 7, 5), Color("#0B1020"))

	# Dark pixel-noir dream scene inside sprocket frame
	var sx0 := SCENE_RECT.position.x
	var sy0 := SCENE_RECT.position.y
	var sw0 := SCENE_RECT.size.x
	var sh0 := SCENE_RECT.size.y
	draw_pixel_box(SCENE_RECT, Color("#2A313D"), Color("#0D1322"))

	# Atmospheric nocturnal dream silhouette (window / skyline / horizon)
	draw_rect(Rect2(sx0 + 2, sy0 + 68, sw0 - 4, sh0 - 70), Color("#121B2E"))
	draw_rect(Rect2(sx0 + 18, sy0 + 46, 26, 24), Color("#151F35"))
	draw_rect(Rect2(sx0 + 54, sy0 + 34, 20, 36), Color("#151F35"))
	draw_rect(Rect2(sx0 + 136, sy0 + 42, 30, 28), Color("#151F35"))
	draw_rect(Rect2(sx0 + 174, sy0 + 52, 22, 18), Color("#151F35"))
	# Faint dream doorway silhouette in center
	draw_pixel_box(Rect2i(sx0 + 94, sy0 + 36, 24, 34), Color("#233252"), Color("#11192B"))
	draw_rect(Rect2(sx0 + 112, sy0 + 52, 2, 2), Color("#3E5C76"))

	# Subtle CRT scanlines across scene
	for ly in range(sy0 + 4, sy0 + sh0 - 3, 6):
		draw_rect(Rect2(sx0 + 2, ly, sw0 - 4, 1), Color("#11192C"))

	if _motor_upgraded:
		draw_pixel_box(Rect2i(sx0 + 4, sy0 + 4, 8, 6), Color("#39D98A"), Color("#142820"))
		draw_rect(Rect2(sx0 + 6, sy0 + 6, 4, 2), Color("#39D98A"))

	# Red static overflow burst
	if _overflow_idx != -1 or _overflow_flash > 0.0:
		var burst_col := Color("#FF3B4E") if (int(_pulse_accum * 24.0) % 2 == 0) else Color("#FF4D4D")
		for row_y in range(sy0 + 4, sy0 + sh0 - 4, 5):
			var bar_x := sx0 + 4 + ((row_y * 19 + int(_pulse_accum * 120.0)) % 96)
			var bar_w := 24 + ((row_y * 7) % 64)
			bar_w = mini(bar_w, (sx0 + sw0 - 4) - bar_x)
			if bar_w > 0:
				draw_rect(Rect2(bar_x, row_y, bar_w, 2), burst_col)


func _draw_leaks() -> void:
	for i in range(_leaks.size()):
		var leak := _leaks[i]
		var st := int(leak["state"])
		if st == STATE_PENDING:
			continue
		var pt := leak["pos"] as Vector2i
		if st == STATE_SEALED:
			_draw_sealed_patch(pt)
		else:
			_draw_active_crack(pt, float(leak["growth"]), int(leak["seed"]), i == _overflow_idx)


func _draw_sealed_patch(pt: Vector2i) -> void:
	var px := pt.x - 8
	var py := pt.y - 8
	draw_pixel_box(Rect2i(px, py, 16, 16), Color("#39D98A"), Color("#142820"))
	# Stitched cross-thread pixels
	for step_i in range(-5, 6, 2):
		draw_rect(Rect2(pt.x + step_i, pt.y + step_i, 2, 2), Color("#39D98A"))
		draw_rect(Rect2(pt.x + step_i, pt.y - step_i - 1, 2, 2), Color("#39D98A"))
	draw_rect(Rect2(pt.x - 2, pt.y - 2, 4, 4), Color("#E8ECF2"))


func _draw_active_crack(pt: Vector2i, growth: float, seed: int, is_overflow: bool) -> void:
	var col := Color("#D4A5FF")
	if is_overflow or growth >= 0.72:
		col = Color("#FF3B4E")
	elif growth >= 0.45:
		col = Color("#E09F3E")

	var span := maxi(5, roundi(5.0 + growth * 15.0))
	var core_r := maxi(2, roundi(2.0 + growth * 5.0))

	# Dark void tear center
	draw_rect(Rect2(pt.x - core_r, pt.y - core_r, core_r * 2, core_r * 2), Color("#060910"))

	# Jagged pixel void crack arms
	var dir_x := 1 if (seed % 2 == 0) else -1
	var dir_y := 1 if ((seed / 3) % 2 == 0) else -1
	draw_pixel_cable(pt, Vector2i(pt.x + dir_x * span, pt.y - dir_y * int(span / 2)), col, 2)
	draw_pixel_cable(pt, Vector2i(pt.x - dir_x * int(span * 3 / 4), pt.y + dir_y * span), col, 2)
	draw_pixel_cable(pt, Vector2i(pt.x + dir_x * int(span / 2), pt.y + dir_y * int(span * 3 / 4)), Color("#E8ECF2"), 1)
	draw_pixel_cable(pt, Vector2i(pt.x - dir_x * span, pt.y - dir_y * int(span / 3)), col, 1)

	# Static snow specks around growing crack
	var flicker := int(_pulse_accum * 16.0) + seed
	for k in range(3):
		var sx := pt.x + (((flicker + k * 13) % (span * 2 + 1)) - span)
		var sy := pt.y + (((flicker + k * 29) % (span * 2 + 1)) - span)
		draw_rect(Rect2(sx, sy, 2, 1), col)

	# Warning reticle corner brackets
	var blink_on := (growth < 0.72) or (fmod(_pulse_accum, 0.24) < 0.14)
	if blink_on or is_overflow:
		var r := clampi(roundi(10.0 + growth * 12.0), 10, 22)
		var bl := 5
		draw_rect(Rect2(pt.x - r, pt.y - r, bl, 1), col)
		draw_rect(Rect2(pt.x - r, pt.y - r, 1, bl), col)
		draw_rect(Rect2(pt.x + r - bl + 1, pt.y - r, bl, 1), col)
		draw_rect(Rect2(pt.x + r, pt.y - r, 1, bl), col)
		draw_rect(Rect2(pt.x - r, pt.y + r, bl, 1), col)
		draw_rect(Rect2(pt.x - r, pt.y + r - bl + 1, 1, bl), col)
		draw_rect(Rect2(pt.x + r - bl + 1, pt.y + r, bl, 1), col)
		draw_rect(Rect2(pt.x + r, pt.y + r - bl + 1, 1, bl), col)
