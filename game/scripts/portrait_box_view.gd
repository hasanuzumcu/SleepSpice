extends Control

var bg_color: Color = Color("#1B2845")
var rim_color: Color = Color("#3E5C76")
var glow_color: Color = Color("#E09F3E")
var mood: String = "anxious"
var visitor_style: String = "leyla"

var _portrait_texture: Texture2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true


func set_visitor_style(style_id: String) -> void:
	visitor_style = style_id if not style_id.is_empty() else "leyla"
	queue_redraw()


func set_portrait_path(portrait_path: String) -> void:
	_portrait_texture = _try_load_optional_texture(portrait_path)
	queue_redraw()


func _try_load_optional_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			return res
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func set_palette_and_mood(c_mid: Color, c_light: Color, c_glow: Color, new_mood: String) -> void:
	bg_color = c_mid
	rim_color = c_light
	glow_color = c_glow
	mood = new_mood
	queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)

	draw_rect(Rect2(0, 0, w, h), rim_color)
	draw_rect(Rect2(1, 1, w - 2, h - 2), bg_color)

	if _portrait_texture != null:
		var px := floori((float(w) - float(_portrait_texture.get_width())) * 0.5)
		var py := floori((float(h) - float(_portrait_texture.get_height())) * 0.5)
		draw_texture(_portrait_texture, Vector2(px, py))
		draw_rect(Rect2(0, 0, w, 1), rim_color)
		draw_rect(Rect2(0, h - 1, w, 1), rim_color)
		draw_rect(Rect2(0, 0, 1, h), rim_color)
		draw_rect(Rect2(w - 1, 0, 1, h), rim_color)
	elif visitor_style == "kerem":
		_draw_kerem_portrait(w, h)
	elif visitor_style == "selin":
		_draw_selin_portrait(w, h)
	elif visitor_style == "murat":
		_draw_murat_portrait(w, h)
	else:
		_draw_leyla_portrait_placeholder(w, h)

	var led := Color("#39D98A") if mood == "relieved" else glow_color
	draw_rect(Rect2(w - 4, 2, 2, 2), led)


func _draw_kerem_portrait(_w: int, h: int) -> void:
	var cx := 18
	var coat := Color("#2F2846").lerp(bg_color, 0.2)
	var hair_dark := Color("#13111A")
	var hair_main := Color("#232030")
	var skin := Color("#D8B89E")
	var shadow := Color("#A3816A")

	draw_rect(Rect2(cx - 13, 35, 26, h - 36), coat)
	draw_rect(Rect2(cx - 6, 32, 12, 6), Color("#4A345C"))
	draw_rect(Rect2(cx - 7, 13, 14, 17), skin)
	draw_rect(Rect2(cx - 5, 30, 10, 2), shadow)
	draw_rect(Rect2(cx - 9, 8, 18, 6), hair_dark)
	draw_rect(Rect2(cx - 8, 9, 16, 4), hair_main)
	draw_rect(Rect2(cx - 8, 13, 2, 10), hair_dark)
	draw_rect(Rect2(cx + 6, 13, 2, 10), hair_dark)

	var frame_col := Color("#D4A5FF") if mood != "hollow" else Color("#6B7280")
	draw_rect(Rect2(cx - 6, 19, 5, 4), frame_col)
	draw_rect(Rect2(cx + 1, 19, 5, 4), frame_col)
	draw_rect(Rect2(cx - 1, 20, 2, 1), frame_col)
	if mood == "relieved":
		draw_rect(Rect2(cx - 5, 21, 3, 1), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 2, 21, 3, 1), Color("#E8ECF2"))
	elif mood == "hollow":
		draw_rect(Rect2(cx - 5, 20, 3, 2), hair_dark)
		draw_rect(Rect2(cx + 2, 20, 3, 2), hair_dark)
	else:
		draw_rect(Rect2(cx - 4, 20, 2, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 3, 20, 2, 2), Color("#E8ECF2"))
	draw_rect(Rect2(cx - 2, 27, 4, 1), shadow)


func _draw_selin_portrait(_w: int, h: int) -> void:
	var cx := 18
	var coat := Color("#54202B").lerp(bg_color, 0.2)
	var hair_dark := Color("#180E10")
	var hair_main := Color("#2E191D")
	var skin := Color("#DFBDA4")
	var shadow := Color("#AA826A")
	var lip_col := Color("#B25962")

	draw_rect(Rect2(cx - 12, 35, 24, h - 36), coat)
	draw_rect(Rect2(cx - 3, 34, 6, h - 35), Color("#18141A"))
	draw_rect(Rect2(cx - 9, 9, 18, 23), hair_dark)
	draw_rect(Rect2(cx - 8, 10, 16, 21), hair_main)
	draw_rect(Rect2(cx - 6, 14, 12, 15), skin)
	draw_rect(Rect2(cx - 4, 29, 8, 2), skin)
	draw_rect(Rect2(cx - 7, 10, 14, 5), hair_main)
	draw_rect(Rect2(cx - 7, 15, 7, 2), hair_main)

	if mood == "relieved":
		draw_rect(Rect2(cx - 5, 21, 3, 1), hair_dark)
		draw_rect(Rect2(cx + 2, 21, 3, 1), hair_dark)
	elif mood == "hollow":
		draw_rect(Rect2(cx - 5, 20, 3, 3), hair_dark)
		draw_rect(Rect2(cx + 2, 20, 3, 3), hair_dark)
	else:
		draw_rect(Rect2(cx - 5, 20, 3, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 2, 20, 3, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx - 4, 20, 2, 2), hair_dark)
		draw_rect(Rect2(cx + 3, 20, 2, 2), hair_dark)
	draw_rect(Rect2(cx - 1, 27, 3, 1), shadow if mood == "hollow" else lip_col)


