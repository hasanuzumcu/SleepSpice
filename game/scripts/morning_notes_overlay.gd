extends Control

signal shop_requested()

const SleepTokenIconScript := preload("res://scripts/sleep_token_icon.gd")

const CARD_RECT := Rect2i(8, 16, 254, 456)
const MAX_ROWS := 6
const ARCHIVE_BOX_RECT := Rect2i(14, 274, 242, 25)
const ECONOMY_BOX_RECT := Rect2i(14, 302, 242, 122)
const XP_BAR_RECT := Rect2i(22, 364, 226, 14)
const LEVEL_BANNER_RECT := Rect2i(22, 381, 226, 38)

var title_label: Label
var subtitle_label: Label
var archive_title_label: Label
var archive_note_label: Label

var token_icon: Control
var night_cr_label: Label
var night_xp_label: Label
var total_cr_label: Label
var rank_bonus_label: Label
var trust_tier_label: Label
var trust_delta_label: Label
var rank_header_label: Label
var xp_progress_label: Label
var level_up_title_label: Label
var level_up_desc_label: Label
var rank_hint_label: Label
var shop_button: Button

var _row_headers: Array[Label] = []
var _row_badges: Array[Label] = []
var _row_notes: Array[Label] = []
var _row_colors: Array[Color] = [
	Color("#475263"),
	Color("#475263"),
	Color("#475263"),
	Color("#475263"),
	Color("#475263"),
	Color("#475263")
]
var _active_row_count: int = 4
var _row_start_y: int = 50
var _row_stride: int = 54
var _row_height: int = 51
var _row_divider_offset: int = 15
var _archive_count: int = 0
var _xp_ratio: float = 0.0
var _is_max_rank: bool = false
var _leveled_up: bool = false
var _trust_color: Color = Color("#E09F3E")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ui()


