extends Control

const WINDOW_RECT := Rect2i(57, 13, 156, 80)

var rain_color: Color = Color("#3E5C76")
var glow_color: Color = Color("#E09F3E")
var dark_color: Color = Color("#0B1020")
var mid_color: Color = Color("#1B2845")
var visitor_mood: String = "anxious"
var visitor_style: String = "leyla"

var _actor_texture: Texture2D = null
var _rain_drops: Array[Vector2i] = []
var _rain_accum: float = 0.0
var _breath_accum: float = 0.0
var _breath_offset: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_init_rain()


func _init_rain() -> void:
	_rain_drops.clear()
	for i in range(28):
		var rx := WINDOW_RECT.position.x + ((i * 19 + 7) % WINDOW_RECT.size.x)
		var ry := WINDOW_RECT.position.y + ((i * 23 + 11) % WINDOW_RECT.size.y)
		_rain_drops.append(Vector2i(rx, ry))


func set_visitor_style(style_id: String) -> void:
	visitor_style = style_id if not style_id.is_empty() else "leyla"
	queue_redraw()


func set_actor_sprite_path(sprite_path: String) -> void:
	_actor_texture = _try_load_optional_texture(sprite_path)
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


func set_live_palette(c_dark: Color, c_mid: Color, c_light: Color, c_glow: Color) -> void:
	dark_color = c_dark
	mid_color = c_mid
	rain_color = c_light
	glow_color = c_glow
	queue_redraw()


func set_visitor_mood(mood: String) -> void:
	visitor_mood = mood
	queue_redraw()


func _process(delta: float) -> void:
	var dirty := false
	_rain_accum += delta
	if _rain_accum >= 0.055:
		_rain_accum = 0.0
		for i in range(_rain_drops.size()):
			var p := _rain_drops[i]
			p.x -= 1
			p.y += 3
			if p.y >= WINDOW_RECT.end.y - 3:
				p.y = WINDOW_RECT.position.y + (i % 5)
				p.x = WINDOW_RECT.position.x + ((p.x - WINDOW_RECT.position.x + 37 + i * 7) % WINDOW_RECT.size.x)
			if p.x <= WINDOW_RECT.position.x + 1:
				p.x = WINDOW_RECT.end.x - 3
			_rain_drops[i] = p
		dirty = true

	_breath_accum += delta
	var next_bob := 1 if fmod(_breath_accum, 1.8) >= 0.9 else 0
	if next_bob != _breath_offset:
		_breath_offset = next_bob
		dirty = true

	if dirty:
		queue_redraw()


func _draw() -> void:
	_draw_window_rain()
	if _actor_texture != null:
		_draw_custom_actor_sprite()
	elif visitor_style == "kerem":
		_draw_kerem_graybox()
	elif visitor_style == "selin":
		_draw_selin_graybox()
	elif visitor_style == "murat":
		_draw_murat_graybox()
	else:
		_draw_visitor_graybox()


func _draw_custom_actor_sprite() -> void:
	var tw := _actor_texture.get_width()
	var th := _actor_texture.get_height()
	if tw == int(size.x) and th == int(size.y):
		draw_texture(_actor_texture, Vector2(0, _breath_offset))
	else:
		var px := floori((size.x - float(tw)) * 0.5)
		var py := maxi(0, 138 - th + _breath_offset)
		draw_texture(_actor_texture, Vector2(px, py))


func _draw_window_rain() -> void:
	for i in range(_rain_drops.size()):
		var p := _rain_drops[i]
		var col := glow_color if (i % 6 == 0) else rain_color
		if WINDOW_RECT.has_point(p):
			draw_rect(Rect2(p.x, p.y, 1, 2), col)
		var tail := Vector2i(p.x + 1, p.y - 2)
		if WINDOW_RECT.has_point(tail):
			draw_rect(Rect2(tail.x, tail.y, 1, 2), col)


