extends Control

signal retry_night_requested()

const CARD_RECT := Rect2i(10, 22, 250, 438)
const ROW_START_Y := 70
const ROW_STRIDE := 88
const ROW_HEIGHT := 82
const ARCHIVE_BOX_RECT := Rect2i(18, 336, 234, 52)

var title_label: Label
var subtitle_label: Label
var archive_title_label: Label
var archive_note_label: Label
var retry_button: Button

var _row_headers: Array[Label] = []
var _row_badges: Array[Label] = []
var _row_notes: Array[Label] = []
var _row_colors: Array[Color] = [Color("#475263"), Color("#475263"), Color("#475263")]
var _archive_count: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ui()


func _build_ui() -> void:
	title_label = Label.new()
	title_label.position = Vector2(18, 32)
	title_label.size = Vector2(234, 12)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.text = tr("MORNING_TITLE")
	title_label.add_theme_color_override("font_color", Color("#F4C95D"))
	add_child(title_label)

	subtitle_label = Label.new()
	subtitle_label.position = Vector2(18, 46)
	subtitle_label.size = Vector2(234, 12)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.add_theme_color_override("font_color", Color("#8A95A6"))
	add_child(subtitle_label)

	for i in range(3):
		var ry := ROW_START_Y + i * ROW_STRIDE

		var hdr := Label.new()
		hdr.position = Vector2(24, ry + 6)
		hdr.size = Vector2(96, 12)
		hdr.clip_text = true
		hdr.add_theme_color_override("font_color", Color("#E8ECF2"))
		add_child(hdr)
		_row_headers.append(hdr)

		var badge := Label.new()
		badge.position = Vector2(104, ry + 6)
		badge.size = Vector2(142, 12)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		badge.clip_text = true
		add_child(badge)
		_row_badges.append(badge)

		var note := Label.new()
		note.position = Vector2(24, ry + 26)
		note.size = Vector2(222, 50)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.clip_text = true
		note.add_theme_constant_override("line_spacing", 1)
		note.add_theme_color_override("font_color", Color("#C9D1DC"))
		add_child(note)
		_row_notes.append(note)

	archive_title_label = Label.new()
	archive_title_label.position = Vector2(24, ARCHIVE_BOX_RECT.position.y + 7)
	archive_title_label.size = Vector2(222, 12)
	archive_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(archive_title_label)

	archive_note_label = Label.new()
	archive_note_label.position = Vector2(24, ARCHIVE_BOX_RECT.position.y + 22)
	archive_note_label.size = Vector2(222, 26)
	archive_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	archive_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	archive_note_label.add_theme_color_override("font_color", Color("#9BA6B8"))
	add_child(archive_note_label)

	retry_button = Button.new()
	retry_button.position = Vector2(22, 400)
	retry_button.size = Vector2(226, 42)
	retry_button.custom_minimum_size = Vector2(226, 42)
	retry_button.focus_mode = Control.FOCUS_NONE
	retry_button.text = tr("MORNING_RETRY_BTN")
	retry_button.pressed.connect(func() -> void:
		AudioManager.play_btn_click()
		AudioManager.haptic_light()
		visible = false
		retry_night_requested.emit()
	)
	add_child(retry_button)


