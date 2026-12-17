extends "res://scripts/minigames/base_minigame.gd"

const LEFT_X := 50
const RIGHT_X := 198
const ROW_Y := [46, 94, 142]
const SOCKET_HALF := 11
const HIT_HALF := 18

const CHANNEL_COLORS := [
	Color("#39D98A"),
	Color("#F4C95D"),
	Color("#D4A5FF")
]

const PERMUTATIONS := [
	[1, 2, 0],
	[2, 0, 1],
	[1, 0, 2],
	[2, 1, 0],
	[0, 2, 1]
]

var _rng := RandomNumberGenerator.new()
var _left_channels: Array[int] = [0, 1, 2]
var _right_channels: Array[int] = [1, 2, 0]
var _left_to_right: Dictionary = {}
var _right_to_left: Dictionary = {}

var _dragging: bool = false
var _drag_from_left: bool = true
var _drag_row: int = -1
var _drag_pos: Vector2i = Vector2i.ZERO
var _drag_moved: bool = false
var _press_origin: Vector2 = Vector2.ZERO
var _hover_row: int = -1

var _tap_selected_active: bool = false
var _tap_selected_left: bool = true
var _tap_selected_row: int = -1

var _wrong_attempts: int = 0
var _error_flash: float = 0.0
var _error_from: Vector2i = Vector2i.ZERO
var _error_to: Vector2i = Vector2i.ZERO
var _success_flash: float = 0.0


