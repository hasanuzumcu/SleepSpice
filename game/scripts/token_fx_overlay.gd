extends Control

const SleepTokenIconScript := preload("res://scripts/sleep_token_icon.gd")

const COL_BLUE := Color("#78E8FF")
const COL_PINK := Color("#FF7AD9")
const COL_WHITE := Color("#E8ECF2")
const COL_OUTLINE := Color("#0B1020")

var _earn_tokens: Array[Dictionary] = []
var _spend_tokens: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _floaters: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _trail_accum: float = 0.0


func _ready() -> void:
	_rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func clear_fx() -> void:
	_earn_tokens.clear()
	_spend_tokens.clear()
	_motes.clear()
	_floaters.clear()
	queue_redraw()


func play_earn_fx(
	total_amount: int,
	start_pos: Vector2,
	target_pos: Vector2,
	on_step_arrived: Callable = Callable()
) -> void:
	if total_amount <= 0:
		return

	var token_count := clampi(4 + int(total_amount >= 32) + int(total_amount >= 48), 4, 6)
	var base_chunk := int(total_amount / token_count)
	var rem := total_amount % token_count

	AudioManager.play_token_chime(0.96)

	for i in range(token_count):
		var chunk := base_chunk + (1 if i < rem else 0)
		var spread_x := _rng.randf_range(-28.0, 28.0)
		var spread_y := _rng.randf_range(-10.0, 8.0)
		var p0 := start_pos + Vector2(spread_x * 0.45, spread_y * 0.4)
		var mid := p0.lerp(target_pos, 0.45) + Vector2(spread_x, _rng.randf_range(-18.0, 12.0))
		_earn_tokens.append({
			"p0": p0,
			"ctrl": mid,
			"p2": target_pos,
			"pos": p0,
			"delay": float(i) * 0.065,
			"elapsed": 0.0,
			"dur": 0.54,
			"chunk": chunk,
			"index": i,
			"is_last": (i == token_count - 1),
			"callback": on_step_arrived,
			"shimmer": i % 4
		})

	_floaters.append({
		"text": "+%d" % total_amount,
		"pos": start_pos + Vector2(0.0, -10.0),
		"vel_y": -23.0,
		"elapsed": 0.0,
		"dur": 0.95,
		"is_spend": false
	})
	queue_redraw()


func play_spend_fx(cost: int, anchor_pos: Vector2) -> void:
	if cost <= 0:
		return

	AudioManager.play_token_spend()

	var count := 4 if cost >= 100 else 3
	for i in range(count):
		var vx := _rng.randf_range(-24.0, 24.0)
		var vy := _rng.randf_range(-34.0, -20.0)
		_spend_tokens.append({
			"pos": anchor_pos + Vector2(float(i - 1) * 4.0, -2.0),
			"vel": Vector2(vx, vy),
			"elapsed": 0.0,
			"dur": 0.52,
			"shimmer": i % 4
		})

	for k in range(6):
		_motes.append({
			"pos": anchor_pos + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-4.0, 4.0)),
			"vel": Vector2(_rng.randf_range(-26.0, 26.0), _rng.randf_range(-32.0, -6.0)),
			"elapsed": 0.0,
			"dur": 0.36,
			"size": 1 if (k % 2 == 0) else 2,
			"col": COL_PINK if (k % 2 == 0) else COL_BLUE
		})

	_floaters.append({
		"text": "-%d" % cost,
		"pos": anchor_pos + Vector2(-8.0, -6.0),
		"vel_y": -21.0,
		"elapsed": 0.0,
		"dur": 0.65,
		"is_spend": true
	})
	queue_redraw()


