extends Control

var bg_color: Color = Color("#1B2845")
var rim_color: Color = Color("#3E5C76")
var glow_color: Color = Color("#E09F3E")
var mood: String = "anxious"

var _portrait_texture: Texture2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true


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

	# Outer pixel border & aura-tinted backdrop (36x47)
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
	else:
		_draw_leyla_portrait_placeholder(w, h)

	# Corner status LED pixel
	var led := Color("#39D98A") if mood == "relieved" else glow_color
	draw_rect(Rect2(w - 4, 2, 2, 2), led)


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

	# Sloped narrower green shoulders & collar (y: 34..h-1)
	draw_rect(Rect2(cx - 11, 35, 22, 3), outline)
	draw_rect(Rect2(cx - 13, 38, 26, h - 39), outline)
	draw_rect(Rect2(cx - 10, 36, 20, 3), coat_main)
	draw_rect(Rect2(cx - 12, 39, 24, h - 40), coat_main)
	draw_rect(Rect2(cx - 11, 36, 4, 1), coat_light)
	draw_rect(Rect2(cx + 7, 36, 4, 1), coat_light)

	# V-neck collar & slender neck
	draw_rect(Rect2(cx - 4, 35, 8, 6), Color("#151A22"))
	draw_rect(Rect2(cx - 2, 31, 4, 5), shadow)
	draw_rect(Rect2(cx - 1, 31, 2, 4), skin)
	draw_rect(Rect2(cx - 1, 40, 2, h - 41), outline)

	# Rounded green hood dome (y: 5..36)
	draw_rect(Rect2(cx - 8, 5, 16, 2), outline)
	draw_rect(Rect2(cx - 11, 7, 22, 3), outline)
	draw_rect(Rect2(cx - 12, 10, 24, 24), outline)
	draw_rect(Rect2(cx - 7, 6, 14, 1), coat_light)
	draw_rect(Rect2(cx - 10, 7, 20, 3), coat_main)
	draw_rect(Rect2(cx - 11, 10, 22, 24), coat_main)
	draw_rect(Rect2(cx - 10, 33, 20, 2), coat_shadow)

	# Dark hood interior & back brown hair
	draw_rect(Rect2(cx - 9, 10, 18, 24), Color("#0D1217"))
	draw_rect(Rect2(cx - 8, 11, 16, 23), hair_dark)

	# Tapered oval feminine face (y: 13..31)
	draw_rect(Rect2(cx - 6, 13, 12, 13), skin)
	draw_rect(Rect2(cx - 5, 26, 10, 3), skin)
	draw_rect(Rect2(cx - 3, 29, 6, 2), skin)
	draw_rect(Rect2(cx - 2, 31, 4, 1), shadow)

	# Center-parted wet brown bangs & shoulder-length locks
	draw_rect(Rect2(cx - 7, 10, 14, 4), hair_main)
	draw_rect(Rect2(cx, 10, 1, 3), hair_dark)
	draw_rect(Rect2(cx - 7, 13, 5, 3), hair_main)
	draw_rect(Rect2(cx + 2, 13, 5, 3), hair_main)
	draw_rect(Rect2(cx - 3, 14, 1, 3), hair_dark)
	draw_rect(Rect2(cx + 2, 14, 1, 3), hair_dark)

	# Long wet brown strands falling down onto green shoulders (y: 14..43)
	draw_rect(Rect2(cx - 8, 14, 3, 25), hair_main)
	draw_rect(Rect2(cx + 5, 14, 3, 25), hair_main)
	draw_rect(Rect2(cx - 8, 39, 2, 4), hair_dark)
	draw_rect(Rect2(cx + 6, 39, 2, 4), hair_dark)
	draw_rect(Rect2(cx - 7, 19, 1, 7), hair_hi)
	draw_rect(Rect2(cx + 6, 20, 1, 7), hair_hi)
	draw_rect(Rect2(cx - 7, 34, 1, 5), hair_hi)
	draw_rect(Rect2(cx + 6, 34, 1, 5), hair_hi)

	# Worried brows, lashes, eyes & soft lips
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
