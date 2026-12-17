extends Control

signal choice_selected(choice_index: int, choice_data: Dictionary)
signal typing_finished()

const VIEW_WIDTH := 270
const VIEW_HEIGHT := 222

const BUBBLE_X := 8
const BUBBLE_W := 254
const TEXT_X := 14
const TEXT_W := 242
const LINE_HEIGHT := 11

const PILL_X := 14
const PILL_H := 11
const PILL_PAD_X := 10
const PILL_MIN_W := 32
const PILL_MAX_W := 160

const TAIL_H := 5
const TAIL_MIN_X := 28
const TAIL_MAX_X := 242

const MODE_A_BUBBLE_TOP := 8
const MODE_A_BUBBLE_H := 42
const MODE_B_BUBBLE_BOTTOM := 74
const MODE_B_MIN_H := 32
const MODE_B_MAX_H := 54

const CHOICE_0_RECT := Rect2i(8, 55, 125, 28)
const CHOICE_1_RECT := Rect2i(137, 55, 125, 28)

const TYPEWRITER_CHARS_PER_SEC := 35.0
const BLINK_INTERVAL_SEC := 0.28

const COL_SHADOW := Color("#050811")
const COL_OUTER_BASE := Color("#8A95A6")
const COL_INNER_BORDER := Color("#1E2633")
const COL_BUBBLE_FILL := Color("#0D111A")
const COL_PILL_FILL := Color("#0B1020")
const COL_TEXT := Color("#E8ECF2")
const COL_BTN_BG := Color("#121722")
const COL_BTN_HOVER_BG := Color("#1A2232")
const COL_BTN_HOVER_BORDER := Color("#E8ECF2")
const COL_BTN_PRESSED_BG := Color("#0D161A")
const COL_BTN_PRESSED_BORDER := Color("#39D98A")

var _dark_color: Color = Color("#0B1020")
var _mid_color: Color = Color("#1B2845")
var _light_color: Color = Color("#3E5C76")
var _glow_color: Color = Color("#E09F3E")

var _voice_pitch: float = 1.0
var _tail_target_x: int = 135

var _speaker_name: String = ""
var _full_text: String = ""
var _choices: Array = []

var _bubble_rect: Rect2i = Rect2i(BUBBLE_X, MODE_A_BUBBLE_TOP, BUBBLE_W, MODE_A_BUBBLE_H)
var _pill_rect: Rect2i = Rect2i(PILL_X, MODE_A_BUBBLE_TOP - 6, 48, PILL_H)

var _is_typing: bool = false
var _char_accum: float = 0.0
var _revealed_chars: int = 0
var _total_chars: int = 0
var _non_space_revealed_count: int = 0
var _blink_timer: float = 0.0
var _blink_on: bool = false

var _ui_built: bool = false
var _speaker_label: Label = null
var _text_label: Label = null
var _bubble_hit_area: Control = null
var _choice_buttons: Array[Button] = []
var _choice_labels: Array[Label] = []
var _choice_normal_styles: Array[StyleBoxFlat] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_ui()
	visible = false


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	_speaker_label = Label.new()
	_speaker_label.name = "SpeakerLabel"
	_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_speaker_label.add_theme_color_override("font_color", _glow_color)
	add_child(_speaker_label)

	_text_label = Label.new()
	_text_label.name = "DialogueTextLabel"
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.clip_text = true
	_text_label.add_theme_constant_override("line_spacing", 0)
	_text_label.add_theme_color_override("font_color", COL_TEXT)
	add_child(_text_label)

	_bubble_hit_area = Control.new()
	_bubble_hit_area.name = "BubbleHitArea"
	_bubble_hit_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble_hit_area.gui_input.connect(_on_bubble_hit_gui_input)
	add_child(_bubble_hit_area)

	var rects := [CHOICE_0_RECT, CHOICE_1_RECT]
	for idx in range(2):
		var r: Rect2i = rects[idx]
		var btn := Button.new()
		btn.name = "ChoiceButton%d" % idx
		btn.position = Vector2(r.position)
		btn.size = Vector2(r.size)
		btn.custom_minimum_size = Vector2(r.size)
		btn.focus_mode = Control.FOCUS_NONE
		btn.visible = false

		var normal_sb := _make_choice_style(COL_BTN_BG, _glow_color)
		var hover_sb := _make_choice_style(COL_BTN_HOVER_BG, COL_BTN_HOVER_BORDER)
		var pressed_sb := _make_choice_style(COL_BTN_PRESSED_BG, COL_BTN_PRESSED_BORDER)

		btn.add_theme_stylebox_override("normal", normal_sb)
		btn.add_theme_stylebox_override("hover", hover_sb)
		btn.add_theme_stylebox_override("pressed", pressed_sb)
		btn.add_theme_stylebox_override("focus", normal_sb)
		btn.add_theme_stylebox_override("disabled", normal_sb)
		btn.pressed.connect(_on_choice_button_pressed.bind(idx))

		var lbl := Label.new()
		lbl.name = "ChoiceLabel%d" % idx
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.position = Vector2(5, 2)
		lbl.size = Vector2(116, 24)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.clip_text = true
		lbl.add_theme_constant_override("line_spacing", 0)
		lbl.add_theme_color_override("font_color", COL_TEXT)
		btn.add_child(lbl)

		add_child(btn)
		_choice_buttons.append(btn)
		_choice_labels.append(lbl)
		_choice_normal_styles.append(normal_sb)