func show_summary(night_num: int, results: Array[Dictionary], archive_total: int) -> void:
	_archive_count = archive_total
	title_label.text = tr("MORNING_TITLE")
	subtitle_label.text = GameState.tr_fmt("MORNING_SUBTITLE", {"night": str(night_num)})

	for i in range(3):
		if i < results.size():
			var entry := results[i]
			var cnum := "%02d" % int(entry.get("case_number", i + 1))
			var vname := tr(String(entry.get("visitor_name_key", "")))
			_row_headers[i].text = GameState.tr_fmt("MORNING_CASE_HEADER", {
				"num": cnum,
				"visitor": vname
			})

			var res_id := String(entry.get("result_id", "UNTOUCHED"))
			var patch_id := String(entry.get("applied_patch_id", ""))
			var col := Color(String(entry.get("status_color", "#FF3B4E")))
			_row_colors[i] = col

			_row_badges[i].text = _format_decision_badge(res_id, patch_id)
			_row_badges[i].add_theme_color_override("font_color", col)

			var m_key := String(entry.get("morning_key", ""))
			_row_notes[i].text = GameState.tr_fmt(m_key) if not m_key.is_empty() else ""
		else:
			_row_headers[i].text = ""
			_row_badges[i].text = ""
			_row_notes[i].text = ""
			_row_colors[i] = Color("#475263")

	archive_title_label.text = GameState.tr_fmt("MORNING_ARCHIVE_TOTAL", {
		"count": str(_archive_count)
	})
	var arch_col := Color("#D4A5FF") if _archive_count > 0 else Color("#8A95A6")
	archive_title_label.add_theme_color_override("font_color", arch_col)
	archive_note_label.text = tr("MORNING_ARCHIVE_NOTE_ACTIVE" if _archive_count > 0 else "MORNING_ARCHIVE_NOTE_EMPTY")

	visible = true
	queue_redraw()


func _format_decision_badge(result_id: String, patch_id: String) -> String:
	var p_name := tr(GameState.get_patch_name_key(patch_id)) if not patch_id.is_empty() else ""
	match result_id:
		"PATCH":
			return GameState.tr_fmt("MORNING_DECISION_PATCH", {"patch": p_name})
		"CUT":
			return tr("MORNING_DECISION_CUT")
		"COPY":
			return tr("MORNING_DECISION_COPY")
		"COPY_PATCH":
			return tr("MORNING_DECISION_COPY_PATCH")
		"COPY_CUT":
			return tr("MORNING_DECISION_COPY_CUT")
		"WRONG_FRAME":
			return tr("MORNING_DECISION_WRONG")
		"OVERHEAT":
			return tr("MORNING_DECISION_OVERHEAT")
		_:
			return tr("MORNING_DECISION_UNTOUCHED")


func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.031, 0.043, 0.082, 0.88))

	var x := CARD_RECT.position.x
	var y := CARD_RECT.position.y
	var w := CARD_RECT.size.x
	var h := CARD_RECT.size.y

	draw_rect(Rect2(x + 3, y + 3, w, h), Color("#050810"))
	draw_rect(Rect2(x, y, w, h), Color("#8A95A6"))
	draw_rect(Rect2(x + 1, y + 1, w - 2, h - 2), Color("#181C24"))
	draw_rect(Rect2(x + 3, y + 3, w - 6, h - 6), Color("#475263"))
	draw_rect(Rect2(x + 4, y + 4, w - 8, h - 8), Color("#10141D"))
	draw_rect(Rect2(x + 4, y + 4, w - 8, 3), Color("#F4C95D"))
	draw_rect(Rect2(x + 12, 63, w - 24, 1), Color("#2A313D"))

	# 3 visitor outcome cards
	for i in range(3):
		var ry := ROW_START_Y + i * ROW_STRIDE
		var bcol := _row_colors[i]
		draw_rect(Rect2(18, ry, 234, ROW_HEIGHT), Color("#2A313D"))
		draw_rect(Rect2(19, ry + 1, 232, ROW_HEIGHT - 2), Color("#151A24"))
		draw_rect(Rect2(19, ry + 1, 3, ROW_HEIGHT - 2), bcol)
		draw_rect(Rect2(24, ry + 21, 222, 1), Color("#252D3B"))

	# Black cassette archive summary box
	var ab_border := Color("#D4A5FF") if _archive_count > 0 else Color("#475263")
	var ab_bg := Color("#140C1C") if _archive_count > 0 else Color("#131720")
	draw_rect(Rect2(ARCHIVE_BOX_RECT), ab_border)
	draw_rect(Rect2(
		ARCHIVE_BOX_RECT.position.x + 1,
		ARCHIVE_BOX_RECT.position.y + 1,
		ARCHIVE_BOX_RECT.size.x - 2,
		ARCHIVE_BOX_RECT.size.y - 2
	), ab_bg)
