extends Control

signal walk_in_finished()
signal walk_out_finished()

enum ActorState {
	HIDDEN,
	ENTERING,
	IDLE,
	EXITING,
}

const WINDOW_RECT := Rect2i(56, 15, 158, 114)
const COUNTER_TOP_Y := 184
const ACTOR_HEAD_Y := 84
const ACTOR_CENTER_X := 135
const ACTOR_DOOR_X := 320

const RAIN_DROP_COUNT := 40
const WALK_BOB_CYCLE: Array[int] = [0, -2, -3, -1]
const WALK_STEPS := 6
const SCARED_JITTER_CYCLE: Array[int] = [-1, 0, 1, 0]
const SCARED_JITTER_STEP_SEC := 0.055
const BREATH_CYCLE_SEC := 1.8
const CASSETTE_DROP_SEC := 0.12

var rain_color: Color = Color("#3E5C76")
var glow_color: Color = Color("#E09F3E")
var dark_color: Color = Color("#0B1020")
var mid_color: Color = Color("#1B2845")
var visitor_mood: String = "neutral"
var visitor_style: String = "leyla"

var _raw_mood: String = "neutral"
var _state: ActorState = ActorState.HIDDEN
var _actor_x: int = ACTOR_DOOR_X
var _walk_start_x: int = ACTOR_DOOR_X
var _walk_target_x: int = ACTOR_CENTER_X
var _walk_elapsed: float = 0.0
var _walk_duration: float = 0.82
var _walk_bob_y: int = 0

var _actor_texture: Texture2D = null
var _expression_textures: Dictionary = {}

var _rain_drops: Array[Vector2i] = []
var _rain_accum: float = 0.0
var _breath_accum: float = 0.0
var _breath_offset: int = 0
var _scared_accum: float = 0.0
var _scared_step: int = 0
var _scared_jitter_x: int = 0
var _flinch_timer: float = 0.0

var _cassette_on_counter: bool = false
var _cassette_drop_timer: float = 0.0
var _cassette_drop_offset: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_init_rain()


func _init_rain() -> void:
	_rain_drops.clear()
	for i in range(RAIN_DROP_COUNT):
		var rx := WINDOW_RECT.position.x + ((i * 23 + 7) % WINDOW_RECT.size.x)
		var ry := WINDOW_RECT.position.y + ((i * 29 + 11) % WINDOW_RECT.size.y)
		_rain_drops.append(Vector2i(rx, ry))


func set_visitor_style(style_id: String) -> void:
	visitor_style = style_id if not style_id.is_empty() else "leyla"
	visitor_mood = _normalize_mood(_raw_mood)
	queue_redraw()


func set_actor_sprite_path(sprite_path: String) -> void:
	_actor_texture = _try_load_optional_texture(sprite_path)
	queue_redraw()


func set_actor_expression_paths(paths: Dictionary) -> void:
	_expression_textures.clear()
	for key in ["neutral", "happy", "sad", "angry", "scared"]:
		if paths.has(key):
			var tex := _try_load_optional_texture(String(paths[key]))
			if tex != null:
				_expression_textures[key] = tex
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
	_raw_mood = mood
	visitor_mood = _normalize_mood(mood)
	if _get_effective_expression() != "scared":
		_scared_jitter_x = 0
	queue_redraw()


func _normalize_mood(mood: String) -> String:
	match mood:
		"neutral", "happy", "sad", "angry", "scared":
			return mood
		"relieved":
			return "happy"
		"hollow":
			return "sad"
		"anxious":
			return "scared" if visitor_style == "selin" else "neutral"
		_:
			return "neutral"


func _get_effective_expression() -> String:
	if _flinch_timer > 0.0 and _state == ActorState.IDLE:
		return "scared"
	return visitor_mood


func set_cassette_on_counter(on_counter: bool, animate_drop: bool = true) -> void:
	_cassette_on_counter = on_counter
	if on_counter and animate_drop:
		_cassette_drop_timer = CASSETTE_DROP_SEC
		_cassette_drop_offset = -2
	else:
		_cassette_drop_timer = 0.0
		_cassette_drop_offset = 0
	queue_redraw()


func play_enter_animation(duration: float = 0.82) -> void:
	_cassette_on_counter = false
	_cassette_drop_timer = 0.0
	_cassette_drop_offset = 0
	_flinch_timer = 0.0
	_breath_accum = 0.0
	_breath_offset = 0
	_scared_jitter_x = 0

	_state = ActorState.ENTERING
	_actor_x = ACTOR_DOOR_X
	_walk_start_x = ACTOR_DOOR_X
	_walk_target_x = ACTOR_CENTER_X
	_walk_duration = maxf(0.05, duration)
	_walk_elapsed = 0.0
	_walk_bob_y = 0
	queue_redraw()


func play_exit_animation(duration: float = 0.80) -> void:
	_cassette_on_counter = false
	_cassette_drop_timer = 0.0
	_cassette_drop_offset = 0
	_flinch_timer = 0.0
	_breath_accum = 0.0
	_breath_offset = 0
	_scared_jitter_x = 0

	_state = ActorState.EXITING
	_walk_start_x = _actor_x
	_walk_target_x = ACTOR_DOOR_X
	_walk_duration = maxf(0.05, duration)
	_walk_elapsed = 0.0
	_walk_bob_y = 0
	queue_redraw()


