extends Control

signal shift_started()

const CARD_RECT := Rect2i(23, 106, 224, 166)

var title_label: Label
var subtitle_label: Label
var prompt_label: Label
var name_input: LineEdit
var start_button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_ui()


func _build_ui() -> void:
	title_label = Label.new()
	title_label.position = Vector2(CARD_RECT.position.x + 12, CARD_RECT.position.y + 14)
	title_label.size = Vector2(CARD_RECT.size.x - 24, 12)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.text = tr("SHIFT_LOG_TITLE")
	title_label.add_theme_color_override("font_color", Color("#E09F3E"))
	add_child(title_label)

	subtitle_label = Label.new()
	subtitle_label.position = Vector2(CARD_RECT.position.x + 12, CARD_RECT.position.y + 27)
	subtitle_label.size = Vector2(CARD_RECT.size.x - 24, 12)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.text = tr("SHIFT_LOG_SUBTITLE")
	subtitle_label.add_theme_color_override("font_color", Color("#8A95A6"))
	add_child(subtitle_label)

	prompt_label = Label.new()
	prompt_label.position = Vector2(CARD_RECT.position.x + 16, CARD_RECT.position.y + 52)
	prompt_label.size = Vector2(CARD_RECT.size.x - 32, 12)
	prompt_label.text = tr("SHIFT_LOG_PROMPT")
	prompt_label.add_theme_color_override("font_color", Color("#E8ECF2"))
	add_child(prompt_label)

	name_input = LineEdit.new()
	name_input.position = Vector2(CARD_RECT.position.x + 16, CARD_RECT.position.y + 67)
	name_input.size = Vector2(CARD_RECT.size.x - 32, 28)
	name_input.custom_minimum_size = Vector2(CARD_RECT.size.x - 32, 28)
	name_input.max_length = 14
	name_input.placeholder_text = tr("SHIFT_LOG_PLACEHOLDER")
	name_input.context_menu_enabled = false
	name_input.clear_button_enabled = false
	name_input.caret_blink = true
	name_input.text_submitted.connect(_on_text_submitted)
	add_child(name_input)

	start_button = Button.new()
	start_button.position = Vector2(CARD_RECT.position.x + 16, CARD_RECT.position.y + 110)
	start_button.size = Vector2(CARD_RECT.size.x - 32, 36)
	start_button.custom_minimum_size = Vector2(CARD_RECT.size.x - 32, 36)
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.text = tr("SHIFT_LOG_START_BTN")
	start_button.pressed.connect(_confirm_start)
	add_child(start_button)


func open_logbook() -> void:
	visible = true
	if name_input != null:
		name_input.text = ""
		name_input.grab_focus()
	queue_redraw()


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


func _draw() -> void:
	# Dimmed noir backdrop blocking touches to underlying counter/deck
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.031, 0.047, 0.094, 0.84))

	var x := CARD_RECT.position.x
	var y := CARD_RECT.position.y
	var w := CARD_RECT.size.x
	var h := CARD_RECT.size.y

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

	# Header divider line
	draw_rect(Rect2(x + 14, y + 43, w - 28, 1), Color("#2A313D"))