func _process(delta: float) -> void:
	if _earn_tokens.is_empty() and _spend_tokens.is_empty() and _motes.is_empty() and _floaters.is_empty():
		return

	_trail_accum += delta
	var spawn_trail := false
	if _trail_accum >= 0.05:
		_trail_accum = fmod(_trail_accum, 0.05)
		spawn_trail = true

	var next_earn: Array[Dictionary] = []
	for tok in _earn_tokens:
		var delay := float(tok["delay"])
		if delay > 0.0:
			tok["delay"] = delay - delta
			next_earn.append(tok)
			continue

		var elapsed := float(tok["elapsed"]) + delta
		tok["elapsed"] = elapsed
		var dur := float(tok["dur"])
		var t := clampf(elapsed / dur, 0.0, 1.0)
		var ease_t := t * t * (3.0 - 2.0 * t)
		var p0 := tok["p0"] as Vector2
		var ctrl := tok["ctrl"] as Vector2
		var p2 := tok["p2"] as Vector2
		var q0 := p0.lerp(ctrl, ease_t)
		var q1 := ctrl.lerp(p2, ease_t)
		var pos := q0.lerp(q1, ease_t)
		tok["pos"] = pos
		tok["shimmer"] = int(floor(elapsed / 0.09)) % 4

		if spawn_trail and t < 0.92:
			_motes.append({
				"pos": pos + Vector2(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-2.0, 2.0)),
				"vel": Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(4.0, 12.0)),
				"elapsed": 0.0,
				"dur": 0.24,
				"size": 1 if (int(tok["index"]) % 2 == 0) else 2,
				"col": COL_BLUE if (int(tok["shimmer"]) % 2 == 0) else COL_PINK
			})

		if t >= 1.0:
			var idx := int(tok["index"])
			AudioManager.play_token_chime(1.02 + float(idx) * 0.04)
			for m in range(4):
				var ang := float(m) * (TAU / 4.0) + 0.4
				_motes.append({
					"pos": p2,
					"vel": Vector2(cos(ang), sin(ang)) * 24.0,
					"elapsed": 0.0,
					"dur": 0.22,
					"size": 2 if (m % 2 == 0) else 1,
					"col": COL_PINK if (m % 2 == 0) else COL_BLUE
				})
			var cb: Callable = tok["callback"]
			if cb.is_valid():
				cb.call(int(tok["chunk"]), bool(tok["is_last"]))
		else:
			next_earn.append(tok)
	_earn_tokens = next_earn

	var next_spend: Array[Dictionary] = []
	for st in _spend_tokens:
		var elapsed := float(st["elapsed"]) + delta
		var dur := float(st["dur"])
		if elapsed < dur:
			var vel := st["vel"] as Vector2
			vel.y += 190.0 * delta
			st["vel"] = vel
			st["pos"] = (st["pos"] as Vector2) + vel * delta
			st["elapsed"] = elapsed
			st["shimmer"] = int(floor(elapsed / 0.09)) % 4
			next_spend.append(st)
	_spend_tokens = next_spend

	var next_motes: Array[Dictionary] = []
	for mt in _motes:
		var elapsed := float(mt["elapsed"]) + delta
		var dur := float(mt["dur"])
		if elapsed < dur:
			mt["elapsed"] = elapsed
			mt["pos"] = (mt["pos"] as Vector2) + (mt["vel"] as Vector2) * delta
			next_motes.append(mt)
	_motes = next_motes

	var next_floaters: Array[Dictionary] = []
	for fl in _floaters:
		var elapsed := float(fl["elapsed"]) + delta
		var dur := float(fl["dur"])
		if elapsed < dur:
			fl["elapsed"] = elapsed
			var pos := fl["pos"] as Vector2
			pos.y += float(fl["vel_y"]) * delta
			fl["pos"] = pos
			next_floaters.append(fl)
	_floaters = next_floaters

	queue_redraw()


func _draw() -> void:
	for mt in _motes:
		var mp := mt["pos"] as Vector2
		var sz := int(mt["size"])
		draw_rect(Rect2(roundi(mp.x), roundi(mp.y), sz, sz), mt["col"] as Color)

	for tok in _earn_tokens:
		if float(tok["delay"]) > 0.0:
			continue
		var tp := tok["pos"] as Vector2
		var draw_pos := Vector2i(roundi(tp.x) - 5, roundi(tp.y) - 5)
		SleepTokenIconScript.draw_pixel_token(self, draw_pos, true, int(tok["shimmer"]), true)

	for st in _spend_tokens:
		var sp := st["pos"] as Vector2
		var draw_pos := Vector2i(roundi(sp.x) - 5, roundi(sp.y) - 5)
		SleepTokenIconScript.draw_pixel_token(self, draw_pos, true, int(st["shimmer"]), false)

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		for fl in _floaters:
			var txt := String(fl["text"])
			var fp := fl["pos"] as Vector2
			var tw := int(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
			var tx := roundi(fp.x) - int(tw / 2)
			var ty := roundi(fp.y)
			var col := COL_PINK if bool(fl["is_spend"]) else (
				COL_BLUE if (int(floor(float(fl["elapsed"]) * 8.0)) % 2 == 0) else COL_PINK
			)
			for ox in [-1, 0, 1]:
				for oy in [-1, 0, 1]:
					if ox != 0 or oy != 0:
						draw_string(font, Vector2(tx + ox, ty + oy), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, COL_OUTLINE)
			draw_string(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