func hide_actor_immediate() -> void:
	_state = ActorState.HIDDEN
	_actor_x = ACTOR_DOOR_X
	_walk_bob_y = 0
	_breath_accum = 0.0
	_breath_offset = 0
	_scared_accum = 0.0
	_scared_step = 0
	_scared_jitter_x = 0
	_flinch_timer = 0.0
	_cassette_on_counter = false
	_cassette_drop_timer = 0.0
	_cassette_drop_offset = 0
	queue_redraw()


func snap_to_center_idle() -> void:
	_state = ActorState.IDLE
	_actor_x = ACTOR_CENTER_X
	_walk_bob_y = 0
	_breath_accum = 0.0
	_breath_offset = 0
	_scared_jitter_x = 0
	_flinch_timer = 0.0
	queue_redraw()


func trigger_anomaly_flinch(duration: float = 0.60) -> void:
	if _state != ActorState.IDLE:
		return
	_flinch_timer = maxf(0.0, duration)
	_scared_accum = 0.0
	_scared_step = 0
	_scared_jitter_x = SCARED_JITTER_CYCLE[0] if _flinch_timer > 0.0 else 0
	queue_redraw()


func get_actor_anchor() -> Vector2i:
	return Vector2i(_actor_x, ACTOR_HEAD_Y + _walk_bob_y + _breath_offset)


func _process(delta: float) -> void:
	var dirty := false

	_rain_accum += delta
	if _rain_accum >= 0.055:
		_rain_accum = 0.0
		for i in range(_rain_drops.size()):
			var p := _rain_drops[i]
			p.x -= 1
			p.y += 3
			if p.y >= WINDOW_RECT.end.y - 2:
				p.y = WINDOW_RECT.position.y + (i % 5)
				p.x = WINDOW_RECT.position.x + ((p.x - WINDOW_RECT.position.x + 37 + i * 7) % WINDOW_RECT.size.x)
			if p.x <= WINDOW_RECT.position.x + 1:
				p.x = WINDOW_RECT.end.x - 3
			_rain_drops[i] = p
		dirty = true

	if _state == ActorState.ENTERING or _state == ActorState.EXITING:
		_walk_elapsed += delta
		var t := clampf(_walk_elapsed / _walk_duration, 0.0, 1.0)
		_actor_x = roundi(lerpf(float(_walk_start_x), float(_walk_target_x), t))
		if t < 1.0:
			var bob_idx := floori(t * float(WALK_STEPS) * float(WALK_BOB_CYCLE.size())) % WALK_BOB_CYCLE.size()
			_walk_bob_y = WALK_BOB_CYCLE[bob_idx]
		else:
			_actor_x = _walk_target_x
			_walk_bob_y = 0
			if _state == ActorState.ENTERING:
				_state = ActorState.IDLE
				_breath_accum = 0.0
				_breath_offset = 0
				walk_in_finished.emit()
			else:
				_state = ActorState.HIDDEN
				walk_out_finished.emit()
		dirty = true

	if _cassette_on_counter and _cassette_drop_timer > 0.0:
		_cassette_drop_timer = maxf(0.0, _cassette_drop_timer - delta)
		var drop_progress := 1.0 - (_cassette_drop_timer / CASSETTE_DROP_SEC)
		var next_drop := roundi(lerpf(-2.0, 0.0, clampf(drop_progress, 0.0, 1.0)))
		if next_drop != _cassette_drop_offset:
			_cassette_drop_offset = next_drop
			dirty = true

	if _state == ActorState.IDLE:
		if _flinch_timer > 0.0:
			_flinch_timer = maxf(0.0, _flinch_timer - delta)
			if _flinch_timer == 0.0:
				dirty = true

		_breath_accum += delta
		var next_bob := 1 if fmod(_breath_accum, BREATH_CYCLE_SEC) >= (BREATH_CYCLE_SEC * 0.5) else 0
		if next_bob != _breath_offset:
			_breath_offset = next_bob
			dirty = true

		if _get_effective_expression() == "scared":
			_scared_accum += delta
			while _scared_accum >= SCARED_JITTER_STEP_SEC:
				_scared_accum -= SCARED_JITTER_STEP_SEC
				_scared_step = (_scared_step + 1) % SCARED_JITTER_CYCLE.size()
				_scared_jitter_x = SCARED_JITTER_CYCLE[_scared_step]
				dirty = true
		elif _scared_jitter_x != 0:
			_scared_jitter_x = 0
			dirty = true
	else:
		if _breath_offset != 0:
			_breath_offset = 0
			dirty = true
		if _scared_jitter_x != 0:
			_scared_jitter_x = 0
			dirty = true

	if dirty:
		queue_redraw()


func _draw() -> void:
	_draw_window_rain()
	if _state == ActorState.HIDDEN:
		return

	var expr := _get_effective_expression()
	var jitter_x := _scared_jitter_x if (_state == ActorState.IDLE and expr == "scared") else 0
	var cx := _actor_x + jitter_x
	var top_y := ACTOR_HEAD_Y + _walk_bob_y + _breath_offset

	var override_tex: Texture2D = _expression_textures.get(expr, null) as Texture2D
	if override_tex == null:
		override_tex = _actor_texture

	if override_tex != null:
		_draw_custom_actor_sprite(override_tex, cx, top_y)
	elif visitor_style == "kerem":
		_draw_kerem_closeup(cx, top_y, expr)
	elif visitor_style == "selin":
		_draw_selin_closeup(cx, top_y, expr)
	elif visitor_style == "murat":
		_draw_murat_closeup(cx, top_y, expr)
	else:
		_draw_leyla_closeup(cx, top_y, expr)


func _px(x: int, y: int, w: int, h: int, col: Color) -> void:
	if w <= 0 or h <= 0:
		return
	draw_rect(Rect2(x, y, w, h), col)