func _build_ui() -> void:
	title_label = Label.new()
	title_label.position = Vector2(14, 23)
	title_label.size = Vector2(242, 12)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.text = tr("MORNING_TITLE")
	title_label.add_theme_color_override("font_color", Color("#F4C95D"))
	add_child(title_label)

	subtitle_label = Label.new()
	subtitle_label.position = Vector2(14, 35)
	subtitle_label.size = Vector2(242, 12)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.clip_text = true
	subtitle_label.add_theme_color_override("font_color", Color("#8A95A6"))
	add_child(subtitle_label)

	for i in range(MAX_ROWS):
		var hdr := Label.new()
		hdr.position = Vector2(20, 52 + i * 37)
		hdr.size = Vector2(100, 12)
		hdr.clip_text = true
		hdr.add_theme_color_override("font_color", Color("#E8ECF2"))
		add_child(hdr)
		_row_headers.append(hdr)

		var badge := Label.new()
		badge.position = Vector2(114, 52 + i * 37)
		badge.size = Vector2(136, 12)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		badge.clip_text = true
		add_child(badge)
		_row_badges.append(badge)

		var note := Label.new()
		note.position = Vector2(20, 65 + i * 37)
		note.size = Vector2(230, 22)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.clip_text = true
		note.add_theme_constant_override("line_spacing", 0)
		note.add_theme_color_override("font_color", Color("#C9D1DC"))
		add_child(note)
		_row_notes.append(note)

	archive_title_label = Label.new()
	archive_title_label.position = Vector2(18, 276)
	archive_title_label.size = Vector2(234, 12)
	archive_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	archive_title_label.clip_text = true
	add_child(archive_title_label)

	archive_note_label = Label.new()
	archive_note_label.position = Vector2(18, 287)
	archive_note_label.size = Vector2(234, 12)
	archive_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	archive_note_label.clip_text = true
	archive_note_label.add_theme_color_override("font_color", Color("#9BA6B8"))
	add_child(archive_note_label)

	token_icon = SleepTokenIconScript.new()
	token_icon.position = Vector2(20, 306)
	token_icon.call("setup_icon", true)
	add_child(token_icon)

	night_cr_label = Label.new()
	night_cr_label.position = Vector2(33, 305)
	night_cr_label.size = Vector2(147, 12)
	night_cr_label.clip_text = true
	night_cr_label.add_theme_color_override("font_color", Color("#78E8FF"))
	add_child(night_cr_label)

	night_xp_label = Label.new()
	night_xp_label.position = Vector2(182, 305)
	night_xp_label.size = Vector2(68, 12)
	night_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	night_xp_label.clip_text = true
	night_xp_label.add_theme_color_override("font_color", Color("#39D98A"))
	add_child(night_xp_label)

	total_cr_label = Label.new()
	total_cr_label.position = Vector2(20, 318)
	total_cr_label.size = Vector2(146, 12)
	total_cr_label.clip_text = true
	total_cr_label.add_theme_color_override("font_color", Color("#E8ECF2"))
	add_child(total_cr_label)

	rank_bonus_label = Label.new()
	rank_bonus_label.position = Vector2(166, 318)
	rank_bonus_label.size = Vector2(84, 12)
	rank_bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rank_bonus_label.clip_text = true
	rank_bonus_label.add_theme_color_override("font_color", Color("#E09F3E"))
	add_child(rank_bonus_label)

	trust_tier_label = Label.new()
	trust_tier_label.position = Vector2(32, 334)
	trust_tier_label.size = Vector2(152, 12)
	trust_tier_label.clip_text = true
	add_child(trust_tier_label)

	trust_delta_label = Label.new()
	trust_delta_label.position = Vector2(186, 334)
	trust_delta_label.size = Vector2(64, 12)
	trust_delta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	trust_delta_label.clip_text = true
	add_child(trust_delta_label)

	rank_header_label = Label.new()
	rank_header_label.position = Vector2(22, 350)
	rank_header_label.size = Vector2(226, 12)
	rank_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank_header_label.clip_text = true
	rank_header_label.add_theme_color_override("font_color", Color("#F4C95D"))
	add_child(rank_header_label)

	xp_progress_label = Label.new()
	xp_progress_label.position = Vector2(22, 365)
	xp_progress_label.size = Vector2(226, 12)
	xp_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_progress_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	xp_progress_label.clip_text = true
	xp_progress_label.add_theme_color_override("font_color", Color("#E8ECF2"))
	add_child(xp_progress_label)

	level_up_title_label = Label.new()
	level_up_title_label.position = Vector2(26, 384)
	level_up_title_label.size = Vector2(218, 12)
	level_up_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_up_title_label.clip_text = true
	level_up_title_label.add_theme_color_override("font_color", Color("#39D98A"))
	add_child(level_up_title_label)

	level_up_desc_label = Label.new()
	level_up_desc_label.position = Vector2(26, 397)
	level_up_desc_label.size = Vector2(218, 14)
	level_up_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_up_desc_label.clip_text = true
	level_up_desc_label.add_theme_color_override("font_color", Color("#F4C95D"))
	add_child(level_up_desc_label)

	rank_hint_label = Label.new()
	rank_hint_label.position = Vector2(26, 383)
	rank_hint_label.size = Vector2(218, 34)
	rank_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rank_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rank_hint_label.clip_text = true
	rank_hint_label.add_theme_constant_override("line_spacing", 1)
	rank_hint_label.add_theme_color_override("font_color", Color("#8A95A6"))
	add_child(rank_hint_label)

	shop_button = Button.new()
	shop_button.position = Vector2(18, 428)
	shop_button.size = Vector2(234, 36)
	shop_button.custom_minimum_size = Vector2(234, 36)
	shop_button.focus_mode = Control.FOCUS_NONE
	shop_button.text = tr("MORNING_STREET_BTN")
	shop_button.pressed.connect(func() -> void:
		AudioManager.play_btn_click()
		AudioManager.haptic_light()
		visible = false
		shop_requested.emit()
	)
	add_child(shop_button)


