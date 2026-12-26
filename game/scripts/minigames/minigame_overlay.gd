extends Control

signal completed(success: bool, score: float)
signal minigame_mistake()
signal stage_cleared()

const HEAT_RECT := Rect2i(6, 2, 258, 11)
const PANEL_RECT := Rect2i(5, 15, 260, 221)
const HEADER_H := 30
const STEP_BADGE_RECT := Rect2i(PANEL_RECT.position.x + PANEL_RECT.size.x - 68, PANEL_RECT.position.y + 7, 33, 16)
const CANVAS_RECT := Rect2i(11, 61, 248, 169)
const OVERHEAT_WARN_SEC := 10

var title_label: Label = null
var step_label: Label = null
var hint_label: Label = null
var close_button: Button = null
var canvas_host: Control = null

var active_minigame: Control = null
var _active_context: Dictionary = {}
var _accent_color: Color = Color("#E09F3E")
var _default_hint_key: String = ""
var _registry: RefCounted = null
var _stage_queue: Array[Dictionary] = []
var _stage_index: int = 0
var _stage_scores: Array[float] = []

var _heat_active: bool = false
var _heat_elapsed: float = 0.0
var _heat_limit: float = 0.0
var _heat_burned: bool = false
var _heat_blink_accum: float = 0.0
var _feedback_flash_timer: float = 0.0
var _feedback_flash_color: Color = Color("#78E8FF")


func _process(delta: float) -> void:
	if _feedback_flash_timer > 0.0:
		_feedback_flash_timer = maxf(0.0, _feedback_flash_timer - delta)
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	_build_ui()


func _build_ui() -> void:
	title_label = Label.new()
	title_label.position = Vector2(PANEL_RECT.position.x + 15, PANEL_RECT.position.y + 10)
	title_label.size = Vector2(PANEL_RECT.size.x - 48, 12)
	title_label.clip_text = true
	title_label.add_theme_color_override("font_color", Color("#E8ECF2"))
	add_child(title_label)

	step_label = Label.new()
	step_label.position = Vector2(STEP_BADGE_RECT.position.x, STEP_BADGE_RECT.position.y)
	step_label.size = Vector2(STEP_BADGE_RECT.size.x, STEP_BADGE_RECT.size.y)
	step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	step_label.clip_text = true
	step_label.visible = false
	step_label.add_theme_color_override("font_color", Color("#E8ECF2"))
	add_child(step_label)

	close_button = Button.new()
	close_button.position = Vector2(PANEL_RECT.position.x + PANEL_RECT.size.x - 31, PANEL_RECT.position.y + 3)
	close_button.size = Vector2(28, 28)
	close_button.custom_minimum_size = Vector2(28, 28)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.text = tr("MG_BTN_CLOSE")
	close_button.pressed.connect(_on_close_pressed)
	add_child(close_button)

	hint_label = Label.new()
	hint_label.position = Vector2(PANEL_RECT.position.x + 6, PANEL_RECT.position.y + 33)
	hint_label.size = Vector2(PANEL_RECT.size.x - 12, 12)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.clip_text = true
	hint_label.add_theme_color_override("font_color", Color("#8A95A6"))
	add_child(hint_label)

	canvas_host = Control.new()
	canvas_host.position = Vector2(CANVAS_RECT.position.x, CANVAS_RECT.position.y)
	canvas_host.size = Vector2(CANVAS_RECT.size.x, CANVAS_RECT.size.y)
	canvas_host.clip_contents = true
	canvas_host.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas_host.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(canvas_host)


func open_minigame(
	registry: RefCounted,
	minigame_id: String,
	runtime_config: Dictionary = {},
	action_context: Dictionary = {}
) -> bool:
	var single_stage: Array[Dictionary] = [{
		"minigame_id": minigame_id,
		"config": runtime_config.duplicate(true)
	}]
	return open_minigame_chain(registry, single_stage, action_context)


func open_minigame_chain(
	registry: RefCounted,
	stages: Array,
	action_context: Dictionary = {}
) -> bool:
	_clear_active_minigame(true)
	_reset_chain_state()

	if registry == null or not registry.has_method("create_minigame") or stages.is_empty():
		return false

	for item in stages:
		if item is Dictionary:
			_stage_queue.append((item as Dictionary).duplicate(true))
	if _stage_queue.is_empty():
		return false

	_registry = registry
	_active_context = action_context.duplicate(true)
	_stage_index = 0
	_stage_scores.clear()

	if not _launch_current_stage():
		_reset_chain_state()
		_active_context.clear()
		visible = false
		return false
	return true