func _px_body(x: int, y: int, w: int, h: int, col: Color) -> void:
	if w <= 0 or h <= 0 or y >= COUNTER_TOP_Y:
		return
	var clipped_h := mini(h, COUNTER_TOP_Y - y)
	if clipped_h <= 0:
		return
	draw_rect(Rect2(x, y, w, clipped_h), col)


func _draw_custom_actor_sprite(tex: Texture2D, cx: int, top_y: int) -> void:
	var tw := tex.get_width()
	var th := tex.get_height()
	if tw == int(size.x) and th == int(size.y):
		var dx := cx - ACTOR_CENTER_X
		var dy := top_y - ACTOR_HEAD_Y
		draw_texture(tex, Vector2(dx, dy))
	else:
		var px := cx - floori(float(tw) * 0.5)
		var py := top_y
		var visible_h := mini(th, COUNTER_TOP_Y - py)
		if visible_h > 0:
			draw_texture_rect_region(tex, Rect2(px, py, tw, visible_h), Rect2(0, 0, tw, visible_h))

	if _cassette_on_counter and _state == ActorState.IDLE:
		_draw_counter_cassette(
			_actor_x,
			Color("#D4B196"),
			Color("#A37E66"),
			mid_color,
			dark_color,
			Color("#0E0C16"),
			_get_effective_expression()
		)


func _draw_window_rain() -> void:
	for i in range(_rain_drops.size()):
		var p := _rain_drops[i]
		var col := glow_color if (i % 6 == 0) else rain_color
		var head_clip := Rect2i(p.x, p.y, 1, 2).intersection(WINDOW_RECT)
		if head_clip.has_area():
			_px(head_clip.position.x, head_clip.position.y, head_clip.size.x, head_clip.size.y, col)
		var tail_clip := Rect2i(p.x + 1, p.y - 2, 1, 2).intersection(WINDOW_RECT)
		if tail_clip.has_area():
			_px(tail_clip.position.x, tail_clip.position.y, tail_clip.size.x, tail_clip.size.y, col)


