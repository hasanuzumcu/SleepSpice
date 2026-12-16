class_name BaseMinigame
extends Control

signal completed(success: bool, score: float)
signal prompt_changed(text: String, color: Color)

const CANCELLED_SCORE := -1.0

var minigame_id: String = ""
var config: Dictionary = {}
var is_finished: bool = false

var _finish_tween: Tween = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func setup_minigame(p_id: String, p_config: Dictionary = {}) -> void:
	minigame_id = p_id
	config = p_config.duplicate(true)
	is_finished = false
	_on_setup(config)


func start_minigame() -> void:
	is_finished = false
	_on_start()
	queue_redraw()


func cancel_minigame() -> void:
	if is_finished:
		return
	_kill_finish_tween()
	is_finished = true
	_on_cancel()
	completed.emit(false, CANCELLED_SCORE)


func abort_silently() -> void:
	_kill_finish_tween()
	is_finished = true
	_on_cancel()


func complete_minigame(success: bool, score: float = 1.0, delay_sec: float = 0.0) -> void:
	if is_finished:
		return
	is_finished = true
	var final_score := clampf(score, 0.0, 1.0)
	if delay_sec <= 0.001:
		completed.emit(success, final_score)
		return
	_kill_finish_tween()
	_finish_tween = create_tween()
	_finish_tween.tween_interval(delay_sec)
	_finish_tween.tween_callback(func() -> void:
		completed.emit(success, final_score)
	)


func emit_prompt_key(locale_key: String, color: Color = Color("#8A95A6"), params: Dictionary = {}) -> void:
	var txt := tr(locale_key) if params.is_empty() else GameState.tr_fmt(locale_key, params)
	prompt_changed.emit(txt, color)


func is_emulated_touch(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).device == InputEvent.DEVICE_ID_EMULATION
	if event is InputEventScreenDrag:
		return (event as InputEventScreenDrag).device == InputEvent.DEVICE_ID_EMULATION
	return false


func draw_pixel_cable(from_pt: Vector2i, to_pt: Vector2i, col: Color, thickness: int = 2) -> void:
	var x0 := from_pt.x
	var y0 := from_pt.y
	var x1 := to_pt.x
	var y1 := to_pt.y
	var dx := absi(x1 - x0)
	var sx := 1 if x0 < x1 else -1
	var dy := -absi(y1 - y0)
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	var half := int(thickness / 2)

	while true:
		draw_rect(Rect2(x0 - half, y0 - half, thickness, thickness), col)
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


func draw_pixel_box(rect: Rect2i, border_col: Color, fill_col: Color) -> void:
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, rect.size.y), border_col)
	if rect.size.x > 2 and rect.size.y > 2:
		draw_rect(
			Rect2(rect.position.x + 1, rect.position.y + 1, rect.size.x - 2, rect.size.y - 2),
			fill_col
		)


func _kill_finish_tween() -> void:
	if _finish_tween != null and _finish_tween.is_valid():
		_finish_tween.kill()
	_finish_tween = null


func _on_setup(_cfg: Dictionary) -> void:
	pass


func _on_start() -> void:
	pass


func _on_cancel() -> void:
	pass
