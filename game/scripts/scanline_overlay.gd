extends Control

const SCANLINE_ALPHA := 0.05

var scanlines_enabled: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = scanlines_enabled


func set_scanlines_enabled(enabled: bool) -> void:
	scanlines_enabled = enabled
	visible = scanlines_enabled
	queue_redraw()


func is_scanlines_enabled() -> bool:
	return scanlines_enabled


func _draw() -> void:
	if not scanlines_enabled:
		return
	var w: int = int(size.x)
	var h: int = int(size.y)
	var line_col: Color = Color(0.0, 0.0, 0.0, SCANLINE_ALPHA)
	for sy in range(0, h, 2):
		draw_rect(Rect2(0, sy, w, 1), line_col)
