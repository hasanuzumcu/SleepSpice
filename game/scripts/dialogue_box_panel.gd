extends Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	# Crisp double-lined noir pixel frame
	draw_rect(Rect2(0, 0, w, h), Color("#8A95A6"))
	draw_rect(Rect2(1, 1, w - 2, h - 2), Color("#181C24"))
	draw_rect(Rect2(3, 3, w - 6, h - 6), Color("#475263"))
	draw_rect(Rect2(4, 4, w - 8, h - 8), Color("#10141D"))