func _draw_facial_expression(
	cx: int,
	eye_y: int,
	mouth_y: int,
	expr: String,
	brow_col: Color,
	skin_shadow: Color,
	lip_col: Color
) -> void:
	var sclera_col := Color("#E8ECF2")
	var pupil_col := Color("#141016")

	# Eyebrows
	match expr:
		"happy":
			_px(cx - 10, eye_y - 4, 3, 1, brow_col)
			_px(cx - 7, eye_y - 5, 4, 1, brow_col)
			_px(cx + 3, eye_y - 5, 4, 1, brow_col)
			_px(cx + 7, eye_y - 4, 3, 1, brow_col)
		"sad":
			_px(cx - 5, eye_y - 5, 2, 1, brow_col)
			_px(cx - 7, eye_y - 4, 2, 1, brow_col)
			_px(cx - 10, eye_y - 3, 3, 1, brow_col)
			_px(cx + 3, eye_y - 5, 2, 1, brow_col)
			_px(cx + 5, eye_y - 4, 2, 1, brow_col)
			_px(cx + 7, eye_y - 3, 3, 1, brow_col)
		"angry":
			_px(cx - 10, eye_y - 5, 3, 1, brow_col)
			_px(cx - 7, eye_y - 4, 2, 1, brow_col)
			_px(cx - 5, eye_y - 3, 3, 1, brow_col)
			_px(cx - 3, eye_y - 2, 1, 1, brow_col)
			_px(cx + 2, eye_y - 3, 3, 1, brow_col)
			_px(cx + 2, eye_y - 2, 1, 1, brow_col)
			_px(cx + 5, eye_y - 4, 2, 1, brow_col)
			_px(cx + 7, eye_y - 5, 3, 1, brow_col)
			_px(cx - 1, eye_y - 3, 1, 3, skin_shadow)
			_px(cx + 1, eye_y - 3, 1, 3, skin_shadow)
		"scared":
			_px(cx - 10, eye_y - 5, 1, 1, brow_col)
			_px(cx - 9, eye_y - 6, 5, 1, brow_col)
			_px(cx + 4, eye_y - 6, 5, 1, brow_col)
			_px(cx + 9, eye_y - 5, 1, 1, brow_col)
		_:
			# neutral
			_px(cx - 10, eye_y - 3, 7, 1, brow_col)
			_px(cx + 3, eye_y - 3, 7, 1, brow_col)

	# Eyes
	match expr:
		"happy":
			# Warm curved happy eyes (^ ^)
			_px(cx - 10, eye_y + 3, 1, 1, brow_col)
			_px(cx - 9, eye_y + 2, 1, 1, brow_col)
			_px(cx - 8, eye_y + 1, 3, 1, brow_col)
			_px(cx - 5, eye_y + 2, 1, 1, brow_col)
			_px(cx - 4, eye_y + 3, 1, 1, brow_col)

			_px(cx + 3, eye_y + 3, 1, 1, brow_col)
			_px(cx + 4, eye_y + 2, 1, 1, brow_col)
			_px(cx + 5, eye_y + 1, 3, 1, brow_col)
			_px(cx + 8, eye_y + 2, 1, 1, brow_col)
			_px(cx + 9, eye_y + 3, 1, 1, brow_col)

			_px(cx - 9, eye_y + 4, 4, 1, skin_shadow)
			_px(cx + 5, eye_y + 4, 4, 1, skin_shadow)
		"sad":
			# Heavy downcast lids & low pupils
			_px(cx - 10, eye_y + 1, 7, 1, skin_shadow)
			_px(cx + 3, eye_y + 1, 7, 1, skin_shadow)
			_px(cx - 9, eye_y + 2, 6, 1, brow_col)
			_px(cx - 10, eye_y + 3, 1, 1, brow_col)
			_px(cx + 3, eye_y + 2, 6, 1, brow_col)
			_px(cx + 9, eye_y + 3, 1, 1, brow_col)

			_px(cx - 9, eye_y + 3, 5, 2, Color("#CFD6E0"))
			_px(cx + 4, eye_y + 3, 5, 2, Color("#CFD6E0"))
			_px(cx - 7, eye_y + 3, 2, 2, pupil_col)
			_px(cx + 5, eye_y + 3, 2, 2, pupil_col)
			_px(cx - 9, eye_y + 5, 5, 1, skin_shadow)
			_px(cx + 4, eye_y + 5, 5, 1, skin_shadow)
		"angry":
			# Narrowed glare eyes
			_px(cx - 10, eye_y + 1, 7, 1, brow_col)
			_px(cx + 3, eye_y + 1, 7, 1, brow_col)
			_px(cx - 9, eye_y + 2, 6, 2, sclera_col)
			_px(cx + 3, eye_y + 2, 6, 2, sclera_col)
			_px(cx - 7, eye_y + 2, 2, 2, pupil_col)
			_px(cx + 5, eye_y + 2, 2, 2, pupil_col)
			_px(cx - 9, eye_y + 4, 6, 1, skin_shadow)
			_px(cx + 3, eye_y + 4, 6, 1, skin_shadow)
		"scared":
			# Wide-open 7x6 white sclera with isolated 2x2 center pupils
			_px(cx - 10, eye_y, 7, 6, sclera_col)
			_px(cx + 3, eye_y, 7, 6, sclera_col)
			_px(cx - 7, eye_y + 2, 2, 2, pupil_col)
			_px(cx + 5, eye_y + 2, 2, 2, pupil_col)
		_:
			# neutral: 1px half-lidded tired/calm eyes
			_px(cx - 10, eye_y + 1, 7, 1, skin_shadow)
			_px(cx + 3, eye_y + 1, 7, 1, skin_shadow)
			_px(cx - 10, eye_y + 2, 7, 1, brow_col)
			_px(cx + 3, eye_y + 2, 7, 1, brow_col)
			_px(cx - 9, eye_y + 3, 6, 1, sclera_col)
			_px(cx + 3, eye_y + 3, 6, 1, sclera_col)
			_px(cx - 7, eye_y + 3, 2, 1, pupil_col)
			_px(cx + 5, eye_y + 3, 2, 1, pupil_col)
			_px(cx - 9, eye_y + 4, 5, 1, skin_shadow)
			_px(cx + 4, eye_y + 4, 5, 1, skin_shadow)

	# Mouth
	match expr:
		"happy":
			_px(cx - 4, mouth_y, 2, 1, lip_col)
			_px(cx - 2, mouth_y + 1, 4, 1, lip_col)
			_px(cx + 2, mouth_y, 2, 1, lip_col)
			_px(cx - 1, mouth_y + 2, 2, 1, skin_shadow)
		"sad":
			_px(cx - 2, mouth_y, 4, 1, lip_col)
			_px(cx - 4, mouth_y + 1, 2, 1, skin_shadow)
			_px(cx + 2, mouth_y + 1, 2, 1, skin_shadow)
		"angry":
			_px(cx - 4, mouth_y, 8, 3, brow_col)
			_px(cx - 3, mouth_y + 1, 6, 1, Color("#D8DEE8"))
			_px(cx, mouth_y + 1, 1, 1, skin_shadow)
		"scared":
			_px(cx - 2, mouth_y - 1, 4, 1, lip_col)
			_px(cx - 2, mouth_y, 4, 3, Color("#180E12"))
			_px(cx - 2, mouth_y + 3, 4, 1, lip_col)
		_:
			_px(cx - 3, mouth_y + 1, 6, 1, lip_col)
			_px(cx - 1, mouth_y + 2, 2, 1, skin_shadow)


