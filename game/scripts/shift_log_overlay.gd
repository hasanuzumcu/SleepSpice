extends Control

signal shift_started()
signal continue_shift_requested()
signal debug_skip_night2_requested()

const CARD_RECT_RESUME := Rect2i(14, 96, 242, 214)
const CARD_RECT_NEW := Rect2i(23, 106, 224, 166)

var resume_container: Control
var resume_title_label: Label
var resume_subtitle_label: Label
var save_line1_label: Label
var save_line2_label: Label
var save_line3_label: Label
var continue_button: Button
var reset_button: Button

var new_container: Control
var title_label: Label
var subtitle_label: Label
var prompt_label: Label
var name_input: LineEdit
var start_button: Button
var debug_night2_button: Button = null

var _is_resume_mode: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ui()


func _build_ui() -> void:
	# Mode A: Resume existing shift from SaveManager
	resume_container = Control.new()
	resume_container.position = Vector2.ZERO
	resume_container.size = Vector2(270, 480)
	resume_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resume_container.visible = false
	add_child(resume_container)

	resume_title_label = Label.new()
	resume_title_label.position = Vector2(CARD_RECT_RESUME.position.x + 12, CARD_RECT_RESUME.position.y + 12)
	resume_title_label.size = Vector2(CARD_RECT_RESUME.size.x - 24, 12)
	resume_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resume_title_label.text = tr("SHIFT_LOG_TITLE")
	resume_title_label.add_theme_color_override("font_color", Color("#E09F3E"))
	resume_container.add_child(resume_title_label)

	resume_subtitle_label = Label.new()
	resume_subtitle_label.position = Vector2(CARD_RECT_RESUME.position.x + 12, CARD_RECT_RESUME.position.y + 25)
	resume_subtitle_label.size = Vector2(CARD_RECT_RESUME.size.x - 24, 12)
	resume_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resume_subtitle_label.text = tr("SHIFT_LOG_SAVE_SUBTITLE")
	resume_subtitle_label.add_theme_color_override("font_color", Color("#39D98A"))
	resume_container.add_child(resume_subtitle_label)

	save_line1_label = Label.new()
	save_line1_label.position = Vector2(CARD_RECT_RESUME.position.x + 20, CARD_RECT_RESUME.position.y + 52)
	save_line1_label.size = Vector2(CARD_RECT_RESUME.size.x - 40, 12)
	save_line1_label.clip_text = true
	save_line1_label.add_theme_color_override("font_color", Color("#F4C95D"))
	resume_container.add_child(save_line1_label)

	save_line2_label = Label.new()
	save_line2_label.position = Vector2(CARD_RECT_RESUME.position.x + 20, CARD_RECT_RESUME.position.y + 67)
	save_line2_label.size = Vector2(CARD_RECT_RESUME.size.x - 40, 12)
	save_line2_label.clip_text = true
	save_line2_label.add_theme_color_override("font_color", Color("#E8ECF2"))
	resume_container.add_child(save_line2_label)

	save_line3_label = Label.new()
	save_line3_label.position = Vector2(CARD_RECT_RESUME.position.x + 20, CARD_RECT_RESUME.position.y + 82)
	save_line3_label.size = Vector2(CARD_RECT_RESUME.size.x - 40, 12)
	save_line3_label.clip_text = true
	save_line3_label.add_theme_color_override("font_color", Color("#9BA6B8"))
	resume_container.add_child(save_line3_label)

	continue_button = Button.new()
	continue_button.position = Vector2(CARD_RECT_RESUME.position.x + 16, CARD_RECT_RESUME.position.y + 110)
	continue_button.size = Vector2(200, 38)
	continue_button.custom_minimum_size = Vector2(200, 38)
	continue_button.focus_mode = Control.FOCUS_NONE
	continue_button.pressed.connect(_on_continue_pressed)
	resume_container.add_child(continue_button)

	reset_button = Button.new()
	reset_button.position = Vector2(CARD_RECT_RESUME.position.x + 16, CARD_RECT_RESUME.position.y + 156)
	reset_button.size = Vector2(200, 34)
	reset_button.custom_minimum_size = Vector2(200, 34)
	reset_button.focus_mode = Control.FOCUS_NONE
	reset_button.text = tr("SHIFT_LOG_RESET_BTN")
	reset_button.pressed.connect(_on_reset_pressed)
	resume_container.add_child(reset_button)

	# Mode B: New shift entry ledger
	new_container = Control.new()
	new_container.position = Vector2.ZERO
	new_container.size = Vector2(270, 480)
	new_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	new_container.visible = false
	add_child(new_container)

	title_label = Label.new()
	title_label.position = Vector2(CARD_RECT_NEW.position.x + 12, CARD_RECT_NEW.position.y + 14)
	title_label.size = Vector2(CARD_RECT_NEW.size.x - 24, 12)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.text = tr("SHIFT_LOG_TITLE")
	title_label.add_theme_color_override("font_color", Color("#E09F3E"))
	new_container.add_child(title_label)

	subtitle_label = Label.new()
	subtitle_label.position = Vector2(CARD_RECT_NEW.position.x + 12, CARD_RECT_NEW.position.y + 27)
	subtitle_label.size = Vector2(CARD_RECT_NEW.size.x - 24, 12)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.text = tr("SHIFT_LOG_SUBTITLE")
	subtitle_label.add_theme_color_override("font_color", Color("#8A95A6"))
	new_container.add_child(subtitle_label)

	prompt_label = Label.new()
	prompt_label.position = Vector2(CARD_RECT_NEW.position.x + 16, CARD_RECT_NEW.position.y + 52)
	prompt_label.size = Vector2(CARD_RECT_NEW.size.x - 32, 12)
	prompt_label.text = tr("SHIFT_LOG_PROMPT")
	prompt_label.add_theme_color_override("font_color", Color("#E8ECF2"))
	new_container.add_child(prompt_label)

	name_input = LineEdit.new()
	name_input.position = Vector2(CARD_RECT_NEW.position.x + 16, CARD_RECT_NEW.position.y + 67)
	name_input.size = Vector2(CARD_RECT_NEW.size.x - 32, 28)
	name_input.custom_minimum_size = Vector2(CARD_RECT_NEW.size.x - 32, 28)
	name_input.max_length = 14
	name_input.placeholder_text = tr("SHIFT_LOG_PLACEHOLDER")
	name_input.context_menu_enabled = false
	name_input.clear_button_enabled = false
	name_input.caret_blink = true
	name_input.text_submitted.connect(_on_text_submitted)
	new_container.add_child(name_input)

	start_button = Button.new()
	start_button.position = Vector2(CARD_RECT_NEW.position.x + 16, CARD_RECT_NEW.position.y + 110)
	start_button.size = Vector2(CARD_RECT_NEW.size.x - 32, 36)
	start_button.custom_minimum_size = Vector2(CARD_RECT_NEW.size.x - 32, 36)
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.text = tr("SHIFT_LOG_START_BTN")
	start_button.pressed.connect(_confirm_start)
	new_container.add_child(start_button)

	if OS.is_debug_build():
		debug_night2_button = Button.new()
		debug_night2_button.position = Vector2(39, 282)
		debug_night2_button.size = Vector2(192, 30)
		debug_night2_button.custom_minimum_size = Vector2(192, 30)
		debug_night2_button.focus_mode = Control.FOCUS_NONE
		debug_night2_button.text = tr("SHIFT_LOG_SKIP_N2_BTN")
		debug_night2_button.add_theme_stylebox_override(
			"normal",
			_make_debug_button_style(Color("#191326"), Color("#D4A5FF"))
		)
		debug_night2_button.add_theme_stylebox_override(
			"hover",
			_make_debug_button_style(Color("#191326"), Color("#E8ECF2"))
		)
		debug_night2_button.add_theme_stylebox_override(
			"pressed",
			_make_debug_button_style(Color("#110D1B"), Color("#E8ECF2"))
		)
		debug_night2_button.add_theme_color_override("font_color", Color("#D4A5FF"))
		debug_night2_button.add_theme_color_override("font_hover_color", Color("#D4A5FF"))
		debug_night2_button.add_theme_color_override("font_pressed_color", Color("#E8ECF2"))
		debug_night2_button.pressed.connect(_on_debug_skip_night2_pressed)
		add_child(debug_night2_button)