func _make_choice_style(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	sb.content_margin_left = 0.0
	sb.content_margin_right = 0.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	return sb


func set_live_palette(c_dark: Color, c_mid: Color, c_light: Color, c_glow: Color) -> void:
	_dark_color = c_dark
	_mid_color = c_mid
	_light_color = c_light
	_glow_color = c_glow

	if _speaker_label != null:
		_speaker_label.add_theme_color_override("font_color", _glow_color)
	for sb in _choice_normal_styles:
		sb.border_color = _glow_color
	queue_redraw()


func set_voice_pitch(pitch: float) -> void:
	_voice_pitch = clampf(pitch, 0.5, 2.0)


func set_tail_target_x(target_x: int) -> void:
	_tail_target_x = clampi(target_x, TAIL_MIN_X, TAIL_MAX_X)
	queue_redraw()


func show_bubble(speaker_name: String, text: String, choices: Array = [], instant: bool = false) -> void:
	_ensure_ui()
	_speaker_name = speaker_name
	_full_text = text
	_choices = choices.duplicate()
	_total_chars = _full_text.length()

	_apply_layout()

	if instant or _total_chars <= 0:
		_is_typing = false
		_char_accum = float(_total_chars)
		_revealed_chars = _total_chars
		_non_space_revealed_count = 0
		_blink_timer = 0.0
		_blink_on = false
		_text_label.visible_characters = -1
		_bubble_hit_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		_is_typing = true
		_char_accum = 0.0
		_revealed_chars = 0
		_non_space_revealed_count = 0
		_blink_timer = 0.0
		_blink_on = true
		_text_label.visible_characters = 0
		_bubble_hit_area.mouse_filter = Control.MOUSE_FILTER_STOP

	visible = true
	queue_redraw()


func refresh_displayed_text(speaker_name: String, text: String, choices: Array = []) -> void:
	_ensure_ui()
	_speaker_name = speaker_name
	_full_text = text
	if not choices.is_empty():
		_choices = choices.duplicate()
	_total_chars = _full_text.length()

	_apply_layout()

	if _is_typing:
		_revealed_chars = mini(_revealed_chars, _total_chars)
		if _revealed_chars >= _total_chars:
			_finish_typing(true)
		else:
			_text_label.visible_characters = _revealed_chars
			_bubble_hit_area.mouse_filter = Control.MOUSE_FILTER_STOP
	else:
		_revealed_chars = _total_chars
		_text_label.visible_characters = -1
		_bubble_hit_area.mouse_filter = Control.MOUSE_FILTER_IGNORE

	queue_redraw()


func complete_typing_immediately() -> void:
	_ensure_ui()
	if _is_typing:
		_finish_typing(true)
	else:
		_text_label.visible_characters = -1
		_bubble_hit_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blink_on = false
		queue_redraw()


func is_typing() -> bool:
	return _is_typing


func hide_bubble() -> void:
	_is_typing = false
	_char_accum = 0.0
	_revealed_chars = 0
	_total_chars = 0
	_non_space_revealed_count = 0
	_blink_timer = 0.0
	_blink_on = false
	_choices.clear()

	if _bubble_hit_area != null:
		_bubble_hit_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for btn in _choice_buttons:
		btn.visible = false
	visible = false
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or not _is_typing:
		return

	_blink_timer += delta
	if _blink_timer >= BLINK_INTERVAL_SEC:
		_blink_timer = fmod(_blink_timer, BLINK_INTERVAL_SEC)
		_blink_on = not _blink_on
		queue_redraw()

	_char_accum += delta * TYPEWRITER_CHARS_PER_SEC
	var target_chars := mini(_total_chars, int(floorf(_char_accum)))
	if target_chars > _revealed_chars:
		for i in range(_revealed_chars, target_chars):
			var ch := _full_text.substr(i, 1)
			if ch != " " and ch != "\n" and ch != "\t":
				_non_space_revealed_count += 1
				if (_non_space_revealed_count % 2) == 0:
					_trigger_speech_tick()
		_revealed_chars = target_chars
		_text_label.visible_characters = _revealed_chars

	if _revealed_chars >= _total_chars:
		_finish_typing(true)


func _trigger_speech_tick() -> void:
	if AudioManager.has_method("play_speech_tick"):
		AudioManager.call("play_speech_tick", _voice_pitch)
	else:
		AudioManager.play_tape_tick()


func _finish_typing(emit_signal_now: bool) -> void:
	_is_typing = false
	_revealed_chars = _total_chars
	_blink_on = false
	_text_label.visible_characters = -1
	_bubble_hit_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	if emit_signal_now:
		typing_finished.emit()


func _apply_layout() -> void:
	_speaker_label.text = _speaker_name
	_speaker_label.add_theme_color_override("font_color", _glow_color)

	var pill_w := _measure_pill_width(_speaker_name)
	var has_choices := not _choices.is_empty()

	var bubble_top := MODE_A_BUBBLE_TOP
	var bubble_h := MODE_A_BUBBLE_H

	if has_choices:
		_text_label.size = Vector2(TEXT_W, MODE_A_BUBBLE_H - 8)
		_text_label.text = _full_text
	else:
		var line_count := _measure_wrapped_lines(_full_text)
		bubble_h = clampi(line_count * LINE_HEIGHT + 10, MODE_B_MIN_H, MODE_B_MAX_H)
		bubble_top = MODE_B_BUBBLE_BOTTOM - bubble_h

	_bubble_rect = Rect2i(BUBBLE_X, bubble_top, BUBBLE_W, bubble_h)
	_pill_rect = Rect2i(PILL_X, bubble_top - 6, pill_w, PILL_H)

	_speaker_label.position = Vector2(_pill_rect.position.x + 5, _pill_rect.position.y + 1)
	_speaker_label.size = Vector2(maxi(16, _pill_rect.size.x - 10), PILL_H - 1)

	_text_label.position = Vector2(TEXT_X, bubble_top + 5)
	_text_label.size = Vector2(TEXT_W, bubble_h - 8)

	_bubble_hit_area.position = Vector2(_bubble_rect.position)
	_bubble_hit_area.size = Vector2(_bubble_rect.size)

	for idx in range(2):
		var btn := _choice_buttons[idx]
		var lbl := _choice_labels[idx]
		if has_choices and idx < _choices.size():
			var choice_var: Variant = _choices[idx]
			var choice_dict: Dictionary = (choice_var as Dictionary) if choice_var is Dictionary else {}
			lbl.text = _extract_choice_label(choice_dict)
			btn.visible = true
		else:
			lbl.text = ""
			btn.visible = false


func _extract_choice_label(choice_dict: Dictionary) -> String:
	var label_text := String(choice_dict.get("label_text", ""))
	if not label_text.is_empty():
		return label_text
	var label_key := String(choice_dict.get("label_key", ""))
	if not label_key.is_empty():
		return GameState.tr_fmt(label_key)
	return String(choice_dict.get("text", ""))


func _get_active_font() -> Font:
	var f: Font = _text_label.get_theme_font("font") if _text_label != null else null
	if f == null:
		f = ThemeDB.get_default_theme().default_font
	return f


func _measure_pill_width(speaker_text: String) -> int:
	var font := _get_active_font()
	var text_w := 0
	if font != null and not speaker_text.is_empty():
		text_w = roundi(font.get_string_size(speaker_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
	else:
		text_w = speaker_text.length() * 6
	return clampi(text_w + PILL_PAD_X, PILL_MIN_W, PILL_MAX_W)


func _measure_wrapped_lines(text: String) -> int:
	_text_label.size = Vector2(TEXT_W, 120)
	_text_label.text = text
	var count := _text_label.get_line_count()
	if count > 0:
		return count
	return _estimate_wrapped_lines(text, TEXT_W)


func _estimate_wrapped_lines(text: String, max_width: int) -> int:
	if text.is_empty():
		return 1
	var font := _get_active_font()
	var lines := 0
	for raw_line in text.split("\n"):
		if raw_line.is_empty():
			lines += 1
			continue
		var words := raw_line.split(" ", false)
		if words.is_empty():
			lines += 1
			continue
		var cur_line := ""
		for w in words:
			var candidate := w if cur_line.is_empty() else (cur_line + " " + w)
			var width_px := candidate.length() * 6
			if font != null:
				width_px = roundi(font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
			if width_px <= max_width or cur_line.is_empty():
				cur_line = candidate
			else:
				lines += 1
				cur_line = w
		if not cur_line.is_empty():
			lines += 1
	return maxi(1, lines)


func _on_bubble_hit_gui_input(event: InputEvent) -> void:
	if not _is_typing:
		return
	var tapped := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			tapped = true
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			tapped = true
	if tapped:
		complete_typing_immediately()
		AudioManager.haptic_light()
		_bubble_hit_area.accept_event()


func _on_choice_button_pressed(idx: int) -> void:
	if idx < 0 or idx >= _choices.size():
		return
	if _is_typing:
		complete_typing_immediately()
	AudioManager.play_btn_click()
	AudioManager.haptic_light()

	for btn in _choice_buttons:
		btn.visible = false

	var choice_var: Variant = _choices[idx]
	var choice_dict: Dictionary = (choice_var as Dictionary).duplicate(true) if choice_var is Dictionary else {}
	choice_selected.emit(idx, choice_dict)


func _draw() -> void:
	if not visible:
		return

	var bx := _bubble_rect.position.x
	var by := _bubble_rect.position.y
	var bw := _bubble_rect.size.x
	var bh := _bubble_rect.size.y
	var outer_col := COL_OUTER_BASE.lerp(_light_color, 0.35)

	var tx := clampi(_tail_target_x, TAIL_MIN_X, TAIL_MAX_X)
	var ty := by + bh

	# 1. Drop shadow (+2, +2) for bubble frame and 5-row pixel tail
	_draw_notched_rect(bx + 2, by + 2, bw, bh, COL_SHADOW)
	draw_rect(Rect2(tx - 1, ty + 2, 7, 1), COL_SHADOW)
	draw_rect(Rect2(tx, ty + 3, 5, 1), COL_SHADOW)
	draw_rect(Rect2(tx + 1, ty + 4, 3, 1), COL_SHADOW)
	draw_rect(Rect2(tx + 1, ty + 5, 2, 1), COL_SHADOW)
	draw_rect(Rect2(tx + 2, ty + 6, 1, 1), COL_SHADOW)

	# 2. Bubble frame: 1px notched outer border, 1px inner border, noir fill
	_draw_notched_rect(bx, by, bw, bh, outer_col)
	draw_rect(Rect2(bx + 1, by + 1, bw - 2, bh - 2), COL_INNER_BORDER)
	draw_rect(Rect2(bx + 2, by + 2, bw - 4, bh - 4), COL_BUBBLE_FILL)

	# 3. Seamless bottom border opening + 5-row integer pixel tail (widths: 7, 5, 3, 2, 1)
	draw_rect(Rect2(tx - 2, ty - 2, 5, 1), COL_BUBBLE_FILL)
	draw_rect(Rect2(tx - 2, ty - 1, 5, 1), COL_INNER_BORDER)
	draw_rect(Rect2(tx - 1, ty - 1, 3, 1), COL_BUBBLE_FILL)

	draw_rect(Rect2(tx - 3, ty, 7, 1), outer_col)
	draw_rect(Rect2(tx - 2, ty, 5, 1), COL_INNER_BORDER)
	draw_rect(Rect2(tx - 1, ty, 3, 1), COL_BUBBLE_FILL)

	draw_rect(Rect2(tx - 2, ty + 1, 5, 1), outer_col)
	draw_rect(Rect2(tx - 1, ty + 1, 3, 1), COL_INNER_BORDER)
	draw_rect(Rect2(tx, ty + 1, 1, 1), COL_BUBBLE_FILL)

	draw_rect(Rect2(tx - 1, ty + 2, 3, 1), outer_col)
	draw_rect(Rect2(tx, ty + 2, 1, 1), COL_BUBBLE_FILL)

	draw_rect(Rect2(tx - 1, ty + 3, 2, 1), outer_col)
	draw_rect(Rect2(tx, ty + 4, 1, 1), outer_col)

	# 4. Speaker nameplate pill (1px glow_color border, #0B1020 fill)
	var px := _pill_rect.position.x
	var py := _pill_rect.position.y
	var pw := _pill_rect.size.x
	var ph := _pill_rect.size.y
	draw_rect(Rect2(px, py, pw, ph), _glow_color)
	draw_rect(Rect2(px + 1, py + 1, pw - 2, ph - 2), COL_PILL_FILL)

	# 5. Blinking 2x5 typewriter indicator in bottom-right corner
	if _is_typing and _blink_on:
		draw_rect(Rect2(bx + bw - 5, by + bh - 8, 2, 5), _glow_color)


func _draw_notched_rect(x: int, y: int, w: int, h: int, col: Color) -> void:
	if w < 3 or h < 3:
		draw_rect(Rect2(x, y, w, h), col)
		return
	draw_rect(Rect2(x + 1, y, w - 2, h), col)
	draw_rect(Rect2(x, y + 1, w, h - 2), col)
