extends Control

signal frame_selected(index: int)
signal strip_scrubbed(step_dir: int)

const CARD_W := 46
const CARD_H := 44
const CARD_Y := 16
const STRIDE := 54
const CENTER_X := 135

var frames: Array[Dictionary] = []
var selected_index: int = 0
var interaction_locked: bool = false

var _scroll_px: float = 0.0
var _is_dragging: bool = false
var _drag_Moved: bool = false
var _press_x: float = 0.0
var _press_scroll: float = 0.0
var _snap_tween: Tween = null


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup_frames(new_frames: Array[Dictionary], initial_idx: int = 0) -> void:
	frames = new_frames
	selected_index = clampi(initial_idx, 0, max(0, frames.size() - 1))
	_kill_snap_tween()
	_scroll_px = float(selected_index * STRIDE)
	queue_redraw()


func select_frame_animated(index: int, duration: float = 0.16) -> void:
	if frames.is_empty():
		return
	var clamped := clampi(index, 0, frames.size() - 1)
	var changed := (clamped != selected_index)
	selected_index = clamped
	_kill_snap_tween()
	var target_px := float(selected_index * STRIDE)
	if duration <= 0.001:
		_set_scroll_px(target_px)
	else:
		_snap_tween = create_tween()
		_snap_tween.set_trans(Tween.TRANS_QUAD)
		_snap_tween.set_ease(Tween.EASE_OUT)
		_snap_tween.tween_method(_set_scroll_px, _scroll_px, target_px, duration)
	if changed:
		frame_selected.emit(selected_index)


func _set_scroll_px(val: float) -> void:
	_scroll_px = val
	queue_redraw()


func _kill_snap_tween() -> void:
	if _snap_tween != null and _snap_tween.is_valid():
		_snap_tween.kill()


func _gui_input(event: InputEvent) -> void:
	if interaction_locked or frames.is_empty():
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if st.pressed:
			_begin_pointer(st.position.x)
		else:
			_end_pointer(st.position)
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_move_pointer(sd.position.x)
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_pointer(mb.position.x)
			else:
				_end_pointer(mb.position)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_dragging:
			_move_pointer(mm.position.x)
			accept_event()


func _begin_pointer(pos_x: float) -> void:
	_kill_snap_tween()
	_is_dragging = true
	_drag_Moved = false
	_press_x = pos_x
	_press_scroll = _scroll_px


func _move_pointer(pos_x: float) -> void:
	if not _is_dragging:
		return
	var dx := pos_x - _press_x
	if absf(dx) >= 4.0:
		_drag_Moved = true
	var max_scroll := float(max(0, frames.size() - 1) * STRIDE)
	_scroll_px = clampf(_press_scroll - dx, -16.0, max_scroll + 16.0)

	var nearest := clampi(roundi(_scroll_px / float(STRIDE)), 0, frames.size() - 1)
	if nearest != selected_index:
		var dir := 1 if nearest > selected_index else -1
		selected_index = nearest
		Input.vibrate_handheld(12)
		strip_scrubbed.emit(dir)
		frame_selected.emit(selected_index)
	queue_redraw()


func _end_pointer(pos: Vector2) -> void:
	if not _is_dragging:
		return
	_is_dragging = false

	if not _drag_Moved:
		# Direct tap on any visible frame card jumps smoothly to it
		var tapped := _hit_test_card(pos)
		if tapped != -1 and tapped != selected_index:
			strip_scrubbed.emit(1 if tapped > selected_index else -1)
			select_frame_animated(tapped, 0.14)
			return

	select_frame_animated(selected_index, 0.12)