func open_logbook() -> void:
	visible = true
	if debug_night2_button != null:
		debug_night2_button.text = tr("SHIFT_LOG_SKIP_N2_BTN")
	if SaveManager.has_valid_save():
		_populate_resume_preview()
		_set_mode(true)
	else:
		_set_mode(false)
		if name_input != null:
			name_input.text = ""
			name_input.grab_focus()
	queue_redraw()


func _set_mode(resume_mode: bool) -> void:
	_is_resume_mode = resume_mode
	if resume_container != null:
		resume_container.visible = resume_mode
	if new_container != null:
		new_container.visible = not resume_mode
	if resume_mode and name_input != null:
		name_input.release_focus()
	if debug_night2_button != null:
		debug_night2_button.position = Vector2(39, 320) if resume_mode else Vector2(39, 282)
	queue_redraw()


func _populate_resume_preview() -> void:
	var preview: Dictionary = SaveManager.get_save_preview()
	if preview.is_empty():
		_set_mode(false)
		return

	var p_name := String(preview.get("player_name", tr("DEFAULT_PLAYER_NAME")))
	var s_night := int(preview.get("current_night", 1))
	var s_cr := int(preview.get("credits", 0))
	var s_xp := int(preview.get("xp", 0))
	var s_rank := int(preview.get("rank_level", 1))
	var s_trust := int(preview.get("trust", GameState.INITIAL_TRUST))
	var s_arch := int(preview.get("archive_count", 0))
	var s_upg := int(preview.get("upgrade_count", 0))

	var r_info: Dictionary = GameState.get_rank_info(s_rank)
	var r_title := tr(String(r_info.get("title_key", "RANK_1_TITLE")))

	resume_title_label.text = tr("SHIFT_LOG_TITLE")
	resume_subtitle_label.text = tr("SHIFT_LOG_SAVE_SUBTITLE")
	save_line1_label.text = GameState.tr_fmt("SHIFT_LOG_SAVE_LINE1", {
		"player_name": p_name,
		"level": str(s_rank),
		"title": r_title
	})
	save_line2_label.text = GameState.tr_fmt("SHIFT_LOG_SAVE_LINE2", {
		"night": str(s_night),
		"cr": str(s_cr),
		"xp": str(s_xp)
	})
	save_line3_label.text = GameState.tr_fmt("SHIFT_LOG_SAVE_LINE3", {
		"trust": str(s_trust),
		"archive": str(s_arch),
		"upgrades": str(s_upg),
		"total": str(GameState.SHOP_UPGRADES.size() + GameState.STREET_UPGRADES.size())
	})
	continue_button.text = GameState.tr_fmt("SHIFT_LOG_CONTINUE_STREET_BTN", {
		"night": str(s_night)
	})
	reset_button.text = tr("SHIFT_LOG_RESET_BTN")