func _draw_counter_cassette(cx: int, skin_col: Color, skin_shadow: Color, coat_main: Color, coat_shadow: Color, outline: Color) -> void:
	var cy := 119
	draw_rect(Rect2(cx - 24, 114, 12, 10), outline)
	draw_rect(Rect2(cx - 23, 115, 10, 8), coat_main)
	draw_rect(Rect2(cx + 12, 114, 12, 10), outline)
	draw_rect(Rect2(cx + 13, 115, 10, 8), coat_shadow)

	draw_rect(Rect2(cx - 15, cy + 2, 6, 7), skin_col)
	draw_rect(Rect2(cx - 15, cy + 8, 6, 1), skin_shadow)
	draw_rect(Rect2(cx + 9, cy + 2, 6, 7), skin_col)
	draw_rect(Rect2(cx + 9, cy + 8, 6, 1), skin_shadow)

	draw_rect(Rect2(cx - 11, cy, 22, 13), Color("#10141A"))
	draw_rect(Rect2(cx - 10, cy + 1, 20, 11), Color("#2A313D"))
	var tape_accent := Color("#39D98A") if visitor_mood == "relieved" else glow_color
	draw_rect(Rect2(cx - 8, cy + 3, 16, 3), tape_accent)
	draw_rect(Rect2(cx - 6, cy + 7, 3, 3), Color("#0B1020"))
	draw_rect(Rect2(cx + 3, cy + 7, 3, 3), Color("#0B1020"))


func _draw_kerem_graybox() -> void:
	var cx := 135
	var by := 33 + _breath_offset
	var outline := Color("#0E0C16")
	var coat_shadow := Color("#1E1A2D").lerp(dark_color, 0.25)
	var coat_main := Color("#2F2846").lerp(mid_color, 0.22)
	var coat_light := Color("#4D4270").lerp(rain_color, 0.25)
	var hair_dark := Color("#13111A")
	var hair_main := Color("#232030")
	var skin_col := Color("#D8B89E")
	var skin_shadow := Color("#A3816A")

	# Broad wool coat shoulders & high collar
	draw_rect(Rect2(cx - 22, by + 51, 44, 6), outline)
	draw_rect(Rect2(cx - 27, by + 57, 54, 34), outline)
	draw_rect(Rect2(cx - 21, by + 52, 42, 6), coat_main)
	draw_rect(Rect2(cx - 26, by + 58, 52, 32), coat_main)
	draw_rect(Rect2(cx - 25, by + 57, 8, 1), coat_light)
	draw_rect(Rect2(cx + 17, by + 57, 8, 1), coat_light)

	# Scarf & neck
	draw_rect(Rect2(cx - 8, by + 46, 16, 10), Color("#4A345C"))
	draw_rect(Rect2(cx - 4, by + 43, 8, 5), skin_shadow)

	# Angular face & short tousled dark hair
	draw_rect(Rect2(cx - 9, by + 18, 18, 23), skin_col)
	draw_rect(Rect2(cx - 7, by + 41, 14, 3), skin_col)
	draw_rect(Rect2(cx - 4, by + 44, 8, 2), skin_shadow)

	draw_rect(Rect2(cx - 11, by + 11, 22, 8), hair_dark)
	draw_rect(Rect2(cx - 10, by + 12, 20, 6), hair_main)
	draw_rect(Rect2(cx - 10, by + 18, 3, 12), hair_dark)
	draw_rect(Rect2(cx + 7, by + 18, 3, 12), hair_dark)
	draw_rect(Rect2(cx - 5, by + 18, 4, 3), hair_main)
	draw_rect(Rect2(cx + 2, by + 18, 3, 2), hair_main)

	# Wireframe glasses & eyes
	var frame_col := Color("#D4A5FF") if visitor_mood != "hollow" else Color("#6B7280")
	draw_rect(Rect2(cx - 8, by + 27, 7, 6), frame_col)
	draw_rect(Rect2(cx + 1, by + 27, 7, 6), frame_col)
	draw_rect(Rect2(cx - 1, by + 29, 2, 1), frame_col)
	draw_rect(Rect2(cx - 7, by + 28, 5, 4), Color("#181624"))
	draw_rect(Rect2(cx + 2, by + 28, 5, 4), Color("#181624"))
	if visitor_mood == "relieved":
		draw_rect(Rect2(cx - 6, by + 30, 3, 1), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 3, by + 30, 3, 1), Color("#E8ECF2"))
		draw_rect(Rect2(cx - 2, by + 39, 4, 1), skin_shadow)
	elif visitor_mood == "hollow":
		draw_rect(Rect2(cx - 3, by + 39, 6, 1), skin_shadow)
	else:
		draw_rect(Rect2(cx - 5, by + 29, 2, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 4, by + 29, 2, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx - 2, by + 39, 4, 1), Color("#8B5E5E"))

	_draw_counter_cassette(cx, skin_col, skin_shadow, coat_main, coat_shadow, outline)