func _draw_murat_portrait(_w: int, h: int) -> void:
	var cx := 18
	var coat := Color("#5C4326").lerp(bg_color, 0.18)
	var coat_shadow := Color("#3D2B17")
	var coat_light := Color("#7D5C37")
	var vest_col := Color("#33261A")
	var shirt_col := Color("#C9BFA8")
	var hair_dark := Color("#1C1816")
	var hair_main := Color("#302824")
	var hair_silver := Color("#9EA6B2")
	var skin := Color("#D3AE90")
	var shadow := Color("#9E775C")
	var lip_col := Color("#8A5A52")

	# Tweed coat shoulders, lapels, vest & pocket-watch chain
	draw_rect(Rect2(cx - 13, 35, 26, h - 36), coat)
	draw_rect(Rect2(cx - 13, 35, 26, 2), coat_light)
	draw_rect(Rect2(cx - 5, 35, 10, h - 36), vest_col)
	draw_rect(Rect2(cx - 3, 34, 6, 5), shirt_col)
	draw_rect(Rect2(cx - 6, 35, 2, 10), coat_shadow)
	draw_rect(Rect2(cx + 4, 35, 2, 10), coat_shadow)
	draw_rect(Rect2(cx - 4, 42, 2, 1), Color("#E09F3E"))

	# Neck & face
	draw_rect(Rect2(cx - 3, 30, 6, 5), shadow)
	draw_rect(Rect2(cx - 7, 13, 14, 16), skin)
	draw_rect(Rect2(cx - 5, 29, 10, 2), skin)
	draw_rect(Rect2(cx - 7, 13, 14, 2), shadow)

	# Silver-streaked dark hair
	draw_rect(Rect2(cx - 8, 8, 16, 6), hair_dark)
	draw_rect(Rect2(cx - 7, 9, 14, 4), hair_main)
	draw_rect(Rect2(cx - 5, 10, 4, 1), hair_silver)
	draw_rect(Rect2(cx - 8, 13, 2, 9), hair_dark)
	draw_rect(Rect2(cx + 6, 13, 2, 9), hair_dark)
	draw_rect(Rect2(cx - 8, 15, 2, 4), hair_silver)
	draw_rect(Rect2(cx + 6, 15, 2, 4), hair_silver)

	# Brows & mood-driven eyes
	draw_rect(Rect2(cx - 5, 17, 3, 1), hair_dark)
	draw_rect(Rect2(cx + 2, 17, 3, 1), hair_dark)
	if mood == "relieved":
		draw_rect(Rect2(cx - 5, 20, 3, 1), hair_dark)
		draw_rect(Rect2(cx + 2, 20, 3, 1), hair_dark)
	elif mood == "hollow":
		draw_rect(Rect2(cx - 5, 19, 3, 3), hair_dark)
		draw_rect(Rect2(cx + 2, 19, 3, 3), hair_dark)
	else:
		draw_rect(Rect2(cx - 5, 19, 3, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 2, 19, 3, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx - 4, 19, 2, 2), hair_dark)
		draw_rect(Rect2(cx + 3, 19, 2, 2), hair_dark)
		draw_rect(Rect2(cx - 5, 21, 3, 1), shadow)
		draw_rect(Rect2(cx + 2, 21, 3, 1), shadow)

	# Neat mustache & mood-driven mouth
	draw_rect(Rect2(cx - 4, 24, 8, 2), hair_dark)
	draw_rect(Rect2(cx - 3, 24, 6, 1), hair_main)
	draw_rect(Rect2(cx - 4, 25, 1, 1), hair_silver)
	draw_rect(Rect2(cx + 3, 25, 1, 1), hair_silver)
	if mood == "relieved":
		draw_rect(Rect2(cx - 2, 28, 4, 1), Color("#9E6B64"))
		draw_rect(Rect2(cx - 3, 27, 1, 1), Color("#9E6B64"))
		draw_rect(Rect2(cx + 2, 27, 1, 1), Color("#9E6B64"))
	elif mood == "hollow":
		draw_rect(Rect2(cx - 2, 28, 4, 1), shadow)
	else:
		draw_rect(Rect2(cx - 2, 28, 4, 1), lip_col)