func _hit_test_card(pos: Vector2) -> int:
	var scroll_i := roundi(_scroll_px)
	for i in range(frames.size()):
		var cx := CENTER_X + i * STRIDE - scroll_i
		var rx := cx - int(CARD_W / 2)
		var card_rect := Rect2(rx - 2, CARD_Y - 4, CARD_W + 4, size.y - CARD_Y)
		if card_rect.has_point(pos):
			return i
	return -1


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	var scroll_i := roundi(_scroll_px)

	# Recessed tape deck trough
	draw_rect(Rect2(0, 0, w, h), Color("#12151C"))
	draw_rect(Rect2(0, 0, w, 1), Color("#2A313D"))
	draw_rect(Rect2(0, h - 1, w, 1), Color("#2A313D"))

	# Perforated brown magnetic film strip (y: 8..65)
	draw_rect(Rect2(0, 8, w, 57), Color("#38271D"))
	draw_rect(Rect2(0, 8, w, 1), Color("#593F2E"))
	draw_rect(Rect2(0, 64, w, 1), Color("#221711"))

	# Scrolling film sprocket perforations aligned to integer pixels
	var perf_offset := posmod(-scroll_i, 8)
	for px in range(perf_offset - 8, w + 8, 8):
		draw_rect(Rect2(px, 10, 4, 3), Color("#14171E"))
		draw_rect(Rect2(px, 60, 4, 3), Color("#14171E"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size

	# Draw the 5 dream frames
	for i in range(frames.size()):
		var fdata := frames[i]
		var cx := CENTER_X + i * STRIDE - scroll_i
		var lx := cx - int(CARD_W / 2)
		if lx + CARD_W < -8 or lx > w + 8:
			continue

		var is_sel := (i == selected_index)
		var intervention := String(fdata.get("intervention", "NONE"))
		var is_anom := bool(fdata.get("is_anomaly", false))
		var archived := bool(fdata.get("archived", false))

		var border_col := Color("#8A95A6")
		if intervention == "PATCH" or intervention == "CUT":
			border_col = Color("#39D98A")
		elif is_anom and not archived:
			border_col = Color("#FF3B4E")
		elif archived:
			border_col = Color("#D4A5FF")

		if is_sel:
			draw_rect(Rect2(lx - 1, CARD_Y - 1, CARD_W + 2, CARD_H + 2), Color("#E8ECF2"))

		draw_rect(Rect2(lx, CARD_Y, CARD_W, CARD_H), border_col)
		draw_rect(Rect2(lx + 1, CARD_Y + 1, CARD_W - 2, CARD_H - 2), Color("#0B1020"))

		_draw_frame_thumbnail(Rect2i(lx + 2, CARD_Y + 2, CARD_W - 4, CARD_H - 4), fdata)

		# Labels below card (timecode & localized frame title)
		if font != null:
			var tc := String(fdata.get("timecode", "00:00"))
			var title := tr(String(fdata.get("title_key", "")))
			var text_col := Color("#E8ECF2")
			if intervention == "PATCH" or intervention == "CUT":
				text_col = Color("#39D98A")
			elif is_anom and intervention == "NONE":
				text_col = Color("#FF3B4E")
			elif archived:
				text_col = Color("#D4A5FF")
			elif not is_sel:
				text_col = Color("#9BA6B8")

			var tc_w := int(font.get_string_size(tc, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
			var ti_w := int(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
			draw_string(font, Vector2(cx - int(tc_w / 2), 74), tc, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)
			draw_string(font, Vector2(cx - int(ti_w / 2), 84), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)

	# Fixed center white playhead pointer arrow at top (x = 135)
	_draw_playhead_arrow(CENTER_X, 1)


func _draw_playhead_arrow(cx: int, top_y: int) -> void:
	draw_rect(Rect2(cx - 2, top_y, 5, 4), Color("#181C24"))
	draw_rect(Rect2(cx - 1, top_y + 1, 3, 3), Color("#E8ECF2"))
	draw_rect(Rect2(cx - 4, top_y + 4, 9, 2), Color("#E8ECF2"))
	draw_rect(Rect2(cx - 3, top_y + 6, 7, 2), Color("#E8ECF2"))
	draw_rect(Rect2(cx - 2, top_y + 8, 5, 2), Color("#E8ECF2"))
	draw_rect(Rect2(cx - 1, top_y + 10, 3, 2), Color("#E8ECF2"))
	draw_rect(Rect2(cx, top_y + 12, 1, 2), Color("#E8ECF2"))


func _draw_frame_thumbnail(r: Rect2i, fdata: Dictionary) -> void:
	var vtype := String(fdata.get("visual_type", "corridor"))
	var intervention := String(fdata.get("intervention", "NONE"))
	var archived := bool(fdata.get("archived", false))
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y

	# Base interior palette
	draw_rect(Rect2(x, y, w, h), Color("#1B2845"))

	match vtype:
		"corridor":
			draw_rect(Rect2(x, y + 28, w, h - 28), Color("#2A313D"))
			draw_rect(Rect2(x + 13, y + 8, 16, 22), Color("#0B1020"))
			draw_rect(Rect2(x + 17, y + 3, 8, 2), Color("#E8ECF2"))
			draw_rect(Rect2(x + 3, y + 8, 5, 24), Color("#3E5C76"))
			draw_rect(Rect2(x + w - 8, y + 8, 5, 24), Color("#3E5C76"))
		"stairs":
			draw_rect(Rect2(x, y, w, h), Color("#162033"))
			for s in range(6):
				draw_rect(Rect2(x + 4 + s * 6, y + 30 - s * 4, w - 6 - s * 6, 4), Color("#3E5C76"))
			draw_rect(Rect2(x + 4, y + 10, 2, 22), Color("#8A95A6"))
		"stairs_loop_anomaly":
			var bg := Color("#2B0D14") if intervention == "NONE" else Color("#16242E")
			var step_col := Color("#FF3B4E") if intervention == "NONE" else Color("#39D98A")
			draw_rect(Rect2(x, y, w, h), bg)
			for s in range(5):
				draw_rect(Rect2(x + 3 + s * 7, y + 31 - s * 5, 12, 3), step_col)
			if intervention == "NONE":
				# Red 03:17 glitch fragments
				draw_rect(Rect2(x + 20, y + 4, 18, 5), Color("#4A121C"))
				draw_rect(Rect2(x + 22, y + 5, 2, 3), Color("#FF3B4E"))
				draw_rect(Rect2(x + 26, y + 5, 2, 3), Color("#FF3B4E"))
				draw_rect(Rect2(x + 31, y + 5, 1, 3), Color("#FF3B4E"))
				draw_rect(Rect2(x + 34, y + 5, 2, 3), Color("#FF3B4E"))
		"abyss":
			draw_rect(Rect2(x, y, w, 14), Color("#3E5C76"))
			draw_rect(Rect2(x + 4, y + 14, w - 8, h - 14), Color("#070A12"))
			for rx in range(x + 4, x + w - 4, 4):
				draw_rect(Rect2(rx, y + 8, 2, 6), Color("#181C24"))
		"locked_door":
			draw_rect(Rect2(x, y, w, h), Color("#242D3B"))
			draw_rect(Rect2(x + 10, y + 5, 22, h - 5), Color("#3E5C76"))
			draw_rect(Rect2(x + 11, y + 6, 20, h - 6), Color("#2A384A"))
			# Padlock pixel block
			draw_rect(Rect2(x + 19, y + 17, 4, 3), Color("#8A95A6"))
			draw_rect(Rect2(x + 18, y + 20, 6, 6), Color("#E09F3E"))

	# Intervention overlays
	if intervention == "CUT":
		draw_rect(Rect2(x, y + 15, w, 10), Color("#0B1020"))
		for sx in range(x + 2, x + w - 2, 6):
			draw_rect(Rect2(sx, y + 19, 3, 2), Color("#39D98A"))
	elif intervention == "PATCH":
		draw_rect(Rect2(x + 6, y + 16, w - 12, 8), Color("#1B332C"))
		draw_rect(Rect2(x + 8, y + 18, w - 16, 4), Color("#39D98A"))
		draw_rect(Rect2(x + 19, y + 15, 4, 10), Color("#E09F3E"))

	# Black cassette archive badge in top-left corner
	if archived:
		draw_rect(Rect2(x + 1, y + 1, 9, 9), Color("#140C1C"))
		draw_rect(Rect2(x + 2, y + 2, 7, 7), Color("#D4A5FF"))
		draw_rect(Rect2(x + 4, y + 4, 3, 3), Color("#140C1C"))
