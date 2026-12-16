extends Node

const CSV_PATH := "res://locales/tr.csv"
const FONT_PATH := "res://assets/fonts/somnium_pixel.fnt"
const TARGET_LOCALE := "tr"


func _enter_tree() -> void:
	_load_csv_translations()
	_apply_pixel_theme()


func _load_csv_translations() -> void:
	if FileAccess.file_exists(CSV_PATH):
		var file := FileAccess.open(CSV_PATH, FileAccess.READ)
		if file != null:
			var header := file.get_csv_line(",")
			var col_idx := header.find(TARGET_LOCALE)
			if col_idx == -1:
				col_idx = 1
			var translation := Translation.new()
			translation.locale = TARGET_LOCALE
			while not file.eof_reached():
				var row := file.get_csv_line(",")
				if row.size() > col_idx:
					var key := row[0].strip_edges()
					if not key.is_empty():
						translation.add_message(key, row[col_idx].c_unescape())
			TranslationServer.add_translation(translation)
	TranslationServer.set_locale(TARGET_LOCALE)


func _apply_pixel_theme() -> void:
	var default_theme := ThemeDB.get_default_theme()
	default_theme.default_font_size = 8

	var pixel_font: FontFile = null
	if ResourceLoader.exists(FONT_PATH):
		var res := ResourceLoader.load(FONT_PATH)
		if res is FontFile:
			pixel_font = res
	if pixel_font == null and FileAccess.file_exists(FONT_PATH):
		var fallback := FontFile.new()
		if fallback.load_bitmap_font(FONT_PATH) == OK:
			pixel_font = fallback

	if pixel_font != null:
		pixel_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		pixel_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		default_theme.default_font = pixel_font

	var normal_box := _make_pixel_box(Color("#2A313D"), Color("#475263"))
	var hover_box := _make_pixel_box(Color("#343D4C"), Color("#E8ECF2"))
	var pressed_box := _make_pixel_box(Color("#181C24"), Color("#E09F3E"))
	var disabled_box := _make_pixel_box(Color("#181C24"), Color("#2A313D"))
	var focus_box := _make_pixel_box(Color(0, 0, 0, 0), Color("#E09F3E"))

	default_theme.set_stylebox("normal", "Button", normal_box)
	default_theme.set_stylebox("hover", "Button", hover_box)
	default_theme.set_stylebox("pressed", "Button", pressed_box)
	default_theme.set_stylebox("disabled", "Button", disabled_box)
	default_theme.set_stylebox("focus", "Button", focus_box)

	default_theme.set_color("font_color", "Button", Color("#E8ECF2"))
	default_theme.set_color("font_hover_color", "Button", Color("#E8ECF2"))
	default_theme.set_color("font_pressed_color", "Button", Color("#E09F3E"))
	default_theme.set_color("font_disabled_color", "Button", Color("#475263"))
	default_theme.set_color("font_color", "Label", Color("#E8ECF2"))

	var input_normal := _make_pixel_box(Color("#0B1020"), Color("#475263"))
	input_normal.content_margin_left = 5.0
	input_normal.content_margin_right = 5.0
	var input_focus := _make_pixel_box(Color("#0B1020"), Color("#E09F3E"))
	input_focus.content_margin_left = 5.0
	input_focus.content_margin_right = 5.0

	default_theme.set_stylebox("normal", "LineEdit", input_normal)
	default_theme.set_stylebox("focus", "LineEdit", input_focus)
	default_theme.set_stylebox("read_only", "LineEdit", disabled_box)
	default_theme.set_color("font_color", "LineEdit", Color("#E8ECF2"))
	default_theme.set_color("font_placeholder_color", "LineEdit", Color("#5B677A"))
	default_theme.set_color("caret_color", "LineEdit", Color("#E09F3E"))
	default_theme.set_color("selection_color", "LineEdit", Color("#3E5C76"))


func _make_pixel_box(bg: Color, border: Color) -> StyleBoxFlat:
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