func _draw_selin_graybox() -> void:
	var cx := 135
	var by := 34 + _breath_offset
	var outline := Color("#160A0D")
	var coat_shadow := Color("#36151C").lerp(dark_color, 0.22)
	var coat_main := Color("#54202B").lerp(mid_color, 0.20)
	var coat_light := Color("#7A3140").lerp(rain_color, 0.22)
	var hair_dark := Color("#180E10")
	var hair_main := Color("#2E191D")
	var skin_col := Color("#DFBDA4")
	var skin_shadow := Color("#AA826A")
	var lip_col := Color("#B25962")

	# Trench coat with crisp lapels
	draw_rect(Rect2(cx - 19, by + 51, 38, 5), outline)
	draw_rect(Rect2(cx - 25, by + 56, 50, 35), outline)
	draw_rect(Rect2(cx - 18, by + 52, 36, 5), coat_main)
	draw_rect(Rect2(cx - 24, by + 57, 48, 33), coat_main)
	draw_rect(Rect2(cx - 9, by + 50, 5, 18), coat_light)
	draw_rect(Rect2(cx + 4, by + 50, 5, 18), coat_light)
	draw_rect(Rect2(cx - 4, by + 50, 8, 22), Color("#18141A"))
	draw_rect(Rect2(cx - 3, by + 45, 6, 6), skin_col)

	# Sharp bob hair & tense expression
	draw_rect(Rect2(cx - 12, by + 13, 24, 30), hair_dark)
	draw_rect(Rect2(cx - 11, by + 14, 22, 27), hair_main)
	draw_rect(Rect2(cx - 8, by + 20, 16, 20), skin_col)
	draw_rect(Rect2(cx - 6, by + 40, 12, 3), skin_col)
	draw_rect(Rect2(cx - 3, by + 43, 6, 2), skin_col)

	# Side-swept dark bangs
	draw_rect(Rect2(cx - 9, by + 15, 18, 6), hair_main)
	draw_rect(Rect2(cx - 9, by + 21, 9, 3), hair_main)
	draw_rect(Rect2(cx - 11, by + 20, 3, 24), hair_dark)
	draw_rect(Rect2(cx + 8, by + 20, 3, 24), hair_dark)

	var eye_y := by + 29
	draw_rect(Rect2(cx - 6, eye_y - 2, 4, 1), hair_dark)
	draw_rect(Rect2(cx + 2, eye_y - 2, 4, 1), hair_dark)
	if visitor_mood == "relieved":
		draw_rect(Rect2(cx - 6, eye_y + 1, 4, 1), hair_dark)
		draw_rect(Rect2(cx + 2, eye_y + 1, 4, 1), hair_dark)
		draw_rect(Rect2(cx - 2, by + 39, 4, 1), lip_col)
	elif visitor_mood == "hollow":
		draw_rect(Rect2(cx - 6, eye_y, 4, 3), hair_dark)
		draw_rect(Rect2(cx + 2, eye_y, 4, 3), hair_dark)
		draw_rect(Rect2(cx - 2, by + 39, 4, 1), skin_shadow)
	else:
		draw_rect(Rect2(cx - 6, eye_y, 4, 3), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 2, eye_y, 4, 3), Color("#E8ECF2"))
		draw_rect(Rect2(cx - 5, eye_y + 1, 2, 2), hair_dark)
		draw_rect(Rect2(cx + 3, eye_y + 1, 2, 2), hair_dark)
		draw_rect(Rect2(cx - 2, by + 39, 4, 1), lip_col)

	_draw_counter_cassette(cx, skin_col, skin_shadow, coat_main, coat_shadow, outline)