func _launch_current_stage() -> bool:
	if _registry == null or _stage_index < 0 or _stage_index >= _stage_queue.size():
		return false

	var stage: Dictionary = _stage_queue[_stage_index]
	var minigame_id := String(stage.get("minigame_id", ""))
	var runtime_config: Dictionary = stage.get("config", {})
	var meta: Dictionary = _registry.call("get_metadata", minigame_id)
	var instance: Control = _registry.call("create_minigame", minigame_id, runtime_config)
	if instance == null:
		return false

	_accent_color = Color(String(meta.get("accent_color", "#E09F3E")))
	var title_key := String(meta.get("title_key", ""))
	_default_hint_key = String(meta.get("hint_key", ""))
	var is_chain := (_stage_queue.size() > 1)

	if close_button != null:
		close_button.text = tr("MG_BTN_CLOSE")
	if title_label != null:
		title_label.size.x = float(PANEL_RECT.size.x - 86) if is_chain else float(PANEL_RECT.size.x - 48)
		title_label.text = tr(title_key) if not title_key.is_empty() else minigame_id.to_upper()
		title_label.add_theme_color_override("font_color", _accent_color)
	if step_label != null:
		step_label.visible = is_chain
		if is_chain:
			step_label.text = GameState.tr_fmt("MG_CHAIN_STEP", {
				"cur": str(_stage_index + 1),
				"total": str(_stage_queue.size())
			})
			step_label.add_theme_color_override("font_color", _accent_color)
	if hint_label != null:
		hint_label.text = tr(_default_hint_key) if not _default_hint_key.is_empty() else ""
		hint_label.add_theme_color_override("font_color", Color("#8A95A6"))

	active_minigame = instance
	active_minigame.position = Vector2.ZERO
	active_minigame.size = Vector2(CANVAS_RECT.size.x, CANVAS_RECT.size.y)
	if active_minigame.has_signal("completed"):
		active_minigame.connect("completed", _on_minigame_completed)
	if active_minigame.has_signal("prompt_changed"):
		active_minigame.connect("prompt_changed", _on_minigame_prompt_changed)
	if active_minigame.has_signal("mistake_made"):
		active_minigame.connect("mistake_made", _on_active_minigame_mistake)

	canvas_host.add_child(active_minigame)
	visible = true
	if active_minigame.has_method("start_minigame"):
		active_minigame.call("start_minigame")
	queue_redraw()
	return true


func is_open() -> bool:
	return visible and active_minigame != null


func get_action_context() -> Dictionary:
	return _active_context.duplicate(true)


func force_close() -> void:
	_clear_active_minigame(true)
	_reset_chain_state()
	_active_context.clear()
	visible = false
	if step_label != null:
		step_label.visible = false


func set_overheat_state(
	active: bool,
	elapsed: float,
	limit: float,
	burned: bool,
	blink_accum: float
) -> void:
	_heat_active = active
	_heat_elapsed = elapsed
	_heat_limit = limit
	_heat_burned = burned
	_heat_blink_accum = blink_accum
	if visible:
		queue_redraw()


func _on_close_pressed() -> void:
	if not visible:
		return
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	if active_minigame != null and active_minigame.has_method("cancel_minigame"):
		active_minigame.call("cancel_minigame")
	else:
		_on_minigame_completed(false, -1.0)


func _on_minigame_prompt_changed(txt: String, col: Color) -> void:
	if hint_label != null:
		hint_label.text = txt
		hint_label.add_theme_color_override("font_color", col)


func _on_active_minigame_mistake() -> void:
	_feedback_flash_color = Color("#FF3B4E")
	_feedback_flash_timer = 0.16
	queue_redraw()
	minigame_mistake.emit()


func _on_minigame_completed(success: bool, score: float) -> void:
	if score < 0.0 or not success:
		_clear_active_minigame(false)
		_reset_chain_state()
		visible = false
		completed.emit(false, score)
		return

	_stage_scores.append(score)
	if _stage_index + 1 < _stage_queue.size():
		_stage_index += 1
		_clear_active_minigame(false)
		_feedback_flash_color = Color("#78E8FF")
		_feedback_flash_timer = 0.16
		stage_cleared.emit()
		AudioManager.haptic_light()
		if not _launch_current_stage():
			_reset_chain_state()
			visible = false
			completed.emit(false, -1.0)
		return

	var total := 0.0
	for s in _stage_scores:
		total += s
	var avg_score := total / maxf(1.0, float(_stage_scores.size()))
	_clear_active_minigame(false)
	_reset_chain_state()
	visible = false
	completed.emit(true, avg_score)


func _reset_chain_state() -> void:
	_registry = null
	_stage_queue.clear()
	_stage_index = 0
	_stage_scores.clear()
	if step_label != null:
		step_label.visible = false
	if title_label != null:
		title_label.size.x = float(PANEL_RECT.size.x - 48)