func show_summary(
	night_num: int,
	results: Array[Dictionary],
	archive_total: int,
	night_cr: int = 0,
	night_xp: int = 0,
	leveled_up: bool = false,
	night_trust_delta: int = 0
) -> void:
	_archive_count = archive_total
	_leveled_up = leveled_up

	title_label.text = tr("MORNING_TITLE")
	subtitle_label.text = GameState.tr_fmt("MORNING_SUBTITLE", {"night": str(night_num)})

	_active_row_count = clampi(maxi(4, results.size()), 4, MAX_ROWS)
	_row_start_y = 50
	var note_offset_y: int = 18
	var note_h: int = 30
	var hdr_h: int = 12
	var hdr_offset_y: int = 2
	var note_spacing: int = 1
	if _active_row_count == 5:
		_row_stride = 44
		_row_height = 42
		_row_divider_offset = 14
		note_offset_y = 16
		note_h = 24
		note_spacing = 0
	elif _active_row_count >= 6:
		_row_stride = 37
		_row_height = 36
		_row_divider_offset = 12
		hdr_offset_y = 1
		hdr_h = 11
		note_offset_y = 13
		note_h = 22
		note_spacing = 0
	else:
		_row_stride = 54
		_row_height = 51
		_row_divider_offset = 15

	for i in range(MAX_ROWS):
		var row_visible: bool = (i < _active_row_count)
		_row_headers[i].visible = row_visible
		_row_badges[i].visible = row_visible
		_row_notes[i].visible = row_visible
		if not row_visible:
			_row_headers[i].text = ""
			_row_badges[i].text = ""
			_row_notes[i].text = ""
			_row_colors[i] = Color("#475263")
			continue

		var ry: int = _row_start_y + i * _row_stride
		_row_headers[i].position = Vector2(20, ry + hdr_offset_y)
		_row_headers[i].size = Vector2(100, hdr_h)
		_row_badges[i].position = Vector2(114, ry + hdr_offset_y)
		_row_badges[i].size = Vector2(136, hdr_h)
		_row_notes[i].position = Vector2(20, ry + note_offset_y)
		_row_notes[i].size = Vector2(230, note_h)
		_row_notes[i].add_theme_constant_override("line_spacing", note_spacing)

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

	var rank_info: Dictionary = GameState.get_rank_info()
	var next_info: Dictionary = GameState.get_next_rank_info()
	var level := int(rank_info.get("level", 1))
	var rank_title := tr(String(rank_info.get("title_key", "RANK_1_TITLE")))
	var bonus_pct := int(rank_info.get("bonus_pct", 0))
	var total_bonus_pct: int = bonus_pct + GameState.get_shop_tier_bonus_pct()
	_is_max_rank = next_info.is_empty()
	_xp_ratio = GameState.get_rank_progress_ratio()

	night_cr_label.text = GameState.tr_fmt("MORNING_NIGHT_CR", {"cr": str(night_cr)})
	night_xp_label.text = GameState.tr_fmt("MORNING_NIGHT_XP", {"xp": str(night_xp)})
	total_cr_label.text = GameState.tr_fmt("MORNING_TOTAL_CR", {"cr": str(GameState.credits)})
	rank_bonus_label.text = GameState.tr_fmt("MORNING_RANK_BONUS", {"pct": str(total_bonus_pct)})

	var tier := GameState.get_trust_tier_info()
	var tier_title := tr(String(tier.get("title_key", "TRUST_TIER_FAMILIAR")))
	_trust_color = Color(String(tier.get("color", "#E09F3E")))
	trust_tier_label.text = GameState.tr_fmt("MORNING_TRUST_STATE", {
		"trust": str(GameState.trust),
		"tier": tier_title
	})
	trust_tier_label.add_theme_color_override("font_color", _trust_color)

	if night_trust_delta >= 0:
		trust_delta_label.text = GameState.tr_fmt("MORNING_TRUST_DELTA_POS", {"delta": str(night_trust_delta)})
		trust_delta_label.add_theme_color_override("font_color", Color("#39D98A") if night_trust_delta > 0 else Color("#8A95A6"))
	else:
		trust_delta_label.text = GameState.tr_fmt("MORNING_TRUST_DELTA_NEG", {"delta": str(night_trust_delta)})
		trust_delta_label.add_theme_color_override("font_color", Color("#FF3B4E"))
	rank_header_label.text = GameState.tr_fmt("MORNING_RANK_HEADER", {
		"level": str(level),
		"title": rank_title
	})

	if _is_max_rank:
		xp_progress_label.text = GameState.tr_fmt("MORNING_XP_MAX", {"xp": str(GameState.xp)})
		xp_progress_label.add_theme_color_override("font_color", Color("#F4C95D"))
	else:
		xp_progress_label.text = GameState.tr_fmt("MORNING_XP_PROGRESS", {
			"xp": str(GameState.xp),
			"next_xp": str(int(next_info.get("min_xp", GameState.xp)))
		})
		xp_progress_label.add_theme_color_override("font_color", Color("#E8ECF2"))

	level_up_title_label.visible = _leveled_up
	level_up_desc_label.visible = _leveled_up
	rank_hint_label.visible = not _leveled_up

	if _leveled_up:
		level_up_title_label.text = tr("MORNING_LEVEL_UP_TITLE")
		level_up_desc_label.text = GameState.tr_fmt("MORNING_LEVEL_UP_DESC", {
			"level": str(level),
			"title": rank_title,
			"pct": str(bonus_pct)
		})
	elif _is_max_rank:
		rank_hint_label.text = tr("MORNING_MAX_RANK_HINT")
	else:
		rank_hint_label.text = GameState.tr_fmt("MORNING_NEXT_RANK_HINT", {
			"rem": str(GameState.get_xp_to_next_rank())
		})

	shop_button.text = tr("MORNING_STREET_BTN")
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
	draw_rect(Rect2(x + 10, 48, w - 20, 1), Color("#2A313D"))

	# Visitor outcome cards (dynamic 4, 5 or 6 rows)
	for i in range(_active_row_count):
		var ry: int = _row_start_y + i * _row_stride
		var bcol: Color = _row_colors[i]
		draw_rect(Rect2(14, ry, 242, _row_height), Color("#2A313D"))
		draw_rect(Rect2(15, ry + 1, 240, _row_height - 2), Color("#151A24"))
		draw_rect(Rect2(15, ry + 1, 3, _row_height - 2), bcol)
		draw_rect(Rect2(20, ry + _row_divider_offset, 230, 1), Color("#252D3B"))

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

	# Economy & Rank box
	draw_rect(Rect2(ECONOMY_BOX_RECT), Color("#3A4454"))
	draw_rect(Rect2(
		ECONOMY_BOX_RECT.position.x + 1,
		ECONOMY_BOX_RECT.position.y + 1,
		ECONOMY_BOX_RECT.size.x - 2,
		ECONOMY_BOX_RECT.size.y - 2
	), Color("#131822"))
	draw_rect(Rect2(22, 331, 226, 1), Color("#252D3B"))
	draw_rect(Rect2(22, 348, 226, 1), Color("#252D3B"))

	# Crisp 9x9 pixel Trust eye-crescent icon at (20, 335)
	var tx := 20
	var ty := 335
	draw_rect(Rect2(tx + 2, ty, 5, 8), Color("#0B1020"))
	draw_rect(Rect2(tx + 1, ty + 1, 7, 6), Color("#0B1020"))
	draw_rect(Rect2(tx, ty + 3, 9, 2), Color("#0B1020"))
	draw_rect(Rect2(tx + 2, ty + 1, 5, 1), _trust_color)
	draw_rect(Rect2(tx + 1, ty + 2, 2, 1), _trust_color)
	draw_rect(Rect2(tx + 6, ty + 2, 2, 1), _trust_color)
	draw_rect(Rect2(tx + 1, ty + 3, 1, 2), _trust_color)
	draw_rect(Rect2(tx + 7, ty + 3, 1, 2), _trust_color)
	draw_rect(Rect2(tx + 1, ty + 5, 2, 1), _trust_color)
	draw_rect(Rect2(tx + 6, ty + 5, 2, 1), _trust_color)
	draw_rect(Rect2(tx + 2, ty + 6, 5, 1), _trust_color)
	draw_rect(Rect2(tx + 3, ty + 3, 3, 2), Color("#E8ECF2"))
	draw_rect(Rect2(tx + 4, ty + 3, 1, 2), Color("#0B1020"))

	# XP Progress bar
	var bar_border := Color("#F4C95D") if _is_max_rank else Color("#475263")
	draw_rect(Rect2(XP_BAR_RECT), bar_border)
	draw_rect(Rect2(
		XP_BAR_RECT.position.x + 1,
		XP_BAR_RECT.position.y + 1,
		XP_BAR_RECT.size.x - 2,
		XP_BAR_RECT.size.y - 2
	), Color("#0B1020"))
	var inner_w := XP_BAR_RECT.size.x - 2
	var fill_w := roundi(float(inner_w) * clampf(_xp_ratio, 0.0, 1.0))
	if fill_w > 0:
		var fill_col := Color("#5A471A") if _is_max_rank else Color("#1E6E4A")
		var top_col := Color("#F4C95D") if _is_max_rank else Color("#39D98A")
		draw_rect(Rect2(XP_BAR_RECT.position.x + 1, XP_BAR_RECT.position.y + 1, fill_w, XP_BAR_RECT.size.y - 2), fill_col)
		draw_rect(Rect2(XP_BAR_RECT.position.x + 1, XP_BAR_RECT.position.y + 1, fill_w, 1), top_col)

	# Level-up highlight banner or hint frame
	if _leveled_up:
		draw_rect(Rect2(LEVEL_BANNER_RECT), Color("#39D98A"))
		draw_rect(Rect2(
			LEVEL_BANNER_RECT.position.x + 1,
			LEVEL_BANNER_RECT.position.y + 1,
			LEVEL_BANNER_RECT.size.x - 2,
			LEVEL_BANNER_RECT.size.y - 2
		), Color("#0E261D"))
	else:
		draw_rect(Rect2(LEVEL_BANNER_RECT), Color("#252D3B"))
		draw_rect(Rect2(
			LEVEL_BANNER_RECT.position.x + 1,
			LEVEL_BANNER_RECT.position.y + 1,
			LEVEL_BANNER_RECT.size.x - 2,
			LEVEL_BANNER_RECT.size.y - 2
		), Color("#0F141D"))