func _draw_murat_graybox() -> void:
	var cx := 135
	var by := 33 + _breath_offset
	var outline := Color("#16100A")
	var coat_shadow := Color("#3D2B17").lerp(dark_color, 0.22)
	var coat_main := Color("#5C4326").lerp(mid_color, 0.18)
	var coat_light := Color("#7D5C37").lerp(rain_color, 0.20)
	var vest_col := Color("#33261A")
	var shirt_col := Color("#C9BFA8")
	var hair_dark := Color("#1C1816")
	var hair_main := Color("#302824")
	var hair_silver := Color("#9EA6B2")
	var skin_col := Color("#D3AE90")
	var skin_shadow := Color("#9E775C")
	var lip_col := Color("#8A5A52")

	# Warm brown tweed coat shoulders, lapels & vest
	draw_rect(Rect2(cx - 21, by + 51, 42, 6), outline)
	draw_rect(Rect2(cx - 27, by + 57, 54, 34), outline)
	draw_rect(Rect2(cx - 20, by + 52, 40, 6), coat_main)
	draw_rect(Rect2(cx - 26, by + 58, 52, 32), coat_main)
	draw_rect(Rect2(cx - 25, by + 57, 9, 1), coat_light)
	draw_rect(Rect2(cx + 16, by + 57, 9, 1), coat_light)
	draw_rect(Rect2(cx - 16, by + 64, 2, 26), coat_shadow)
	draw_rect(Rect2(cx + 14, by + 64, 2, 26), coat_shadow)

	# Tweed lapels, dark vest & shirt collar
	draw_rect(Rect2(cx - 9, by + 52, 4, 18), coat_light)
	draw_rect(Rect2(cx + 5, by + 52, 4, 18), coat_light)
	draw_rect(Rect2(cx - 6, by + 52, 12, 34), vest_col)
	draw_rect(Rect2(cx - 4, by + 51, 8, 9), shirt_col)
	draw_rect(Rect2(cx - 1, by + 59, 2, 27), coat_shadow)
	# Subtle amber watch-chain accent on vest
	draw_rect(Rect2(cx - 5, by + 72, 2, 1), Color("#E09F3E"))
	draw_rect(Rect2(cx - 3, by + 73, 2, 1), Color("#E09F3E"))

	# Neck & weathered watchmaker face
	draw_rect(Rect2(cx - 4, by + 44, 8, 8), skin_shadow)
	draw_rect(Rect2(cx - 9, by + 18, 18, 22), skin_col)
	draw_rect(Rect2(cx - 7, by + 40, 14, 4), skin_col)
	draw_rect(Rect2(cx - 4, by + 44, 8, 2), skin_shadow)
	draw_rect(Rect2(cx - 9, by + 18, 18, 2), skin_shadow)

	# Silver-streaked dark combed hair
	draw_rect(Rect2(cx - 10, by + 11, 20, 7), hair_dark)
	draw_rect(Rect2(cx - 9, by + 12, 18, 5), hair_main)
	draw_rect(Rect2(cx - 7, by + 13, 5, 1), hair_silver)
	draw_rect(Rect2(cx - 11, by + 17, 3, 12), hair_dark)
	draw_rect(Rect2(cx + 8, by + 17, 3, 12), hair_dark)
	draw_rect(Rect2(cx - 10, by + 20, 2, 6), hair_silver)
	draw_rect(Rect2(cx + 8, by + 20, 2, 6), hair_silver)

	# Brows & mood-driven eyes
	var eye_y := by + 27
	draw_rect(Rect2(cx - 6, eye_y - 2, 4, 1), hair_dark)
	draw_rect(Rect2(cx + 2, eye_y - 2, 4, 1), hair_dark)
	if visitor_mood == "relieved":
		draw_rect(Rect2(cx - 6, eye_y + 1, 4, 1), hair_dark)
		draw_rect(Rect2(cx + 2, eye_y + 1, 4, 1), hair_dark)
	elif visitor_mood == "hollow":
		draw_rect(Rect2(cx - 6, eye_y, 4, 3), hair_dark)
		draw_rect(Rect2(cx + 2, eye_y, 4, 3), hair_dark)
	else:
		draw_rect(Rect2(cx - 6, eye_y, 4, 3), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 2, eye_y, 4, 3), Color("#E8ECF2"))
		draw_rect(Rect2(cx - 5, eye_y + 1, 2, 2), hair_dark)
		draw_rect(Rect2(cx + 3, eye_y + 1, 2, 2), hair_dark)
		draw_rect(Rect2(cx - 6, eye_y + 3, 4, 1), skin_shadow)
		draw_rect(Rect2(cx + 2, eye_y + 3, 4, 1), skin_shadow)

	# Nose & neat silver-touched mustache
	draw_rect(Rect2(cx, by + 31, 1, 3), skin_shadow)
	draw_rect(Rect2(cx - 5, by + 35, 10, 2), hair_dark)
	draw_rect(Rect2(cx - 4, by + 35, 8, 1), hair_main)
	draw_rect(Rect2(cx - 5, by + 36, 2, 1), hair_silver)
	draw_rect(Rect2(cx + 3, by + 36, 2, 1), hair_silver)

	# Mood-driven mouth under mustache
	if visitor_mood == "relieved":
		draw_rect(Rect2(cx - 2, by + 39, 4, 1), Color("#9E6B64"))
		draw_rect(Rect2(cx - 3, by + 38, 1, 1), Color("#9E6B64"))
		draw_rect(Rect2(cx + 2, by + 38, 1, 1), Color("#9E6B64"))
	elif visitor_mood == "hollow":
		draw_rect(Rect2(cx - 2, by + 39, 4, 1), skin_shadow)
	else:
		draw_rect(Rect2(cx - 2, by + 39, 4, 1), lip_col)
		draw_rect(Rect2(cx - 3, by + 40, 1, 1), skin_shadow)
		draw_rect(Rect2(cx + 2, by + 40, 1, 1), skin_shadow)

	_draw_counter_cassette(cx, skin_col, skin_shadow, coat_main, coat_shadow, outline)