func _on_setup(_cfg: Dictionary) -> void:
	_rng.randomize()
	_left_channels = [0, 1, 2]
	for i in range(2, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := _left_channels[i]
		_left_channels[i] = _left_channels[j]
		_left_channels[j] = tmp

	var perm: Array = PERMUTATIONS[_rng.randi_range(0, PERMUTATIONS.size() - 1)]
	_right_channels = [
		_left_channels[int(perm[0])],
		_left_channels[int(perm[1])],
		_left_channels[int(perm[2])]
	]

	_left_to_right.clear()
	_right_to_left.clear()
	_wrong_attempts = 0
	_dragging = false
	_tap_selected_active = false
	_error_flash = 0.0
	_success_flash = 0.0


func _on_start() -> void:
	_emit_progress_prompt()


func _process(delta: float) -> void:
	var dirty := false
	if _error_flash > 0.0:
		_error_flash = maxf(0.0, _error_flash - delta)
		dirty = true
	if _success_flash > 0.0:
		_success_flash = maxf(0.0, _success_flash - delta)
		dirty = true
	if dirty:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_finished or is_emulated_touch(event):
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_on_pointer_down(st.position)
		else:
			_on_pointer_up(st.position)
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
				_on_pointer_up(mb.position)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			_on_pointer_move(mm.position)
			accept_event()


func _on_pointer_down(pos: Vector2) -> void:
	var hit := _hit_test_socket(pos)
	if hit.is_empty():
		_tap_selected_active = false
		queue_redraw()
		return

	var hit_left := bool(hit["is_left"])
	var hit_row := int(hit["row"])
	if _is_socket_connected(hit_left, hit_row):
		return

	# Support tap-select -> tap-target convenience in addition to drag
	if _tap_selected_active and _tap_selected_left != hit_left:
		var src_left := _tap_selected_left
		var src_row := _tap_selected_row
		_tap_selected_active = false
		if not _is_socket_connected(src_left, src_row):
			_evaluate_pair(src_left, src_row, hit_left, hit_row)
			return

	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	_dragging = true
	_drag_from_left = hit_left
	_drag_row = hit_row
	_drag_moved = false
	_press_origin = pos
	_drag_pos = Vector2i(roundi(pos.x), roundi(pos.y))
	_hover_row = -1
	queue_redraw()


func _on_pointer_move(pos: Vector2) -> void:
	if not _dragging:
		return
	if pos.distance_to(_press_origin) >= 5.0:
		_drag_moved = true

	_drag_pos = Vector2i(roundi(pos.x), roundi(pos.y))
	var opp_left := not _drag_from_left
	var candidate := _hit_test_side(pos, opp_left)
	if candidate != -1 and _is_socket_connected(opp_left, candidate):
		candidate = -1

	if candidate != _hover_row:
		_hover_row = candidate
		if _hover_row != -1:
			AudioManager.play_tape_tick()

	if _hover_row != -1:
		_drag_pos = _socket_center(opp_left, _hover_row)
	queue_redraw()


func _on_pointer_up(pos: Vector2) -> void:
	if not _dragging:
		return
	var src_left := _drag_from_left
	var src_row := _drag_row
	var was_moved := _drag_moved
	_dragging = false
	_hover_row = -1

	var opp_left := not src_left
	var target_row := _hit_test_side(pos, opp_left)
	if target_row != -1 and not _is_socket_connected(opp_left, target_row):
		_tap_selected_active = false
		_evaluate_pair(src_left, src_row, opp_left, target_row)
		return

	if not was_moved:
		_tap_selected_active = true
		_tap_selected_left = src_left
		_tap_selected_row = src_row
	else:
		_tap_selected_active = false
		AudioManager.play_tape_tick()
	queue_redraw()


func _evaluate_pair(src_left: bool, src_row: int, dst_left: bool, dst_row: int) -> void:
	var left_row := src_row if src_left else dst_row
	var right_row := dst_row if src_left else src_row

	var left_ch := _left_channels[left_row]
	var right_ch := _right_channels[right_row]

	if left_ch == right_ch:
		_left_to_right[left_row] = right_row
		_right_to_left[right_row] = left_row
		_success_flash = 0.18
		AudioManager.play_tape_tick()
		AudioManager.haptic_light()

		if _left_to_right.size() >= 3:
			AudioManager.play_result_tone(true)
			AudioManager.haptic_light()
			emit_prompt_key("MG_SPLICE_DONE", Color("#39D98A"))
			var score := clampf(1.0 - float(_wrong_attempts) * 0.15, 0.5, 1.0)
			queue_redraw()
			complete_minigame(true, score, 0.28)
		else:
			_emit_progress_prompt()
			queue_redraw()
	else:
		_wrong_attempts += 1
		_error_from = _socket_center(true, left_row)
		_error_to = _socket_center(false, right_row)
		_error_flash = 0.24
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		report_mistake()
		emit_prompt_key("MG_SPLICE_ERR", Color("#FF3B4E"))
		queue_redraw()


func _emit_progress_prompt() -> void:
	emit_prompt_key("MG_SPLICE_PROGRESS", Color("#E8ECF2"), {
		"cur": str(_left_to_right.size()),
		"total": "3"
	})


func _is_socket_connected(is_left: bool, row: int) -> bool:
	return _left_to_right.has(row) if is_left else _right_to_left.has(row)


func _socket_center(is_left: bool, row: int) -> Vector2i:
	return Vector2i(LEFT_X if is_left else RIGHT_X, int(ROW_Y[row]))


func _hit_test_socket(pos: Vector2) -> Dictionary:
	var left_hit := _hit_test_side(pos, true)
	if left_hit != -1:
		return {"is_left": true, "row": left_hit}
	var right_hit := _hit_test_side(pos, false)
	if right_hit != -1:
		return {"is_left": false, "row": right_hit}
	return {}


func _hit_test_side(pos: Vector2, is_left: bool) -> int:
	var sx := LEFT_X if is_left else RIGHT_X
	for r in range(3):
		var sy := int(ROW_Y[r])
		var rect := Rect2(sx - HIT_HALF, sy - HIT_HALF, HIT_HALF * 2, HIT_HALF * 2)
		if rect.has_point(pos):
			return r
	return -1


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)

	# Splicing block metal bed
	draw_rect(Rect2(0, 0, w, h), Color("#0B1020"))
	draw_rect(Rect2(68, 22, 112, 140), Color("#111722"))
	draw_rect(Rect2(68, 22, 1, 140), Color("#2A313D"))
	draw_rect(Rect2(179, 22, 1, 140), Color("#2A313D"))

	# Subtle splice channel guide grooves
	for gy in [46, 94, 142]:
		for gx in range(76, 174, 8):
			draw_rect(Rect2(gx, gy, 3, 1), Color("#1E2634"))

	# Top 3 LED progress pips
	var connected_total := _left_to_right.size()
	var pip_start_x := int(w / 2) - 20
	for p in range(3):
		var lit := (p < connected_total)
		var pcol := Color("#39D98A") if lit else Color("#2A313D")
		draw_pixel_box(Rect2i(pip_start_x + p * 15, 6, 10, 8), pcol, Color("#142820") if lit else Color("#12161F"))
		if lit:
			draw_rect(Rect2(pip_start_x + p * 15 + 3, 8, 4, 4), Color("#39D98A"))

	# Left & Right torn magnetic tape ends
	_draw_torn_tape_half(true, h)
	_draw_torn_tape_half(false, h)

	# Locked connection cables
	for l_key in _left_to_right.keys():
		var lr := int(l_key)
		var rr := int(_left_to_right[lr])
		var ch := _left_channels[lr]
		var col: Color = CHANNEL_COLORS[ch]
		var p0 := _socket_center(true, lr) + Vector2i(SOCKET_HALF, 0)
		var p1 := _socket_center(false, rr) - Vector2i(SOCKET_HALF, 0)
		draw_pixel_cable(p0, p1, Color("#0B1020"), 4)
		draw_pixel_cable(p0, p1, col, 2)

	# Error spark flash cable
	if _error_flash > 0.0:
		draw_pixel_cable(_error_from, _error_to, Color("#FF3B4E"), 2)

	# Active dragged cable
	if _dragging and _drag_row >= 0:
		var ch_drag := _left_channels[_drag_row] if _drag_from_left else _right_channels[_drag_row]
		var drag_col: Color = CHANNEL_COLORS[ch_drag]
		var anchor := _socket_center(_drag_from_left, _drag_row)
		draw_pixel_cable(anchor, _drag_pos, Color("#0B1020"), 4)
		draw_pixel_cable(anchor, _drag_pos, drag_col, 2)
		draw_rect(Rect2(_drag_pos.x - 2, _drag_pos.y - 2, 5, 5), Color("#E8ECF2"))

	# Sockets on both sides
	for r in range(3):
		_draw_channel_socket(true, r, _left_channels[r])
		_draw_channel_socket(false, r, _right_channels[r])