func _draw_counter_cassette(
	cx: int,
	skin_col: Color,
	skin_shadow: Color,
	coat_main: Color,
	coat_shadow: Color,
	outline: Color,
	expr: String
) -> void:
	# Forearm cuffs resting near counter edge (y: 178..194)
	_px(cx - 40, 178, 16, 14, outline)
	_px(cx - 39, 179, 14, 12, coat_main)
	_px(cx - 27, 179, 2, 12, coat_shadow)

	_px(cx + 24, 178, 16, 14, outline)
	_px(cx + 25, 179, 14, 12, coat_shadow)
	_px(cx + 25, 179, 2, 12, coat_main)

	# Hands framing the cassette (y: 182..198)
	_px(cx - 26, 184, 10, 11, skin_col)
	_px(cx - 21, 182, 4, 4, skin_col)
	_px(cx - 26, 194, 10, 2, skin_shadow)
	_px(cx - 23, 196, 6, 2, skin_shadow)

	_px(cx + 16, 184, 10, 11, skin_col)
	_px(cx + 17, 182, 4, 4, skin_col)
	_px(cx + 16, 194, 10, 2, skin_shadow)
	_px(cx + 17, 196, 6, 2, skin_shadow)

	# Detailed 36 x 20 px cassette (settled at y: 184..204, drops 2px from 182)
	var kx := cx - 18
	var ky := 184 + _cassette_drop_offset
	var tape_accent := Color("#39D98A") if expr == "happy" else glow_color

	_px(kx, ky, 36, 20, Color("#10141A"))
	_px(kx + 1, ky + 1, 34, 18, Color("#262D38"))
	_px(kx + 2, ky + 1, 32, 1, Color("#3E4A5C"))

	# Corner screws
	_px(kx + 2, ky + 2, 1, 1, Color("#6E7B8B"))
	_px(kx + 33, ky + 2, 1, 1, Color("#6E7B8B"))
	_px(kx + 2, ky + 17, 1, 1, Color("#6E7B8B"))
	_px(kx + 33, ky + 17, 1, 1, Color("#6E7B8B"))

	# Label sticker & mood accent stripe
	_px(kx + 4, ky + 3, 28, 6, Color("#D8D2C5"))
	_px(kx + 4, ky + 3, 28, 2, tape_accent)
	_px(kx + 6, ky + 6, 14, 1, Color("#363D4A"))
	_px(kx + 22, ky + 6, 6, 1, Color("#363D4A"))

	# Reel window & dual hubs
	_px(kx + 8, ky + 10, 20, 5, Color("#0B1020"))
	_px(kx + 10, ky + 11, 4, 3, Color("#8C99AB"))
	_px(kx + 11, ky + 12, 2, 1, Color("#0B1020"))
	_px(kx + 22, ky + 11, 4, 3, Color("#8C99AB"))
	_px(kx + 23, ky + 12, 2, 1, Color("#0B1020"))
	_px(kx + 15, ky + 12, 6, 1, Color("#4E3B33"))

	# Bottom grip trapezoid
	_px(kx + 5, ky + 16, 26, 3, Color("#181D24"))
	_px(kx + 9, ky + 17, 2, 1, Color("#525E70"))
	_px(kx + 25, ky + 17, 2, 1, Color("#525E70"))


func _draw_leyla_closeup(cx: int, top_y: int, expr: String) -> void:
	var outline := Color("#0E1518")
	var coat_shadow := Color("#1B302C").lerp(dark_color, 0.20)
	var coat_main := Color("#294740").lerp(mid_color, 0.18)
	var coat_light := Color("#3D665C").lerp(rain_color, 0.22)

	var hair_dark := Color("#1B110D")
	var hair_main := Color("#322018")
	var hair_hi := Color("#4A3125")

	var skin_col := Color("#D4B196")
	var skin_shadow := Color("#A37E66")
	var lip_col := Color("#9E6B64")

	# Shoulders & teal parka torso (y: 140..184, 90px wide)
	_px_body(cx - 34, top_y + 56, 68, 7, outline)
	_px_body(cx - 42, top_y + 63, 84, 10, outline)
	_px_body(cx - 45, top_y + 73, 90, 28, outline)

	_px_body(cx - 33, top_y + 57, 66, 7, coat_main)
	_px_body(cx - 41, top_y + 64, 82, 10, coat_main)
	_px_body(cx - 44, top_y + 74, 88, 27, coat_main)

	_px_body(cx - 32, top_y + 57, 10, 2, coat_light)
	_px_body(cx + 22, top_y + 57, 10, 2, coat_light)
	_px_body(cx - 40, top_y + 64, 8, 2, coat_light)
	_px_body(cx + 32, top_y + 64, 8, 2, coat_light)

	_px_body(cx - 26, top_y + 75, 3, 25, coat_shadow)
	_px_body(cx + 23, top_y + 75, 3, 25, coat_shadow)

	# Collar throat & central zipper
	_px_body(cx - 9, top_y + 55, 18, 10, Color("#151A22"))
	_px_body(cx - 5, top_y + 49, 10, 9, skin_shadow)
	_px_body(cx - 4, top_y + 49, 8, 8, skin_col)

	_px_body(cx - 2, top_y + 64, 4, 36, outline)
	_px_body(cx - 1, top_y + 65, 2, 35, Color("#6E7B8B"))
	_px_body(cx - 2, top_y + 66, 4, 3, Color("#C9D1DC"))

	# Framed parka hood (y: 84..142)
	_px(cx - 17, top_y, 34, 4, outline)
	_px(cx - 23, top_y + 4, 46, 7, outline)
	_px(cx - 26, top_y + 11, 52, 40, outline)
	_px(cx - 23, top_y + 51, 46, 8, outline)

	_px(cx - 15, top_y + 1, 30, 3, coat_light)
	_px(cx - 22, top_y + 5, 44, 6, coat_main)
	_px(cx - 25, top_y + 11, 50, 40, coat_main)
	_px(cx - 22, top_y + 50, 44, 7, coat_shadow)
	_px(cx - 24, top_y + 12, 2, 36, coat_light)
	_px(cx + 22, top_y + 12, 2, 36, coat_shadow)

	# Inner hood shadow & back hair
	_px(cx - 20, top_y + 10, 40, 44, Color("#0D1217"))
	_px(cx - 18, top_y + 12, 36, 42, hair_dark)

	# Face skin region (28x36 px: cx-14..cx+14, y: top_y+12..top_y+48)
	_px(cx - 14, top_y + 12, 28, 29, skin_col)
	_px(cx - 12, top_y + 41, 24, 4, skin_col)
	_px(cx - 8, top_y + 45, 16, 3, skin_col)
	_px(cx - 5, top_y + 47, 10, 2, skin_shadow)
	_px(cx - 14, top_y + 12, 28, 3, skin_shadow)
	_px(cx, top_y + 34, 2, 4, skin_shadow)
	_px(cx - 1, top_y + 37, 2, 1, skin_shadow)

	# Dark chestnut hair bangs & cheek-framing strands
	_px(cx - 15, top_y + 10, 30, 6, hair_main)
	_px(cx - 1, top_y + 10, 2, 5, hair_dark)
	_px(cx - 15, top_y + 16, 7, 4, hair_main)
	_px(cx + 8, top_y + 16, 7, 4, hair_main)
	_px(cx - 9, top_y + 16, 2, 4, hair_dark)
	_px(cx + 6, top_y + 16, 2, 4, hair_dark)

	_px(cx - 18, top_y + 16, 6, 44, hair_main)
	_px(cx + 12, top_y + 16, 6, 44, hair_main)
	_px_body(cx - 20, top_y + 56, 7, 20, hair_main)
	_px_body(cx + 13, top_y + 56, 7, 20, hair_main)
	_px_body(cx - 19, top_y + 76, 4, 5, hair_dark)
	_px_body(cx + 15, top_y + 76, 4, 5, hair_dark)

	_px(cx - 16, top_y + 24, 2, 14, hair_hi)
	_px(cx + 14, top_y + 26, 2, 14, hair_hi)
	_px_body(cx - 17, top_y + 60, 2, 10, hair_hi)
	_px_body(cx + 15, top_y + 60, 2, 10, hair_hi)

	# Hood drawstrings + metallic aglets (over coat front)
	_px_body(cx - 11, top_y + 58, 2, 22, coat_light)
	_px_body(cx + 9, top_y + 58, 2, 22, coat_light)
	_px_body(cx - 11, top_y + 80, 2, 4, Color("#C9D1DC"))
	_px_body(cx + 9, top_y + 80, 2, 4, Color("#C9D1DC"))
	_px_body(cx - 11, top_y + 83, 2, 1, Color("#6E7B8B"))
	_px_body(cx + 9, top_y + 83, 2, 1, Color("#6E7B8B"))

	_draw_facial_expression(cx, top_y + 28, top_y + 42, expr, hair_dark, skin_shadow, lip_col)

	if _cassette_on_counter and _state == ActorState.IDLE:
		_draw_counter_cassette(cx, skin_col, skin_shadow, coat_main, coat_shadow, outline, expr)


