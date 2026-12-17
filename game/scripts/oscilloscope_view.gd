extends Control

const COLOR_STABLE := Color("#39D98A")
const COLOR_ANOMALY := Color("#FF3B4E")
const COLOR_PATCH := Color("#E09F3E")
const COLOR_ARCHIVE := Color("#D4A5FF")
const COLOR_GRID := Color("#152232")
const COLOR_BG := Color("#0B1020")

@onready var tag_label: Label = $OscTagLabel

var _frame_data: Dictionary = {}
var _is_tuned: bool = true
var _is_playing: bool = false
var _is_burned: bool = false
var _is_head_foggy: bool = false
var _phase: float = 0.0
var _accum: float = 0.0
var _flash_mode: String = ""
var _flash_timer: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_signal_state(frame_data: Dictionary, is_tuned: bool, is_playing: bool) -> void:
	_frame_data = frame_data
	_is_tuned = is_tuned
	_is_playing = is_playing
	_update_tag_label()
	queue_redraw()


func set_burned(burned: bool) -> void:
	_is_burned = burned
	_update_tag_label()
	queue_redraw()


func set_head_foggy(foggy: bool) -> void:
	_is_head_foggy = foggy
	_update_tag_label()
	queue_redraw()


func trigger_flash(mode: String) -> void:
	_flash_mode = mode
	_flash_timer = 0.28
	queue_redraw()


func _process(delta: float) -> void:
	var dirty := false
	_accum += delta
	var step_interval := 0.035 if _is_playing else 0.055
	if _accum >= step_interval:
		_accum = 0.0
		_phase += 0.45 if _is_playing else 0.28
		dirty = true

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_flash_mode = ""
		dirty = true

	if dirty:
		queue_redraw()


