extends Control

var tape_label_text: String = ""
var reel_step: int = 0
var _reel_phase: float = 0.0
var _drive_speed: float = 0.0
var _tape_loaded: bool = false
var archive_count: int = 0
var archive_flash: float = 0.0
var is_burned: bool = false

@onready var label_node: Label = $CassetteLabel
@onready var archive_label: Label = $ArchiveLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	archive_count = GameState.black_tape_archive.size()
	_refresh_archive_text()
	GameState.black_tape_updated.connect(_on_black_tape_updated)


func set_tape_loaded(loaded: bool) -> void:
	_tape_loaded = loaded
	if not _tape_loaded:
		_drive_speed = 0.0
	queue_redraw()


func set_reel_drive_speed(speed: float) -> void:
	_drive_speed = speed


func set_case_tape_label(case_number: int, visitor_name_key: String) -> void:
	var num_str := "%02d" % maxi(1, case_number)
	var visitor_str := tr(visitor_name_key) if not visitor_name_key.is_empty() else ""
	tape_label_text = GameState.tr_fmt("HUD_CASSETTE_LABEL", {
		"num": num_str,
		"visitor": visitor_str
	})
	is_burned = false
	if label_node != null:
		label_node.text = tape_label_text
		label_node.add_theme_color_override("font_color", Color("#181C24"))
	queue_redraw()


func set_tape_label_key(label_key: String) -> void:
	tape_label_text = tr(label_key)
	is_burned = false
	if label_node != null:
		label_node.text = tape_label_text
		label_node.add_theme_color_override("font_color", Color("#181C24"))
	queue_redraw()


func set_burned(burned: bool) -> void:
	is_burned = burned
	if label_node != null:
		var col := Color("#FF3B4E") if is_burned else Color("#181C24")
		label_node.add_theme_color_override("font_color", col)
	queue_redraw()


func advance_reels(steps: int = 1) -> void:
	_reel_phase = fposmod(_reel_phase + float(steps), 8.0)
	reel_step = int(floor(_reel_phase)) % 8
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
	var dirty: bool = false
	if archive_flash > 0.0:
		archive_flash = maxf(0.0, archive_flash - delta)
		dirty = true
	if _tape_loaded and not is_burned and absf(_drive_speed) > 0.08:
		_reel_phase = fposmod(_reel_phase + _drive_speed * delta, 8.0)
		var next_step: int = int(floor(_reel_phase)) % 8
		if next_step != reel_step:
			reel_step = next_step
			dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)

	# Recessed cassette bay housing (0..w, 0..64)
	var shell_h := 64
	var outer_col := Color("#FF3B4E") if is_burned else Color("#475263")
	var body_col := Color("#2B1116") if is_burned else Color("#2A313D")
	draw_rect(Rect2(0, 0, w, shell_h), outer_col)
	draw_rect(Rect2(1, 1, w - 2, shell_h - 2), Color("#181C24"))
	draw_rect(Rect2(4, 4, w - 8, shell_h - 8), body_col)

	# Cream cassette sticker band (y: 7..25)
	var sticker_col := Color("#261217") if is_burned else Color("#C9D1DC")
	var stripe_col := Color("#FF3B4E") if is_burned else Color("#E09F3E")
	draw_rect(Rect2(5, 7, w - 10, 15), sticker_col)
	draw_rect(Rect2(5, 22, w - 10, 3), stripe_col)

	# Center magnetic window + two tape reels (y: 28..50)
	draw_rect(Rect2(11, 28, w - 22, 22), Color("#0B1020"))
	draw_rect(Rect2(12, 29, w - 24, 20), Color("#141821"))

	# Magnetic tape spool thickness hint (broken/melted if burned)
	if is_burned:
		draw_rect(Rect2(34, 36, 12, 5), Color("#4A121C"))
		draw_rect(Rect2(w - 46, 37, 12, 5), Color("#4A121C"))
		draw_rect(Rect2(47, 40, 4, 3), Color("#FF3B4E"))
	else:
		draw_rect(Rect2(34, 34, w - 68, 10), Color("#3A281E"))
		var tape_shift: int = reel_step % 3
		for sx in range(36 + tape_shift, w - 36, 3):
			draw_rect(Rect2(sx, 36, 1, 6), Color("#475263"))
		if _tape_loaded and absf(_drive_speed) > 0.25:
			draw_rect(Rect2(36, 35, w - 72, 1), Color("#78E8FF", 0.35))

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
	var active_spin: bool = (_tape_loaded and not is_burned and absf(_drive_speed) > 0.25)
	var rim_col: Color = Color("#78E8FF") if active_spin else Color("#475263")
	draw_rect(Rect2(center.x - 6, center.y - 6, 12, 12), rim_col)
	draw_rect(Rect2(center.x - 5, center.y - 5, 10, 10), Color("#E8ECF2"))
	draw_rect(Rect2(center.x - 3, center.y - 3, 6, 6), Color("#0B1020"))
	draw_rect(Rect2(center.x - 1, center.y - 1, 2, 2), Color("#475263"))

	var s: int = posmod(step, 8)
	match s:
		0:
			draw_rect(Rect2(center.x - 1, center.y - 5, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x - 1, center.y + 3, 2, 2), Color("#181C24"))
		1:
			draw_rect(Rect2(center.x + 2, center.y - 5, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x - 4, center.y + 3, 2, 2), Color("#181C24"))
		2:
			draw_rect(Rect2(center.x + 3, center.y - 3, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x - 5, center.y + 1, 2, 2), Color("#181C24"))
		3:
			draw_rect(Rect2(center.x + 3, center.y - 1, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x - 5, center.y - 1, 2, 2), Color("#181C24"))
		4:
			draw_rect(Rect2(center.x + 3, center.y + 2, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x - 5, center.y - 4, 2, 2), Color("#181C24"))
		5:
			draw_rect(Rect2(center.x + 1, center.y + 3, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x - 3, center.y - 5, 2, 2), Color("#181C24"))
		6:
			draw_rect(Rect2(center.x - 2, center.y + 3, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x, center.y - 5, 2, 2), Color("#181C24"))
		7:
			draw_rect(Rect2(center.x - 4, center.y + 2, 2, 2), Color("#181C24"))
			draw_rect(Rect2(center.x + 2, center.y - 4, 2, 2), Color("#181C24"))