func _draw_kerem_closeup(cx: int, top_y: int, expr: String) -> void:
	var outline := Color("#0E0C16")
	var coat_shadow := Color("#1E1A2D").lerp(dark_color, 0.25)
	var coat_main := Color("#2F2846").lerp(mid_color, 0.22)
	var coat_light := Color("#4D4270").lerp(rain_color, 0.25)
	var hair_dark := Color("#13111A")
	var hair_main := Color("#232030")
	var skin_col := Color("#D8B89E")
	var skin_shadow := Color("#A3816A")
	var lip_col := Color("#8B5E5E")

	# Broad wool overcoat shoulders & lapels (y: 140..184, 92px wide)
	_px_body(cx - 28, top_y + 53, 56, 10, outline)
	_px_body(cx - 42, top_y + 60, 84, 10, outline)
	_px_body(cx - 46, top_y + 67, 92, 34, outline)

	_px_body(cx - 27, top_y + 54, 54, 9, coat_main)
	_px_body(cx - 41, top_y + 61, 82, 10, coat_main)
	_px_body(cx - 45, top_y + 68, 90, 32, coat_main)

	_px_body(cx - 40, top_y + 61, 14, 2, coat_light)
	_px_body(cx + 26, top_y + 61, 14, 2, coat_light)
	_px_body(cx - 18, top_y + 62, 6, 36, coat_shadow)
	_px_body(cx + 12, top_y + 62, 6, 36, coat_shadow)
	_px_body(cx - 1, top_y + 72, 2, 28, outline)

	# Plum scarf & neck
	_px_body(cx - 7, top_y + 49, 14, 8, skin_shadow)
	_px_body(cx - 16, top_y + 52, 32, 15, Color("#4A345C"))
	_px_body(cx - 14, top_y + 53, 28, 3, Color("#694A82"))
	_px_body(cx - 10, top_y + 66, 11, 22, Color("#4A345C"))
	_px_body(cx - 10, top_y + 67, 2, 20, Color("#332340"))

	# Angular face (30x37 px: cx-15..cx+15, y: top_y+12..top_y+49)
	_px(cx - 15, top_y + 12, 30, 26, skin_col)
	_px(cx - 13, top_y + 38, 26, 5, skin_col)
	_px(cx - 10, top_y + 43, 20, 4, skin_col)
	_px(cx - 6, top_y + 47, 12, 2, skin_col)
	_px(cx - 5, top_y + 48, 10, 2, skin_shadow)
	_px(cx - 14, top_y + 33, 2, 6, skin_shadow)
	_px(cx + 12, top_y + 33, 2, 6, skin_shadow)
	_px(cx, top_y + 32, 2, 6, skin_shadow)
	_px(cx - 1, top_y + 37, 2, 1, skin_shadow)

	# Tousled dark hair (crown starts at top_y = 84)
	_px(cx - 13, top_y, 7, 3, hair_dark)
	_px(cx - 3, top_y, 9, 3, hair_dark)
	_px(cx + 8, top_y + 1, 6, 3, hair_dark)
	_px(cx - 18, top_y + 2, 36, 11, hair_dark)
	_px(cx - 12, top_y + 1, 6, 3, hair_main)
	_px(cx - 2, top_y + 1, 7, 3, hair_main)
	_px(cx - 16, top_y + 3, 32, 9, hair_main)

	_px(cx - 17, top_y + 12, 4, 18, hair_dark)
	_px(cx + 13, top_y + 12, 4, 18, hair_dark)
	_px(cx - 12, top_y + 12, 6, 5, hair_main)
	_px(cx - 4, top_y + 12, 5, 6, hair_main)
	_px(cx + 4, top_y + 12, 6, 4, hair_main)

	var eye_y := top_y + 28
	var lens_tint := skin_col.lerp(Color("#241E38"), 0.16)
	_px(cx - 11, eye_y, 9, 6, lens_tint)
	_px(cx + 2, eye_y, 9, 6, lens_tint)

	_draw_facial_expression(cx, eye_y, top_y + 43, expr, hair_dark, skin_shadow, lip_col)

	# Violet-rimmed wireframe glasses (11x8 lenses around clear 7x6 eye region)
	var frame_col := Color("#D4A5FF") if expr != "sad" else Color("#9C82BA")
	_px(cx - 12, eye_y - 1, 11, 1, frame_col)
	_px(cx - 12, eye_y + 6, 11, 1, frame_col)
	_px(cx - 12, eye_y - 1, 1, 8, frame_col)
	_px(cx - 2, eye_y - 1, 1, 8, frame_col)

	_px(cx + 1, eye_y - 1, 11, 1, frame_col)
	_px(cx + 1, eye_y + 6, 11, 1, frame_col)
	_px(cx + 1, eye_y - 1, 1, 8, frame_col)
	_px(cx + 11, eye_y - 1, 1, 8, frame_col)

	_px(cx - 1, eye_y + 1, 2, 1, frame_col)
	_px(cx - 15, eye_y + 1, 3, 1, frame_col)
	_px(cx + 12, eye_y + 1, 3, 1, frame_col)

	if _cassette_on_counter and _state == ActorState.IDLE:
		_draw_counter_cassette(cx, skin_col, skin_shadow, coat_main, coat_shadow, outline, expr)


