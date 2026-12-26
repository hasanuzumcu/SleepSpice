extends Control

const COL_SPARK_CYAN := Color("#78E8FF")
const COL_SPARK_PINK := Color("#FF7AD9")
const COL_SPARK_CORE := Color("#F2FAFF")
const COL_VIGNETTE_OUTER := Color("#FF3B4E")
const COL_VIGNETTE_INNER := Color("#8F1D2C")

var _sparks: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _vignette_timer: float = 0.0
var _vignette_duration: float = 0.20
var _vignette_intensity: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func clear_fx() -> void:
	_sparks.clear()
	_flashes.clear()
	_vignette_timer = 0.0
	_vignette_intensity = 0.0
	queue_redraw()


func spawn_sparks(origin: Vector2, count: int = 16, spread_x: float = 18.0, spread_y: float = 8.0) -> void:
	var n: int = clampi(count, 4, 32)
	for i in range(n):
		var ox: float = origin.x + _rng.randf_range(-spread_x, spread_x)
		var oy: float = origin.y + _rng.randf_range(-spread_y, spread_y)
		var ang: float = _rng.randf_range(-PI * 0.92, -PI * 0.08)
		var spd: float = _rng.randf_range(28.0, 74.0)
		var col: Color = COL_SPARK_CYAN if (i % 2 == 0) else COL_SPARK_PINK
		if i % 7 == 0:
			col = COL_SPARK_CORE
		_sparks.append({
			"pos": Vector2(ox, oy),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - _rng.randf_range(6.0, 18.0)),
			"elapsed": 0.0,
			"dur": _rng.randf_range(0.32, 0.54),
			"size": 2 if (i % 3 == 0) else 1,
			"col": col
		})
	queue_redraw()


func trigger_red_vignette(duration: float = 0.20, intensity: float = 0.36) -> void:
	_vignette_duration = maxf(0.08, duration)
	_vignette_timer = maxf(_vignette_timer, _vignette_duration)
	_vignette_intensity = maxf(_vignette_intensity, clampf(intensity, 0.12, 0.55))
	queue_redraw()


func trigger_action_flash(rect: Rect2i, col: Color, duration: float = 0.14) -> void:
	_flashes.append({
		"rect": rect,
		"col": col,
		"elapsed": 0.0,
		"dur": maxf(0.06, duration)
	})
	queue_redraw()


func _process(delta: float) -> void:
	if _sparks.is_empty() and _flashes.is_empty() and _vignette_timer <= 0.0:
		return

	if _vignette_timer > 0.0:
		_vignette_timer = maxf(0.0, _vignette_timer - delta)
		if _vignette_timer <= 0.0:
			_vignette_intensity = 0.0

	if not _sparks.is_empty():
		var next_sparks: Array[Dictionary] = []
		for sp in _sparks:
			var el: float = float(sp["elapsed"]) + delta
			var dur: float = float(sp["dur"])
			if el < dur:
				var vel: Vector2 = sp["vel"] as Vector2
				vel.y += 155.0 * delta
				vel.x *= maxf(0.0, 1.0 - delta * 1.4)
				var pos: Vector2 = (sp["pos"] as Vector2) + vel * delta
				sp["vel"] = vel
				sp["pos"] = pos
				sp["elapsed"] = el
				next_sparks.append(sp)
		_sparks = next_sparks

	if not _flashes.is_empty():
		var next_flashes: Array[Dictionary] = []
		for fl in _flashes:
			var el: float = float(fl["elapsed"]) + delta
			var dur: float = float(fl["dur"])
			if el < dur:
				fl["elapsed"] = el
				next_flashes.append(fl)
		_flashes = next_flashes

	queue_redraw()


func _draw() -> void:
	var w: int = int(size.x)
	var h: int = int(size.y)

	# Action confirmation pixel flashes
	for fl in _flashes:
		var r: Rect2i = fl["rect"] as Rect2i
		var col: Color = fl["col"] as Color
		var ratio: float = 1.0 - clampf(float(fl["elapsed"]) / maxf(0.01, float(fl["dur"])), 0.0, 1.0)
		var fill_col: Color = Color(col.r, col.g, col.b, 0.24 * ratio)
		var border_col: Color = Color(col.r, col.g, col.b, 0.85 * ratio)
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, r.size.y), fill_col)
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), border_col)
		draw_rect(Rect2(r.position.x, r.position.y + r.size.y - 1, r.size.x, 1), border_col)
		draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), border_col)
		draw_rect(Rect2(r.position.x + r.size.x - 1, r.position.y, 1, r.size.y), border_col)

	# Stepped pixel red warning vignette around screen edges
	if _vignette_timer > 0.0 and _vignette_intensity > 0.0:
		var v_ratio: float = clampf(_vignette_timer / maxf(0.01, _vignette_duration), 0.0, 1.0)
		var outer_a: float = _vignette_intensity * v_ratio
		var inner_a: float = _vignette_intensity * 0.48 * v_ratio
		var c_out: Color = Color(COL_VIGNETTE_OUTER.r, COL_VIGNETTE_OUTER.g, COL_VIGNETTE_OUTER.b, outer_a)
		var c_in: Color = Color(COL_VIGNETTE_INNER.r, COL_VIGNETTE_INNER.g, COL_VIGNETTE_INNER.b, inner_a)

		# 2px outer red border
		draw_rect(Rect2(0, 0, w, 2), c_out)
		draw_rect(Rect2(0, h - 2, w, 2), c_out)
		draw_rect(Rect2(0, 2, 2, h - 4), c_out)
		draw_rect(Rect2(w - 2, 2, 2, h - 4), c_out)

		# 4px inner stepped crimson frame
		draw_rect(Rect2(2, 2, w - 4, 4), c_in)
		draw_rect(Rect2(2, h - 6, w - 4, 4), c_in)
		draw_rect(Rect2(2, 6, 4, h - 12), c_in)
		draw_rect(Rect2(w - 6, 6, 4, h - 12), c_in)

		# Corner stepped pixel blocks
		draw_rect(Rect2(6, 6, 5, 5), c_in)
		draw_rect(Rect2(w - 11, 6, 5, 5), c_in)
		draw_rect(Rect2(6, h - 11, 5, 5), c_in)
		draw_rect(Rect2(w - 11, h - 11, 5, 5), c_in)

	# Crisp neon pixel spark particles
	for sp in _sparks:
		var pos: Vector2 = sp["pos"] as Vector2
		var vel: Vector2 = sp["vel"] as Vector2
		var col: Color = sp["col"] as Color
		var sz: int = int(sp["size"])
		var life_left: float = 1.0 - clampf(float(sp["elapsed"]) / maxf(0.01, float(sp["dur"])), 0.0, 1.0)
		var px: int = roundi(pos.x)
		var py: int = roundi(pos.y)
		var draw_col: Color = Color(col.r, col.g, col.b, clampf(life_left * 1.35, 0.0, 1.0))
		draw_rect(Rect2(px, py, sz, sz), draw_col)
		if life_left > 0.35 and vel.length_squared() > 900.0:
			var tx: int = px - clampi(roundi(vel.x * 0.03), -2, 2)
			var ty: int = py - clampi(roundi(vel.y * 0.03), -2, 2)
			draw_rect(Rect2(tx, ty, 1, 1), Color(col.r, col.g, col.b, draw_col.a * 0.45))