func _draw_visitor_graybox() -> void:
	var cx := 135
	var by := 34 + _breath_offset

	var outline := Color("#10171A")
	var coat_shadow := Color("#1B302C").lerp(dark_color, 0.20)
	var coat_main := Color("#294740").lerp(mid_color, 0.18)
	var coat_light := Color("#3D665C").lerp(rain_color, 0.22)

	var hair_dark := Color("#1B110D")
	var hair_main := Color("#322018")
	var hair_hi := Color("#4A3125")

	var skin_col := Color("#D4B196")
	var skin_shadow := Color("#A37E66")
	var lip_col := Color("#9E6B64")

	draw_rect(Rect2(cx - 17, by + 51, 34, 4), outline)
	draw_rect(Rect2(cx - 21, by + 55, 42, 5), outline)
	draw_rect(Rect2(cx - 24, by + 60, 48, 8), outline)
	draw_rect(Rect2(cx - 26, by + 68, 52, 23), outline)

	draw_rect(Rect2(cx - 16, by + 52, 32, 4), coat_main)
	draw_rect(Rect2(cx - 20, by + 56, 40, 5), coat_main)
	draw_rect(Rect2(cx - 23, by + 61, 46, 8), coat_main)
	draw_rect(Rect2(cx - 25, by + 69, 50, 21), coat_main)

	draw_rect(Rect2(cx - 19, by + 55, 7, 1), coat_light)
	draw_rect(Rect2(cx + 12, by + 55, 7, 1), coat_light)
	draw_rect(Rect2(cx - 23, by + 60, 4, 1), coat_light)
	draw_rect(Rect2(cx + 19, by + 60, 4, 1), coat_light)

	draw_rect(Rect2(cx - 15, by + 66, 2, 24), coat_shadow)
	draw_rect(Rect2(cx + 13, by + 66, 2, 24), coat_shadow)
	draw_rect(Rect2(cx - 14, by + 70, 1, 20), outline)
	draw_rect(Rect2(cx + 13, by + 70, 1, 20), outline)

	draw_rect(Rect2(cx - 5, by + 50, 10, 8), Color("#151A22"))
	draw_rect(Rect2(cx - 3, by + 46, 6, 7), skin_shadow)
	draw_rect(Rect2(cx - 2, by + 46, 4, 6), skin_col)
	draw_rect(Rect2(cx - 1, by + 58, 2, 30), outline)
	draw_rect(Rect2(cx - 6, by + 55, 1, 15), coat_light)
	draw_rect(Rect2(cx + 5, by + 55, 1, 15), coat_light)
	draw_rect(Rect2(cx - 6, by + 70, 1, 2), Color("#C9D1DC"))
	draw_rect(Rect2(cx + 5, by + 70, 1, 2), Color("#C9D1DC"))

	draw_rect(Rect2(cx - 10, by + 8, 20, 3), outline)
	draw_rect(Rect2(cx - 14, by + 11, 28, 4), outline)
	draw_rect(Rect2(cx - 16, by + 15, 32, 31), outline)
	draw_rect(Rect2(cx - 14, by + 46, 28, 6), outline)

	draw_rect(Rect2(cx - 9, by + 9, 18, 2), coat_light)
	draw_rect(Rect2(cx - 13, by + 11, 26, 4), coat_main)
	draw_rect(Rect2(cx - 15, by + 15, 30, 31), coat_main)
	draw_rect(Rect2(cx - 13, by + 46, 26, 5), coat_shadow)
	draw_rect(Rect2(cx - 12, by + 11, 24, 1), coat_light)
	draw_rect(Rect2(cx - 14, by + 15, 1, 28), coat_light)
	draw_rect(Rect2(cx + 13, by + 15, 1, 28), coat_shadow)

	draw_rect(Rect2(cx - 12, by + 14, 24, 34), Color("#0D1217"))
	draw_rect(Rect2(cx - 11, by + 16, 22, 33), hair_dark)

	draw_rect(Rect2(cx - 8, by + 20, 16, 19), skin_col)
	draw_rect(Rect2(cx - 7, by + 39, 14, 3), skin_col)
	draw_rect(Rect2(cx - 5, by + 42, 10, 2), skin_col)
	draw_rect(Rect2(cx - 3, by + 44, 6, 2), skin_col)
	draw_rect(Rect2(cx - 8, by + 20, 16, 2), skin_shadow)
	draw_rect(Rect2(cx - 3, by + 45, 6, 1), skin_shadow)

	draw_rect(Rect2(cx - 9, by + 15, 18, 5), hair_main)
	draw_rect(Rect2(cx - 1, by + 15, 1, 4), hair_dark)
	draw_rect(Rect2(cx - 9, by + 19, 7, 3), hair_main)
	draw_rect(Rect2(cx + 2, by + 19, 7, 3), hair_main)
	draw_rect(Rect2(cx - 9, by + 22, 4, 3), hair_main)
	draw_rect(Rect2(cx + 5, by + 22, 4, 3), hair_main)
	draw_rect(Rect2(cx - 4, by + 21, 2, 3), hair_dark)
	draw_rect(Rect2(cx + 2, by + 21, 2, 3), hair_dark)
	draw_rect(Rect2(cx - 3, by + 24, 1, 2), hair_dark)
	draw_rect(Rect2(cx + 3, by + 24, 1, 2), hair_dark)

	draw_rect(Rect2(cx - 11, by + 20, 4, 34), hair_main)
	draw_rect(Rect2(cx + 7, by + 20, 4, 34), hair_main)
	draw_rect(Rect2(cx - 12, by + 46, 5, 13), hair_main)
	draw_rect(Rect2(cx + 7, by + 46, 5, 13), hair_main)
	draw_rect(Rect2(cx - 11, by + 59, 3, 4), hair_dark)
	draw_rect(Rect2(cx - 9, by + 63, 2, 2), hair_dark)
	draw_rect(Rect2(cx + 8, by + 59, 3, 4), hair_dark)
	draw_rect(Rect2(cx + 7, by + 63, 2, 2), hair_dark)
	draw_rect(Rect2(cx - 10, by + 26, 1, 9), hair_hi)
	draw_rect(Rect2(cx + 9, by + 28, 1, 9), hair_hi)
	draw_rect(Rect2(cx - 10, by + 49, 1, 7), hair_hi)
	draw_rect(Rect2(cx + 9, by + 49, 1, 7), hair_hi)

	draw_rect(Rect2(cx - 6, by + 28, 3, 1), hair_dark)
	draw_rect(Rect2(cx - 3, by + 27, 2, 1), hair_dark)
	draw_rect(Rect2(cx + 1, by + 27, 2, 1), hair_dark)
	draw_rect(Rect2(cx + 3, by + 28, 3, 1), hair_dark)

	var eye_y := by + 30
	if visitor_mood == "relieved":
		draw_rect(Rect2(cx - 6, eye_y + 1, 4, 1), hair_dark)
		draw_rect(Rect2(cx + 2, eye_y + 1, 4, 1), hair_dark)
		draw_rect(Rect2(cx - 2, by + 40, 4, 1), lip_col)
		draw_rect(Rect2(cx - 3, by + 39, 1, 1), lip_col)
		draw_rect(Rect2(cx + 2, by + 39, 1, 1), lip_col)
	elif visitor_mood == "hollow":
		draw_rect(Rect2(cx - 6, eye_y, 4, 3), hair_dark)
		draw_rect(Rect2(cx + 2, eye_y, 4, 3), hair_dark)
		draw_rect(Rect2(cx - 2, by + 40, 4, 1), skin_shadow)
	else:
		draw_rect(Rect2(cx - 7, eye_y, 5, 1), outline)
		draw_rect(Rect2(cx + 2, eye_y, 5, 1), outline)
		draw_rect(Rect2(cx - 6, eye_y + 1, 4, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx + 2, eye_y + 1, 4, 2), Color("#E8ECF2"))
		draw_rect(Rect2(cx - 5, eye_y + 1, 2, 2), hair_dark)
		draw_rect(Rect2(cx + 3, eye_y + 1, 2, 2), hair_dark)
		draw_rect(Rect2(cx - 6, eye_y + 3, 4, 1), skin_shadow)
		draw_rect(Rect2(cx + 2, eye_y + 3, 4, 1), skin_shadow)
		draw_rect(Rect2(cx, by + 36, 1, 2), skin_shadow)
		draw_rect(Rect2(cx - 2, by + 40, 4, 1), lip_col)
		draw_rect(Rect2(cx - 1, by + 41, 2, 1), skin_shadow)

	_draw_counter_cassette(cx, skin_col, skin_shadow, coat_main, coat_shadow, outline)