func _update_tag_label() -> void:
	if tag_label == null:
		return
	var tc := String(_frame_data.get("timecode", "00:00"))
	if _is_burned:
		tag_label.text = GameState.tr_fmt("OSC_BURNED", {"time": tc})
		tag_label.add_theme_color_override("font_color", COLOR_ANOMALY)
		return

	var intervention := String(_frame_data.get("intervention", "NONE"))
	if _is_head_foggy and intervention == "NONE" and not _is_burned:
		tag_label.text = GameState.tr_fmt("OSC_FOGGY", {"time": tc})
		tag_label.add_theme_color_override("font_color", Color("#F4C95D"))
		return

	var archived := bool(_frame_data.get("archived", false))
	var is_anom := bool(_frame_data.get("is_anomaly", false))
	var false_anom := bool(_frame_data.get("false_anomaly", false))

	var key := "OSC_STABLE"
	var col := COLOR_STABLE

	if intervention == "CUT":
		key = "OSC_CUT"
		col = Color("#8A95A6")
	elif intervention == "PATCH":
		key = "OSC_PATCHED"
		col = COLOR_STABLE
	elif not _is_tuned and (is_anom or false_anom):
		key = "OSC_DETUNED"
		col = COLOR_ANOMALY if false_anom else COLOR_PATCH
	elif is_anom:
		if archived:
			key = "OSC_COPIED"
			col = COLOR_ARCHIVE
		else:
			key = "OSC_ANOMALY"
			col = COLOR_ANOMALY
	elif archived:
		key = "OSC_COPIED"
		col = COLOR_ARCHIVE

	tag_label.text = GameState.tr_fmt(key, {"time": tc})
	tag_label.add_theme_color_override("font_color", col)


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)

	draw_rect(Rect2(0, 0, w, h), Color("#475263"))
	draw_rect(Rect2(1, 1, w - 2, h - 2), Color("#2A313D"))
	draw_rect(Rect2(4, 4, w - 8, h - 8), Color("#181C24"))

	var sx := 6
	var sy := 6
	var sw := w - 12
	var sh := h - 12
	draw_rect(Rect2(sx, sy, sw, sh), Color("#1A090D") if _is_burned else COLOR_BG)

	for gx in range(sx + 12, sx + sw, 16):
		draw_rect(Rect2(gx, sy + 1, 1, sh - 2), COLOR_GRID)
	for gy in range(sy + 10, sy + sh - 14, 14):
		draw_rect(Rect2(sx + 1, gy, sw - 2, 1), COLOR_GRID)

	var mid_y := sy + int((sh - 14) / 2) + 2
	var center_x := sx + int(sw / 2)
	draw_rect(Rect2(center_x, sy + 2, 1, sh - 16), Color("#233B4D"))

	var intervention := String(_frame_data.get("intervention", "NONE"))
	var is_anom := bool(_frame_data.get("is_anomaly", false))
	var false_anom := bool(_frame_data.get("false_anomaly", false))
	var archived := bool(_frame_data.get("archived", false))
	var frame_seed := int(_frame_data.get("seed", 1))

	for i in range(2, sw - 2):
		var px := sx + i
		var norm := float(i) / float(sw)
		var amp := 1
		var bar_col := COLOR_STABLE

		if _is_burned:
			amp = 1 if (i % 5 != 0) else 3
			bar_col = COLOR_ANOMALY
		elif _is_head_foggy and intervention == "NONE":
			var drift := sin(norm * 10.0 + _phase * 0.7) * 2.5 + cos(float(i * 13) + _phase * 1.9) * 1.5
			amp = clampi(roundi(absf(drift)) + (1 if i % 7 == 0 else 0), 1, 5)
			bar_col = Color("#F4C95D") if (i % 9 == 0) else Color("#8C621F")
		elif intervention == "CUT":
			var edge_dist := absf(norm - 0.5)
			amp = 1 if edge_dist < 0.36 else 2
			bar_col = Color("#475263") if edge_dist < 0.36 else COLOR_STABLE
		elif intervention == "PATCH":
			var wave := sin(norm * 14.0 + _phase + float(frame_seed)) * 6.0
			var env := 0.55 + 0.45 * sin(norm * PI)
			amp = max(1, roundi(absf(wave * env)))
			bar_col = COLOR_PATCH if (i % 11 == 0) else COLOR_STABLE
		elif is_anom or (not _is_tuned and false_anom):
			if norm < 0.34 and _is_tuned:
				var pre := sin(norm * 22.0 + _phase) * 5.0
				amp = max(1, roundi(absf(pre)))
				bar_col = COLOR_STABLE
			else:
				var hash_v := sin(float(i * 17 + frame_seed * 13) + _phase * 3.7)
				var burst := cos(float(i * 7) - _phase * 2.3)
				var env_a := 1.0 - minf(1.0, absf(norm - 0.60) * 2.1)
				amp = max(1, roundi(absf(hash_v * burst) * (22.0 * maxf(0.22, env_a))))
				bar_col = COLOR_ARCHIVE if (archived and i % 4 == 0) else COLOR_ANOMALY
		else:
			var detune_jitter := 0.0 if _is_tuned else sin(float(i * 23) + _phase * 4.0) * 3.0
			var calm := sin(norm * 16.0 + _phase + float(frame_seed) * 0.9) * 5.0
			var mod := cos(norm * 7.0 - _phase * 0.6) * 3.0
			amp = max(1, roundi(absf((calm + mod) * sin(norm * PI) + detune_jitter)))
			bar_col = COLOR_STABLE if _is_tuned else COLOR_PATCH

		var max_half := int((sh - 20) / 2)
		amp = clampi(amp, 1, max_half)
		draw_rect(Rect2(px, mid_y - amp, 1, amp * 2 + 1), bar_col)

	if archived:
		draw_rect(Rect2(sx + 4, sy + 4, 6, 1), COLOR_ARCHIVE)
		draw_rect(Rect2(sx + 4, sy + 4, 1, 6), COLOR_ARCHIVE)
		draw_rect(Rect2(sx + sw - 10, sy + 4, 6, 1), COLOR_ARCHIVE)
		draw_rect(Rect2(sx + sw - 5, sy + 4, 1, 6), COLOR_ARCHIVE)

	if _flash_timer > 0.0:
		var fcol := COLOR_STABLE
		if _flash_mode == "COPY":
			fcol = COLOR_ARCHIVE
		elif _flash_mode == "PATCH":
			fcol = COLOR_PATCH
		elif _flash_mode == "DENY":
			fcol = COLOR_ANOMALY
		draw_rect(Rect2(sx, sy, sw, 1), fcol)
		draw_rect(Rect2(sx, sy + sh - 1, sw, 1), fcol)
		draw_rect(Rect2(sx, sy, 1, sh), fcol)
		draw_rect(Rect2(sx + sw - 1, sy, 1, sh), fcol)