func _on_continue_pressed() -> void:
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	if SaveManager.load_game():
		visible = false
		continue_shift_requested.emit()
	else:
		_set_mode(false)
		if name_input != null:
			name_input.text = ""
			name_input.grab_focus()


func _on_reset_pressed() -> void:
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	SaveManager.delete_save()
	GameState.reset_full_campaign(false)
	_set_mode(false)
	if name_input != null:
		name_input.text = ""
		name_input.grab_focus()


func _on_text_submitted(_submitted: String) -> void:
	_confirm_start()


func _confirm_start() -> void:
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	var raw_name := ""
	if name_input != null:
		raw_name = name_input.text.strip_edges()
		name_input.release_focus()
	GameState.player_name = raw_name
	visible = false
	shift_started.emit()


func _on_debug_skip_night2_pressed() -> void:
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	if not _is_resume_mode and name_input != null:
		name_input.release_focus()
		if not name_input.text.strip_edges().is_empty():
			GameState.player_name = name_input.text.strip_edges()
	if _is_resume_mode and SaveManager.has_valid_save():
		SaveManager.load_game()
	visible = false
	debug_skip_night2_requested.emit()


func _make_debug_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(0)
	box.anti_aliasing = false
	box.content_margin_left = 2.0
	box.content_margin_right = 2.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	return box


func _draw() -> void:
	# Dimmed noir backdrop blocking touches to underlying counter/deck
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.031, 0.047, 0.094, 0.84))

	var card := CARD_RECT_RESUME if _is_resume_mode else CARD_RECT_NEW
	var x := card.position.x
	var y := card.position.y
	var w := card.size.x
	var h := card.size.y

	# Crisp drop shadow & double-lined pixel ledger frame
	draw_rect(Rect2(x + 3, y + 3, w, h), Color("#060912"))
	draw_rect(Rect2(x, y, w, h), Color("#8A95A6"))
	draw_rect(Rect2(x + 1, y + 1, w - 2, h - 2), Color("#181C24"))
	draw_rect(Rect2(x + 3, y + 3, w - 6, h - 6), Color("#475263"))
	draw_rect(Rect2(x + 4, y + 4, w - 8, h - 8), Color("#10141D"))

	# Top amber accent rule & notebook binding rings
	draw_rect(Rect2(x + 4, y + 4, w - 8, 3), Color("#E09F3E"))
	for rx in range(x + 28, x + w - 24, 34):
		draw_rect(Rect2(rx, y - 3, 6, 7), Color("#181C24"))
		draw_rect(Rect2(rx + 1, y - 2, 4, 5), Color("#C9D1DC"))
		draw_rect(Rect2(rx + 2, y + 2, 2, 2), Color("#0B1020"))

	if _is_resume_mode:
		draw_rect(Rect2(x + 14, y + 40, w - 28, 1), Color("#2A313D"))
		draw_rect(Rect2(x + 14, y + 46, w - 28, 54), Color("#2A313D"))
		draw_rect(Rect2(x + 15, y + 47, w - 30, 52), Color("#151A24"))
		draw_rect(Rect2(x + 15, y + 47, 2, 52), Color("#39D98A"))
	else:
		draw_rect(Rect2(x + 14, y + 43, w - 28, 1), Color("#2A313D"))