func _draw_selin_closeup(cx: int, top_y: int, expr: String) -> void:
	var outline := Color("#160A0D")
	var coat_shadow := Color("#36151C").lerp(dark_color, 0.22)
	var coat_main := Color("#54202B").lerp(mid_color, 0.20)
	var coat_light := Color("#7A3140").lerp(rain_color, 0.22)
	var hair_dark := Color("#180E10")
	var hair_main := Color("#2E191D")
	var hair_hi := Color("#4A2830")
	var skin_col := Color("#DFBDA4")
	var skin_shadow := Color("#AA826A")
	var lip_col := Color("#B25962")

	# Burgundy trench coat & dark turtleneck (y: 140..184, 88px wide)
	_px_body(cx - 32, top_y + 56, 64, 8, outline)
	_px_body(cx - 44, top_y + 63, 88, 37, outline)
	_px_body(cx - 31, top_y + 57, 62, 8, coat_main)
	_px_body(cx - 43, top_y + 64, 86, 36, coat_main)

	_px_body(cx - 30, top_y + 57, 10, 2, coat_light)
	_px_body(cx + 20, top_y + 57, 10, 2, coat_light)
	_px_body(cx - 42, top_y + 64, 8, 2, coat_light)
	_px_body(cx + 34, top_y + 64, 8, 2, coat_light)
	_px_body(cx - 27, top_y + 74, 2, 26, coat_shadow)
	_px_body(cx + 25, top_y + 74, 2, 26, coat_shadow)

	# Dark turtleneck
	_px_body(cx - 9, top_y + 50, 18, 12, Color("#18141A"))
	_px_body(cx - 7, top_y + 52, 14, 1, Color("#27212B"))
	_px_body(cx - 7, top_y + 55, 14, 1, Color("#27212B"))
	_px_body(cx - 8, top_y + 62, 16, 38, Color("#18141A"))

	# Crisp wide trench lapels
	_px_body(cx - 19, top_y + 56, 10, 10, coat_light)
	_px_body(cx - 21, top_y + 62, 3, 5, coat_light)
	_px_body(cx - 16, top_y + 66, 8, 14, coat_light)
	_px_body(cx - 12, top_y + 80, 5, 16, coat_light)

	_px_body(cx + 9, top_y + 56, 10, 10, coat_light)
	_px_body(cx + 18, top_y + 62, 3, 5, coat_light)
	_px_body(cx + 8, top_y + 66, 8, 14, coat_light)
	_px_body(cx + 7, top_y + 80, 5, 16, coat_light)

	# Sleek asymmetrical dark bob (crown starts at top_y = 84)
	_px(cx - 16, top_y, 32, 4, hair_dark)
	_px(cx - 20, top_y + 4, 40, 44, hair_dark)
	_px(cx - 21, top_y + 38, 8, 18, hair_dark)
	_px(cx + 13, top_y + 38, 7, 11, hair_dark)

	_px(cx - 15, top_y + 1, 30, 4, hair_main)
	_px(cx - 19, top_y + 5, 38, 40, hair_main)
	_px(cx - 20, top_y + 38, 6, 15, hair_main)
	_px(cx - 18, top_y + 14, 2, 28, hair_hi)
	_px(cx + 15, top_y + 16, 2, 20, hair_hi)

	# Neck & face (28x36 px: cx-14..cx+14, y: top_y+12..top_y+48)
	_px(cx - 5, top_y + 47, 10, 5, skin_col)
	_px(cx - 14, top_y + 12, 28, 28, skin_col)
	_px(cx - 11, top_y + 40, 22, 4, skin_col)
	_px(cx - 7, top_y + 44, 14, 4, skin_col)
	_px(cx - 4, top_y + 47, 8, 1, skin_shadow)
	_px(cx, top_y + 33, 2, 4, skin_shadow)

	# Swept bangs & framing side locks
	_px(cx - 15, top_y + 10, 30, 7, hair_main)
	_px(cx - 15, top_y + 17, 15, 3, hair_main)
	_px(cx - 15, top_y + 20, 9, 2, hair_dark)
	_px(cx - 16, top_y + 16, 4, 28, hair_dark)
	_px(cx + 12, top_y + 16, 4, 26, hair_dark)

	_draw_facial_expression(cx, top_y + 28, top_y + 42, expr, hair_dark, skin_shadow, lip_col)

	if _cassette_on_counter and _state == ActorState.IDLE:
		_draw_counter_cassette(cx, skin_col, skin_shadow, coat_main, coat_shadow, outline, expr)


