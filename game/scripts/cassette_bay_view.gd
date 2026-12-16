extends Control

var tape_label_text: String = ""
var reel_step: int = 0
var archive_count: int = 0
var archive_flash: float = 0.0

@onready var label_node: Label = $CassetteLabel
@onready var archive_label: Label = $ArchiveLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh_archive_text()
	GameState.black_tape_updated.connect(_on_black_tape_updated)


func set_tape_label_key(label_key: String) -> void:
	tape_label_text = tr(label_key)
	if label_node != null:
		label_node.text = tape_label_text
	queue_redraw()


func advance_reels(steps: int = 1) -> void:
	reel_step = posmod(reel_step + steps, 4)
	queue_redraw()


func trigger_archive_flash() -> void:
	archive_flash = 0.45
	queue_redraw()


func _on_black_tape_updated(total: int) -> void:
	archive_count = total
	_refresh_archive_text()
	queue_redraw()


func _refresh_archive_text() -> void:
	if archive_label != null:
		archive_label.text = GameState.tr_fmt("HUD_ARCHIVE_COUNT", {"count": str(archive_count)})
		var col := Color("#D4A5FF") if archive_count > 0 else Color("#8A95A6")
		archive_label.add_theme_color_override("font_color", col)


func _process(delta: float) -> void:
	if archive_flash > 0.0:
		archive_flash = maxf(0.0, archive_flash - delta)
		queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)

	# Recessed cassette bay housing (0..w, 0..64)
	var shell_h := 64
	draw_rect(Rect2(0, 0, w, shell_h), Color("#475263"))
	draw_rect(Rect2(1, 1, w - 2, shell_h - 2), Color("#181C24"))
	draw_rect(Rect2(4, 4, w - 8, shell_h - 8), Color("#2A313D"))

	# Cream cassette sticker band (y: 8..24)
	draw_rect(Rect2(7, 7, w - 14, 15), Color("#C9D1DC"))
	draw_rect(Rect2(7, 22, w - 14, 3), Color("#E09F3E"))

	# Center magnetic window + two tape reels (y: 28..52)
	draw_rect(Rect2(11, 28, w - 22, 22), Color("#0B1020"))
	draw_rect(Rect2(12, 29, w - 24, 20), Color("#141821"))

	# Magnetic tape spool thickness hint
	draw_rect(Rect2(34, 34, w - 68, 10), Color("#3A281E"))
	for sx in range(36, w - 36, 3):
		draw_rect(Rect2(sx, 36, 1, 6), Color("#475263"))

	_draw_pixel_reel(Vector2i(23, 39), reel_step)
	_draw_pixel_reel(Vector2i(w - 24, 39), reel_step)

	# Bottom black cassette archive status bar (y: 66..h)
	var arch_border := Color("#D4A5FF") if archive_flash > 0.0 else Color("#2A313D")
	var arch_bg := Color("#140C1C") if (archive_count > 0 or archive_flash > 0.0) else Color("#12151C")
	draw_rect(Rect2(0, 66, w, h - 66), arch_border)
	draw_rect(Rect2(1, 67, w - 2, h - 68), arch_bg)
	var led_col := Color("#D4A5FF") if archive_count > 0 else Color("#475263")
	draw_rect(Rect2(4, 72, 4, 4), led_col)


func _draw_pixel_reel(center: Vector2i, step: int) -> void:
	draw_rect(Rect2(center.x - 6, center.y - 6, 12, 12), Color("#475263"))
	draw_rect(Rect2(center.x - 5, center.y - 5, 10, 10), Color("#E8ECF2"))
	draw_rect(Rect2(center.x - 3, center.y - 3, 6, 6), Color("#0B1020"))

	# Rotating pixel spokes (4 discrete steps, zero fractional coords)
	match step:
		0:
			draw_rect(Rect2(center.x - 1, center.y - 5, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x - 1, center.y + 3, 2, 2), Color("#181C24"))
		1:
			draw_rect(Rect2(center.x + 3, center.y - 4, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x - 5, center.y + 2, 2, 2), Color("#181C24"))
		2:
			draw_rect(Rect2(center.x - 5, center.y - 1, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x + 3, center.y - 1, 2, 2), Color("#181C24"))
		3:
			draw_rect(Rect2(center.x - 5, center.y - 4, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x + 3, center.y + 2, 2, 2), Color("#181C24"))
