class_name SleepTokenIcon
extends Control

const COL_OUTLINE := Color("#0B1020")
const COL_WELL := Color("#181C24")
const COL_BLUE := Color("#78E8FF")
const COL_PINK := Color("#FF7AD9")
const COL_GLINT := Color("#E8ECF2")
const SHIMMER_STEP_SEC := 0.24

@export var compact: bool = true

var _shimmer_accum: float = 0.0
var _shimmer_frame: int = 0
var _pulse_timer: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var s := 10 if compact else 12
	size = Vector2(s, s)
	custom_minimum_size = Vector2(s, s)


func setup_icon(is_compact: bool) -> void:
	compact = is_compact
	var s := 10 if compact else 12
	size = Vector2(s, s)
	custom_minimum_size = Vector2(s, s)
	queue_redraw()


func trigger_pulse(duration: float = 0.28) -> void:
	_pulse_timer = maxf(_pulse_timer, duration)
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var dirty := false
	_shimmer_accum += delta
	if _shimmer_accum >= SHIMMER_STEP_SEC:
		_shimmer_accum = fmod(_shimmer_accum, SHIMMER_STEP_SEC)
		_shimmer_frame = (_shimmer_frame + 1) % 4
		dirty = true

	if _pulse_timer > 0.0:
		_pulse_timer = maxf(0.0, _pulse_timer - delta)
		dirty = true

	if dirty:
		queue_redraw()


func _draw() -> void:
	draw_pixel_token(self, Vector2i.ZERO, compact, _shimmer_frame, _pulse_timer > 0.0)


static func draw_pixel_token(
	canvas: CanvasItem,
	pos: Vector2i,
	compact_10: bool = true,
	shimmer_step: int = 0,
	pulse_active: bool = false
) -> void:
	var step := posmod(shimmer_step, 4)
	if compact_10:
		_draw_token_10(canvas, pos.x, pos.y, step, pulse_active)
	else:
		_draw_token_12(canvas, pos.x, pos.y, step, pulse_active)


static func _draw_token_10(canvas: CanvasItem, x: int, y: int, step: int, pulse_active: bool) -> void:
	# 10x10 stepped circular outline (#0B1020)
	canvas.draw_rect(Rect2(x + 3, y, 4, 10), COL_OUTLINE)
	canvas.draw_rect(Rect2(x + 2, y + 1, 6, 8), COL_OUTLINE)
	canvas.draw_rect(Rect2(x + 1, y + 2, 8, 6), COL_OUTLINE)
	canvas.draw_rect(Rect2(x, y + 3, 10, 4), COL_OUTLINE)

	if pulse_active:
		canvas.draw_rect(Rect2(x + 3, y, 2, 1), COL_BLUE)
		canvas.draw_rect(Rect2(x + 5, y, 2, 1), COL_PINK)
		canvas.draw_rect(Rect2(x + 3, y + 9, 4, 1), COL_PINK)
		canvas.draw_rect(Rect2(x, y + 3, 1, 4), COL_BLUE)
		canvas.draw_rect(Rect2(x + 9, y + 3, 1, 4), COL_PINK)

	# Upper-left blue (#78E8FF) rim & lower-right pink (#FF7AD9) rim
	canvas.draw_rect(Rect2(x + 3, y + 1, 4, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 2, y + 2, 5, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 7, y + 2, 1, 1), COL_PINK)
	canvas.draw_rect(Rect2(x + 1, y + 3, 2, 4), COL_BLUE)
	canvas.draw_rect(Rect2(x + 7, y + 3, 2, 4), COL_PINK)
	canvas.draw_rect(Rect2(x + 2, y + 7, 1, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 3, y + 7, 5, 1), COL_PINK)
	canvas.draw_rect(Rect2(x + 3, y + 8, 4, 1), COL_PINK)

	# Center 4x4 dark dream well + crescent + reel hub
	canvas.draw_rect(Rect2(x + 3, y + 3, 4, 4), COL_WELL)
	canvas.draw_rect(Rect2(x + 3, y + 4, 1, 2), COL_BLUE)
	canvas.draw_rect(Rect2(x + 4, y + 6, 2, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 5, y + 4, 1, 1), COL_PINK)

	# 4-frame discrete glint highlight
	var glints: Array[Vector2i] = [
		Vector2i(x + 3, y + 1),
		Vector2i(x + 5, y + 1),
		Vector2i(x + 5, y + 4),
		Vector2i(x + 7, y + 7)
	]
	var gp: Vector2i = glints[step]
	canvas.draw_rect(Rect2(gp.x, gp.y, 1, 1), COL_GLINT)


static func _draw_token_12(canvas: CanvasItem, x: int, y: int, step: int, pulse_active: bool) -> void:
	# 12x12 stepped circular outline (#0B1020)
	canvas.draw_rect(Rect2(x + 4, y, 4, 12), COL_OUTLINE)
	canvas.draw_rect(Rect2(x + 2, y + 1, 8, 10), COL_OUTLINE)
	canvas.draw_rect(Rect2(x + 1, y + 2, 10, 8), COL_OUTLINE)
	canvas.draw_rect(Rect2(x, y + 4, 12, 4), COL_OUTLINE)

	if pulse_active:
		canvas.draw_rect(Rect2(x + 4, y, 4, 1), COL_BLUE)
		canvas.draw_rect(Rect2(x + 4, y + 11, 4, 1), COL_PINK)
		canvas.draw_rect(Rect2(x, y + 4, 1, 4), COL_BLUE)
		canvas.draw_rect(Rect2(x + 11, y + 4, 1, 4), COL_PINK)

	# Upper-left blue (#78E8FF) rim & lower-right pink (#FF7AD9) rim
	canvas.draw_rect(Rect2(x + 4, y + 1, 4, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 2, y + 2, 6, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 8, y + 2, 2, 1), COL_PINK)
	canvas.draw_rect(Rect2(x + 2, y + 3, 2, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 8, y + 3, 2, 1), COL_PINK)
	canvas.draw_rect(Rect2(x + 1, y + 4, 2, 4), COL_BLUE)
	canvas.draw_rect(Rect2(x + 9, y + 4, 2, 4), COL_PINK)
	canvas.draw_rect(Rect2(x + 2, y + 8, 1, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 3, y + 8, 7, 1), COL_PINK)
	canvas.draw_rect(Rect2(x + 2, y + 9, 8, 1), COL_PINK)
	canvas.draw_rect(Rect2(x + 4, y + 10, 4, 1), COL_PINK)

	# Center 6x6 dark dream well
	canvas.draw_rect(Rect2(x + 3, y + 3, 6, 6), COL_WELL)
	# Dream crescent (#78E8FF)
	canvas.draw_rect(Rect2(x + 4, y + 4, 1, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 3, y + 5, 1, 2), COL_BLUE)
	canvas.draw_rect(Rect2(x + 4, y + 7, 1, 1), COL_BLUE)
	canvas.draw_rect(Rect2(x + 5, y + 8, 2, 1), COL_BLUE)
	# Reel spindle / star (#FF7AD9)
	canvas.draw_rect(Rect2(x + 6, y + 4, 2, 2), COL_PINK)

	# 4-frame discrete glint highlight
	var glints: Array[Vector2i] = [
		Vector2i(x + 3, y + 2),
		Vector2i(x + 6, y + 1),
		Vector2i(x + 6, y + 4),
		Vector2i(x + 8, y + 9)
	]
	var gp: Vector2i = glints[step]
	canvas.draw_rect(Rect2(gp.x, gp.y, 1, 1), COL_GLINT)