func _clear_active_minigame(silent_abort: bool) -> void:
	if active_minigame == null:
		return
	var prev := active_minigame
	active_minigame = null
	if silent_abort and prev.has_method("abort_silently"):
		prev.call("abort_silently")
	prev.visible = false
	prev.queue_free()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)

	# Darkened workbench backdrop blocking underlying controls (240..480 screen region)
	draw_rect(Rect2(0, 0, w, h), Color(0.031, 0.043, 0.082, 0.86))

	if _heat_limit > 0.0:
		_draw_live_overheat_bar()

	var px := PANEL_RECT.position.x
	var py := PANEL_RECT.position.y
	var pw := PANEL_RECT.size.x
	var ph := PANEL_RECT.size.y

	# Crisp drop shadow + metal repair module shell
	draw_rect(Rect2(px + 2, py + 2, pw, ph), Color("#060910"))
	var shell_border: Color = _feedback_flash_color if _feedback_flash_timer > 0.0 else Color("#475263")
	draw_rect(Rect2(px, py, pw, ph), shell_border)
	draw_rect(Rect2(px + 1, py + 1, pw - 2, ph - 2), Color("#181C24"))
	draw_rect(Rect2(px + 2, py + 2, pw - 4, ph - 4), Color("#12161F"))

	# Top accent stripe & status LED
	draw_rect(Rect2(px + 2, py + 2, pw - 4, 2), _accent_color)
	draw_rect(Rect2(px + 6, py + 12, 5, 5), Color("#0B1020"))
	draw_rect(Rect2(px + 7, py + 13, 3, 3), _accent_color)

	if _stage_queue.size() > 1:
		draw_rect(Rect2(STEP_BADGE_RECT), _accent_color)
		draw_rect(Rect2(
			STEP_BADGE_RECT.position.x + 1,
			STEP_BADGE_RECT.position.y + 1,
			STEP_BADGE_RECT.size.x - 2,
			STEP_BADGE_RECT.size.y - 2
		), Color("#0B1020"))

	# Header & instruction dividers
	draw_rect(Rect2(px + 4, py + HEADER_H + 1, pw - 8, 1), Color("#2A313D"))
	draw_rect(Rect2(px + 4, py + 44, pw - 8, 1), Color("#2A313D"))

	# Recessed inner viewport frame around minigame canvas
	var cx := CANVAS_RECT.position.x
	var cy := CANVAS_RECT.position.y
	var cw := CANVAS_RECT.size.x
	var ch := CANVAS_RECT.size.y
	draw_rect(Rect2(cx - 1, cy - 1, cw + 2, ch + 2), Color("#2A313D"))
	draw_rect(Rect2(cx, cy, cw, ch), Color("#0B1020"))

	# Corner screws
	for pt in [
		Vector2i(px + 4, py + ph - 7),
		Vector2i(px + pw - 7, py + ph - 7)
	]:
		draw_rect(Rect2(pt.x, pt.y, 3, 3), Color("#475263"))
		draw_rect(Rect2(pt.x + 1, pt.y + 1, 1, 1), Color("#0B1020"))


func _draw_live_overheat_bar() -> void:
	var rx := HEAT_RECT.position.x
	var ry := HEAT_RECT.position.y
	var rw := HEAT_RECT.size.x
	var rh := HEAT_RECT.size.y

	var ratio := clampf(_heat_elapsed / maxf(0.001, _heat_limit), 0.0, 1.0)
	var remaining := maxi(0, ceili(_heat_limit - _heat_elapsed))
	var urgent := (remaining <= OVERHEAT_WARN_SEC and _heat_active)
	var blink_on := (fmod(_heat_blink_accum, 0.4) < 0.2)

	var border_col := Color("#475263")
	if _heat_burned or (urgent and blink_on):
		border_col = Color("#FF3B4E")
	elif ratio >= 0.60:
		border_col = Color("#E09F3E")

	draw_rect(Rect2(rx, ry, rw, rh), border_col)
	draw_rect(Rect2(rx + 1, ry + 1, rw - 2, rh - 2), Color("#12080B"))

	var inner_w := rw - 2
	var fill_w := roundi(float(inner_w) * ratio)
	if fill_w > 0:
		var fill_col := Color("#E09F3E")
		if _heat_burned or ratio >= 0.75:
			fill_col = Color("#FF3B4E")
		elif ratio >= 0.45:
			fill_col = Color("#FF4D4D")
		draw_rect(Rect2(rx + 1, ry + 1, fill_w, rh - 2), fill_col)
		for sx in range(rx + 5, rx + 1 + fill_w, 6):
			draw_rect(Rect2(sx, ry + 1, 1, rh - 2), Color("#1A090D"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var txt := tr("HUD_OVERHEAT_BURNED") if _heat_burned else GameState.tr_fmt("HUD_OVERHEAT_BAR", {"sec": str(remaining)})
		var tw := int(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := rx + int((rw - tw) / 2)
		draw_rect(Rect2(tx - 3, ry + 1, tw + 6, rh - 2), Color(0.06, 0.03, 0.05, 0.82))
		var tcol := Color("#FF3B4E") if _heat_burned else Color("#E8ECF2")
		draw_string(font, Vector2(tx, ry + 9), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)