func _draw_murat_closeup(cx: int, top_y: int, expr: String) -> void:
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

	# Brown tweed jacket (y: 140..184, 92px wide)
	_px_body(cx - 35, top_y + 55, 70, 8, outline)
	_px_body(cx - 46, top_y + 62, 92, 38, outline)
	_px_body(cx - 34, top_y + 56, 68, 8, coat_main)
	_px_body(cx - 45, top_y + 63, 90, 37, coat_main)

	_px_body(cx - 33, top_y + 56, 12, 2, coat_light)
	_px_body(cx + 21, top_y + 56, 12, 2, coat_light)
	_px_body(cx - 28, top_y + 72, 2, 28, coat_shadow)
	_px_body(cx + 26, top_y + 72, 2, 28, coat_shadow)

	# Dark vest, tweed lapels, cream collar & #E09F3E pocket-watch chain
	_px_body(cx - 12, top_y + 57, 24, 43, vest_col)
	_px_body(cx - 17, top_y + 56, 6, 26, coat_light)
	_px_body(cx + 11, top_y + 56, 6, 26, coat_light)
	_px_body(cx - 8, top_y + 53, 16, 13, shirt_col)
	_px_body(cx - 7, top_y + 55, 5, 6, Color("#DED6C3"))
	_px_body(cx + 2, top_y + 55, 5, 6, Color("#DED6C3"))
	_px_body(cx - 2, top_y + 56, 4, 9, skin_shadow)
	_px_body(cx - 1, top_y + 66, 2, 34, outline)
	_px_body(cx - 1, top_y + 72, 2, 2, Color("#E09F3E"))
	_px_body(cx - 1, top_y + 84, 2, 2, Color("#E09F3E"))

	# #E09F3E pocket-watch chain on left vest
	_px_body(cx - 11, top_y + 80, 3, 1, Color("#E09F3E"))
	_px_body(cx - 8, top_y + 81, 3, 1, Color("#E09F3E"))
	_px_body(cx - 5, top_y + 82, 4, 1, Color("#E09F3E"))
	_px_body(cx - 2, top_y + 81, 2, 1, Color("#E09F3E"))

	# Neck & weathered watchmaker face (30x37 px: cx-15..cx+15, y: top_y+12..top_y+49)
	_px_body(cx - 6, top_y + 48, 12, 8, skin_shadow)
	_px(cx - 15, top_y + 12, 30, 27, skin_col)
	_px(cx - 12, top_y + 39, 24, 6, skin_col)
	_px(cx - 8, top_y + 45, 16, 4, skin_col)
	_px(cx - 5, top_y + 48, 10, 2, skin_shadow)
	_px(cx - 9, top_y + 16, 18, 1, skin_shadow)
	_px(cx - 7, top_y + 18, 14, 1, skin_shadow)
	_px(cx - 12, top_y + 33, 2, 6, skin_shadow)
	_px(cx + 10, top_y + 33, 2, 6, skin_shadow)
	_px(cx - 1, top_y + 30, 2, 7, skin_shadow)
	_px(cx - 2, top_y + 35, 4, 2, skin_shadow)

	# Combed dark hair with silver temple streaks (crown starts at top_y = 84)
	_px(cx - 16, top_y, 32, 4, hair_dark)
	_px(cx - 17, top_y + 4, 34, 8, hair_dark)
	_px(cx - 15, top_y + 2, 30, 8, hair_main)
	_px(cx - 11, top_y + 4, 9, 2, hair_silver)
	_px(cx - 9, top_y + 7, 5, 1, hair_silver)

	_px(cx - 17, top_y + 12, 4, 18, hair_dark)
	_px(cx + 13, top_y + 12, 4, 18, hair_dark)
	_px(cx - 17, top_y + 16, 3, 10, hair_silver)
	_px(cx + 14, top_y + 16, 3, 10, hair_silver)

	# Draw expression first, then neat silver-flecked mustache above visible mouth
	_draw_facial_expression(cx, top_y + 27, top_y + 43, expr, hair_dark, skin_shadow, lip_col)

	_px(cx - 8, top_y + 38, 16, 3, hair_dark)
	_px(cx - 7, top_y + 38, 14, 2, hair_main)
	_px(cx - 8, top_y + 39, 3, 1, hair_silver)
	_px(cx + 5, top_y + 39, 3, 1, hair_silver)
	_px(cx - 2, top_y + 40, 2, 1, hair_silver)

	if _cassette_on_counter and _state == ActorState.IDLE:
		_draw_counter_cassette(cx, skin_col, skin_shadow, coat_main, coat_shadow, outline, expr)