func _draw_leyla_portrait_placeholder(_w: int, h: int) -> void:
	var cx := 18

	var outline := Color("#10171A")
	var coat_shadow := Color("#1B302C")
	var coat_main := Color("#294740").lerp(bg_color, 0.16)
	var coat_light := Color("#3D665C").lerp(rim_color, 0.20)

	var hair_dark := Color("#1B110D")
	var hair_main := Color("#322018")
	var hair_hi := Color("#4A3125")

	var skin := Color("#D4B196")
	var shadow := Color("#A37E66")
	var lip_col := Color("#9E6B64")

	draw_rect(Rect2(cx - 11, 35, 22, 3), outline)
	draw_rect(Rect2(cx - 13, 38, 26, h - 39), outline)
	draw_rect(Rect2(cx - 10, 36, 20, 3), coat_main)
	draw_rect(Rect2(cx - 12, 39, 24, h - 40), coat_main)
	draw_rect(Rect2(cx - 11, 36, 4, 1), coat_light)
	draw_rect(Rect2(cx + 7, 36, 4, 1), coat_light)

	draw_rect(Rect2(cx - 4, 35, 8, 6), Color("#151A22"))
	draw_rect(Rect2(cx - 2, 31, 4, 5), shadow)
	draw_rect(Rect2(cx - 1, 31, 2, 4), skin)
	draw_rect(Rect2(cx - 1, 40, 2, h - 41), outline)

	draw_rect(Rect2(cx - 8, 5, 16, 2), outline)
	draw_rect(Rect2(cx - 11, 7, 22, 3), outline)
	draw_rect(Rect2(cx - 12, 10, 24, 24), outline)
	draw_rect(Rect2(cx - 7, 6, 14, 1), coat_light)
	draw_rect(Rect2(cx - 10, 7, 20, 3), coat_main)
	draw_rect(Rect2(cx - 11, 10, 22, 24), coat_main)
	draw_rect(Rect2(cx - 10, 33, 20, 2), coat_shadow)

	draw_rect(Rect2(cx - 9, 10, 18, 24), Color("#0D1217"))
	draw_rect(Rect2(cx - 8, 11, 16, 23), hair_dark)

	draw_rect(Rect2(cx - 6, 13, 12, 13), skin)
	draw_rect(Rect2(cx - 5, 26, 10, 3), skin)
	draw_rect(Rect2(cx - 3, 29, 6, 2), skin)
	draw_rect(Rect2(cx - 2, 31, 4, 1), shadow)

	draw_rect(Rect2(cx - 7, 10, 14, 4), hair_main)
	draw_rect(Rect2(cx, 10, 1, 3), hair_dark)
	draw_rect(Rect2(cx - 7, 13, 5, 3), hair_main)
	draw_rect(Rect2(cx + 2, 13, 5, 3), hair_main)
	draw_rect(Rect2(cx - 3, 14, 1, 3), hair_dark)
	draw_rect(Rect2(cx + 2, 14, 1, 3), hair_dark)

	draw_rect(Rect2(cx - 8, 14, 3, 25), hair_main)
	draw_rect(Rect2(cx + 5, 14, 3, 25), hair_main)
	draw_rect(Rect2(cx - 8, 39, 2, 4), hair_dark)
	draw_rect(Rect2(cx + 6, 39, 2, 4), hair_dark)
	draw_rect(Rect2(cx - 7, 19, 1, 7), hair_hi)
	draw_rect(Rect2(cx + 6, 20, 1, 7), hair_hi)
	draw_rect(Rect2(cx - 7, 34, 1, 5), hair_hi)
	draw_rect(Rect2(cx + 6, 34, 1, 5), hair_hi)

	draw_rect(Rect2(cx - 5, 19, 2, 1), hair_dark)
	draw_rect(Rect2(cx - 3, 18, 2, 1), hair_dark)
	draw_rect(Rect2(cx + 1, 18, 2, 1), hair_dark)
	draw_rect(Rect2(cx + 3, 19, 2, 1), hair_dark)

	if mood == "relieved":
		draw_rect(Rect2(cx - 5, 21, 3, 1), hair_dark)
		draw_rect(Rect2(cx + 2, 21, 3, 1), hair_dark)
		draw_rect(Rect2(cx - 1, 28, 3, 1), lip_col)
	elif mood == "hollow":
		draw_rect(Rect2(cx - 5, 20, 3, 3), hair_dark)
		draw_rect(Rect2(cx + 2, 20, 3, 3), hair_dark)
		draw_rect(Rect2(cx - 1, 28, 3, 1), shadow)
	else:
		draw_rect(Rect2(cx - 5, 20, 3, 1), outline)
		draw_rect(Rect2(cx + 2, 20, 3, 1), outline)
		draw_rect(Rect2(cx - 5, 21, 3, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 2, 21, 3, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx - 4, 21, 2, 2), hair_dark)
		draw_rect(Rect2(cx + 3, 21, 2, 2), hair_dark)
		draw_rect(Rect2(cx - 5, 23, 3, 1), shadow)
		draw_rect(Rect2(cx + 2, 23, 3, 1), shadow)
		draw_rect(Rect2(cx, 25, 1, 1), shadow)
		draw_rect(Rect2(cx - 1, 28, 3, 1), lip_col)