func _draw_torn_tape_half(is_left: bool, _h: int) -> void:
	var x0 := 0 if is_left else 182
	var tape_w := 66
	draw_rect(Rect2(x0, 22, tape_w, 140), Color("#38271D"))
	draw_rect(Rect2(x0, 22, tape_w, 2), Color("#593F2E"))
	draw_rect(Rect2(x0, 160, tape_w, 2), Color("#221711"))

	# Sprocket perforations
	for px in range(x0 + 4, x0 + tape_w - 4, 10):
		draw_rect(Rect2(px, 25, 5, 3), Color("#12151C"))
		draw_rect(Rect2(px, 155, 5, 3), Color("#12151C"))

	# Jagged torn inner edge
	var edge_x := 66 if is_left else 180
	for step_i in range(14):
		var jag := 2 if (step_i % 2 == 0) else 0
		var jx := (edge_x + jag) if is_left else (edge_x - jag)
		draw_rect(Rect2(jx, 22 + step_i * 10, 2, 8), Color("#593F2E"))


func _draw_channel_socket(is_left: bool, row: int, channel_id: int) -> void:
	var c := _socket_center(is_left, row)
	var col: Color = CHANNEL_COLORS[channel_id]
	var connected := _is_socket_connected(is_left, row)
	var is_active_src := (_dragging and _drag_from_left == is_left and _drag_row == row) or (
		_tap_selected_active and _tap_selected_left == is_left and _tap_selected_row == row
	)
	var is_hovered := (_dragging and _drag_from_left != is_left and _hover_row == row)

	# Magnetic track trace leading from tape edge into socket
	if is_left:
		draw_rect(Rect2(0, c.y - 2, c.x - SOCKET_HALF, 4), col)
	else:
		draw_rect(Rect2(c.x + SOCKET_HALF, c.y - 2, int(size.x) - (c.x + SOCKET_HALF), 4), col)

	var border_col := col
	if is_active_src or is_hovered:
		border_col = Color("#E8ECF2")
	var bg_col := Color("#162822") if connected else Color("#12161F")

	var box := Rect2i(c.x - SOCKET_HALF, c.y - SOCKET_HALF, SOCKET_HALF * 2, SOCKET_HALF * 2)
	if is_active_src or is_hovered:
		draw_rect(Rect2(box.position.x - 1, box.position.y - 1, box.size.x + 2, box.size.y + 2), Color("#E8ECF2"))
	draw_pixel_box(box, border_col, bg_col)

	# Distinct pixel-art symbol per channel (accessible beyond color alone)
	match channel_id:
		0:
			# Hollow square gate + center dot
			draw_pixel_box(Rect2i(c.x - 5, c.y - 5, 10, 10), col, bg_col)
			if connected:
				draw_rect(Rect2(c.x - 2, c.y - 2, 4, 4), col)
		1:
			# Crisp pixel cross (+)
			draw_rect(Rect2(c.x - 5, c.y - 1, 10, 2), col)
			draw_rect(Rect2(c.x - 1, c.y - 5, 2, 10), col)
		2:
			# Dual magnetic wave bars (=)
			draw_rect(Rect2(c.x - 5, c.y - 4, 10, 2), col)
			draw_rect(Rect2(c.x - 5, c.y + 2, 10, 2), col)
