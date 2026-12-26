extends Control

signal aura_debug_requested(aura_id: String)
signal visitor_entered()
signal visitor_exited()
signal dialogue_choice_selected(choice_index: int, choice_data: Dictionary)

const SleepTokenIconScript := preload("res://scripts/sleep_token_icon.gd")

const BACKDROP_SPRITE_PATH := "res://assets/sprites/upper_scene_indexed.png"
const AURA_TRANSITION_SEC := 1.5

# High-contrast saturated Neon-Noir aura palettes (preserving HUD & bubble readability)
const AURA_PALETTES := {
	"midnight_blue": {
		"dark": Color("#080D1C"),
		"mid": Color("#182A52"),
		"light": Color("#3B6791"),
		"glow": Color("#FFB347")
	},
	"violet_haze": {
		"dark": Color("#10081A"),
		"mid": Color("#34184E"),
		"light": Color("#7B42BA"),
		"glow": Color("#E3B3FF")
	},
	"crimson_alert": {
		"dark": Color("#16060A"),
		"mid": Color("#52101E"),
		"light": Color("#A81E34"),
		"glow": Color("#FF5A63")
	},
	"amber_fog": {
		"dark": Color("#160F06"),
		"mid": Color("#4F3512"),
		"light": Color("#A66E1D"),
		"glow": Color("#FFD666")
	}
}

const DEBUG_BUTTON_DEFS := [
	{"aura": "midnight_blue", "label_key": "DBG_AURA_MB", "pos": Vector2(210, 14)},
	{"aura": "violet_haze", "label_key": "DBG_AURA_VH", "pos": Vector2(240, 14)},
	{"aura": "crimson_alert", "label_key": "DBG_AURA_CA", "pos": Vector2(210, 44)},
	{"aura": "amber_fog", "label_key": "DBG_AURA_AF", "pos": Vector2(240, 44)}
]

const VISITOR_VOICE_PITCHES := {
	"leyla": 1.07,
	"kerem": 0.94,
	"selin": 1.13,
	"murat": 0.86,
	"tarik": 0.84,
	"nevin": 1.09,
	"sinan": 0.96,
	"zehra": 1.03
}

@export var show_aura_debug_buttons: bool = false

@onready var top_bar: ColorRect = $TopBar
@onready var top_left_label: Label = $TopBar/TopLeftLabel
@onready var top_right_label: Label = $TopBar/TopRightLabel
@onready var shop_area: Control = $ShopArea
@onready var aura_backdrop: TextureRect = $ShopArea/AuraBackdrop
@onready var actor_overlay: Control = $ShopArea/ShopActorOverlay
@onready var speech_bubble: Control = $ShopArea/SpeechBubbleView
@onready var debug_layer: Control = $ShopArea/AuraDebugLayer

var top_token_icon: Control = null
var top_credit_label: Label = null
var top_trust_icon: Control = null
var top_trust_label: Label = null
var rem_status_badge: Control = null
var deep_dream_badge: Control = null
var interior_detail_layer: Control = null
var window_atmosphere_layer: Control = null
var current_aura: String = "midnight_blue"
var current_mood: String = "neutral"
var _is_deep_dream_case: bool = false

var _from_palette: Dictionary = AURA_PALETTES["midnight_blue"].duplicate()
var _to_palette: Dictionary = AURA_PALETTES["midnight_blue"].duplicate()
var _transition_progress: float = 1.0
var _aura_tween: Tween = null
var _debug_buttons: Dictionary = {}
var _current_dialogue_key: String = ""
var _current_speaker_key: String = ""
var _current_choices: Array = []
var _current_night: int = 1
var _current_clock: String = "01:15"
var _displayed_credits: int = 0
var _credit_hold_active: bool = false
var _hud_pulse_timer: float = 0.0
var _shader_pulse_time: float = 0.0


class TrustHudIcon extends Control:
	var icon_color: Color = Color("#E09F3E")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		size = Vector2(9, 10)

	func set_icon_color(col: Color) -> void:
		icon_color = col
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(2, 1, 5, 8), Color("#0B1020"))
		draw_rect(Rect2(1, 2, 7, 6), Color("#0B1020"))
		draw_rect(Rect2(0, 4, 9, 2), Color("#0B1020"))
		# Eye / dream-crescent silhouette
		draw_rect(Rect2(2, 2, 5, 1), icon_color)
		draw_rect(Rect2(1, 3, 2, 1), icon_color)
		draw_rect(Rect2(6, 3, 2, 1), icon_color)
		draw_rect(Rect2(1, 4, 1, 2), icon_color)
		draw_rect(Rect2(7, 4, 1, 2), icon_color)
		draw_rect(Rect2(1, 6, 2, 1), icon_color)
		draw_rect(Rect2(6, 6, 2, 1), icon_color)
		draw_rect(Rect2(2, 7, 5, 1), icon_color)
		draw_rect(Rect2(3, 4, 3, 2), Color("#E8ECF2"))
		draw_rect(Rect2(4, 4, 1, 2), Color("#0B1020"))


class RemStatusBadge extends Control:
	var rem_state: String = "deep"
	var _blink_accum: float = 0.0
	var _lbl: Label = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		position = Vector2(74, 206)
		size = Vector2(122, 13)
		_lbl = Label.new()
		_lbl.position = Vector2(11, 1)
		_lbl.size = Vector2(107, 11)
		_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl.clip_text = true
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_lbl)
		set_rem_state("deep")

	func set_rem_state(next_state: String) -> void:
		rem_state = next_state
		if _lbl != null:
			match rem_state:
				"critical":
					_lbl.text = tr("HUD_REM_CRITICAL")
					_lbl.add_theme_color_override("font_color", Color("#FF3B4E"))
				"restless":
					_lbl.text = tr("HUD_REM_RESTLESS")
					_lbl.add_theme_color_override("font_color", Color("#F4C95D"))
				_:
					_lbl.text = tr("HUD_REM_DEEP")
					_lbl.add_theme_color_override("font_color", Color("#39D98A"))
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		_blink_accum += delta
		if _blink_accum >= 0.25:
			_blink_accum = fmod(_blink_accum, 0.25)
			queue_redraw()

	func _draw() -> void:
		var border_col := Color("#39D98A")
		var led_col := Color("#39D98A")
		var pulse_on := (int(Time.get_ticks_msec() / 240) % 2 == 0)
		if rem_state == "critical":
			border_col = Color("#FF3B4E") if pulse_on else Color("#8F1D2C")
			led_col = Color("#FF3B4E") if pulse_on else Color("#4A121C")
		elif rem_state == "restless":
			border_col = Color("#F4C95D")
			led_col = Color("#F4C95D") if pulse_on else Color("#8C621F")

		draw_rect(Rect2(1, 1, int(size.x), int(size.y)), Color("#050810"))
		draw_rect(Rect2(0, 0, int(size.x), int(size.y)), border_col)
		draw_rect(Rect2(1, 1, int(size.x) - 2, int(size.y) - 2), Color("#0B1020"))
		draw_rect(Rect2(4, 4, 5, 5), Color("#181C24"))
		draw_rect(Rect2(5, 5, 3, 3), led_col)


class DeepDreamBadge extends Control:
	var _lbl: Label = null
	var _pulse_accum: float = 0.0
	var _pulse_on: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		position = Vector2(199, 206)
		size = Vector2(65, 13)
		_lbl = Label.new()
		_lbl.position = Vector2(2, 1)
		_lbl.size = Vector2(61, 11)
		_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl.clip_text = true
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl.text = tr("HUD_DEEP_DREAM_BADGE")
		_lbl.add_theme_color_override("font_color", Color("#78E8FF"))
		add_child(_lbl)

	func refresh_text() -> void:
		if _lbl != null:
			_lbl.text = tr("HUD_DEEP_DREAM_BADGE")
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		_pulse_accum += delta
		if _pulse_accum >= 0.32:
			_pulse_accum = fmod(_pulse_accum, 0.32)
			_pulse_on = not _pulse_on
			queue_redraw()

	func _draw() -> void:
		var border_col: Color = Color("#78E8FF") if _pulse_on else Color("#C9A0FF")
		draw_rect(Rect2(1, 1, int(size.x), int(size.y)), Color("#050810"))
		draw_rect(Rect2(0, 0, int(size.x), int(size.y)), border_col)
		draw_rect(Rect2(1, 1, int(size.x) - 2, int(size.y) - 2), Color("#140C1C"))


class InteriorNeonDetailLayer extends Control:
	const COL_CYAN := Color("#78E8FF")
	const COL_CYAN_DIM := Color("#3698C4")
	const COL_PINK := Color("#FF7AD9")
	const COL_PINK_DIM := Color("#A8388B")
	const COL_AMBER := Color("#FFB347")
	const COL_AMBER_BRIGHT := Color("#FFE099")
	const COL_CORE_WHITE := Color("#F2FAFF")
	const COL_LAVENDER := Color("#C9A0FF")
	const COL_TURQ := Color("#4CE0D2")
	const COL_PALE_PINK := Color("#FF9CEE")
	const COL_CRIMSON := Color("#8F1D2C")
	const COL_BRASS := Color("#E09F3E")
	const COL_OUTLINE := Color("#0B1020")
	const COL_METAL := Color("#181C24")
	const COL_STEEL := Color("#475263")

	var _step: int = 0
	var _anim_accum: float = 0.0
	var _pulse_time: float = 0.0
	var _redraw_accum: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		position = Vector2.ZERO
		size = Vector2(270, 222)

	func _process(delta: float) -> void:
		if not visible:
			return
		_pulse_time += delta
		_anim_accum += delta
		var dirty: bool = false
		if _anim_accum >= 0.30:
			_anim_accum = fmod(_anim_accum, 0.30)
			_step = (_step + 1) % 16
			dirty = true
		_redraw_accum += delta
		if _redraw_accum >= 0.08:
			_redraw_accum = fmod(_redraw_accum, 0.08)
			dirty = true
		if dirty:
			queue_redraw()

	func _get_neon_pulse() -> float:
		var base_wave: float = 0.86 + 0.14 * sin(_pulse_time * 3.2)
		# Crisp occasional neon tube micro-flicker
		var flicker_slot: int = int(floor(_pulse_time * 12.0)) % 47
		if flicker_slot == 0 or flicker_slot == 2:
			return base_wave * 0.62
		return base_wave

	func _draw_halo_rect(r: Rect2i, col: Color, outer_alpha: float, mid_alpha: float) -> void:
		var x: int = r.position.x
		var y: int = r.position.y
		var w: int = r.size.x
		var h: int = r.size.y
		draw_rect(Rect2(x - 2, y - 2, w + 4, h + 4), Color(col.r, col.g, col.b, outer_alpha))
		draw_rect(Rect2(x - 1, y - 1, w + 2, h + 2), Color(col.r, col.g, col.b, mid_alpha))

	func _draw() -> void:
		_draw_distant_city_lights()
		_draw_base_desk_lamp_glow()
		if GameState.has_street_upgrade("warm_awning"):
			_draw_warm_awning_and_shelf()
		if GameState.has_street_upgrade("neon_sign"):
			_draw_neon_window_sign()
		if GameState.has_street_upgrade("roof_rem_antenna"):
			_draw_cabinet_rem_receiver()

	func _draw_distant_city_lights() -> void:
		var pulse: float = 0.84 + 0.16 * sin(_pulse_time * 2.4)
		# Distant skyline pixel lights visible through window glass (x: 56..213, y: 15..128)
		var skyline_lights: Array[Array] = [
			[128, 82, 2, 3, COL_AMBER],
			[135, 86, 2, 3, COL_TURQ],
			[148, 72, 2, 3, COL_PINK],
			[153, 72, 2, 3, COL_AMBER_BRIGHT],
			[148, 82, 2, 3, COL_CYAN],
			[153, 88, 2, 3, COL_LAVENDER],
			[131, 98, 2, 2, COL_PALE_PINK],
			[146, 98, 2, 2, COL_AMBER]
		]
		for idx in range(skyline_lights.size()):
			var item: Array = skyline_lights[idx] as Array
			var lx: int = int(item[0])
			var ly: int = int(item[1])
			var lw: int = int(item[2])
			var lh: int = int(item[3])
			var lcol: Color = item[4] as Color
			var shimmer: float = 0.85 if ((_step + idx) % 6 == 0) else 1.0
			draw_rect(Rect2(lx - 1, ly - 1, lw + 2, lh + 2), Color(lcol.r, lcol.g, lcol.b, 0.24 * shimmer))
			draw_rect(Rect2(lx, ly, lw, lh), lcol)
			if lw >= 2 and lh >= 3 and shimmer > 0.9:
				draw_rect(Rect2(lx, ly, 1, 1), COL_CORE_WHITE)

		# Center antenna relay beacon (114, 59) with stepped halo
		var beacon_on: bool = (_step % 4 < 2)
		if beacon_on:
			draw_rect(Rect2(112, 57, 5, 6), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.22 * pulse))
			draw_rect(Rect2(113, 58, 3, 4), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.42 * pulse))
			draw_rect(Rect2(114, 59, 1, 2), COL_PINK)
			draw_rect(Rect2(114, 59, 1, 1), COL_CORE_WHITE)
		else:
			draw_rect(Rect2(114, 59, 1, 2), Color("#4D1A47"))

		# Alley streetlamp warm bulb with multi-layer stepped halo & wet pavement reflections
		draw_rect(Rect2(136, 91, 11, 9), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.14 * pulse))
		draw_rect(Rect2(138, 92, 7, 7), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.28 * pulse))
		draw_rect(Rect2(140, 94, 3, 2), COL_AMBER_BRIGHT)
		draw_rect(Rect2(141, 94, 1, 1), COL_CORE_WHITE)
		draw_rect(Rect2(140, 96, 3, 1), COL_AMBER)
		# Wet street reflection pool
		draw_rect(Rect2(138, 116, 7, 9), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.16 * pulse))
		draw_rect(Rect2(140, 117, 3, 1), COL_AMBER)
		draw_rect(Rect2(140, 120, 3, 1), COL_AMBER_BRIGHT)
		draw_rect(Rect2(140, 124, 2, 1), COL_AMBER)
		draw_rect(Rect2(128, 117, 6, 3), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.18 * pulse))
		draw_rect(Rect2(129, 118, 4, 1), COL_CYAN)
		draw_rect(Rect2(149, 122, 7, 3), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.18 * pulse))
		draw_rect(Rect2(150, 123, 5, 1), COL_PINK)

		# Multi-colored flickering dream windows on flanking apartment blocks
		var dream_windows: Array[Array] = [
			[62, 46, 5, 6, COL_AMBER, true],
			[89, 46, 5, 6, COL_LAVENDER, true],
			[75, 62, 5, 6, COL_TURQ, true],
			[89, 78, 5, 6, COL_PALE_PINK, true],
			[109, 85, 4, 5, COL_AMBER, false],
			[118, 98, 4, 5, COL_CYAN, false],
			[166, 38, 6, 7, COL_LAVENDER, true],
			[199, 38, 6, 7, COL_AMBER, true],
			[183, 62, 6, 7, COL_TURQ, true],
			[199, 86, 6, 7, COL_PALE_PINK, true],
			[183, 110, 6, 7, COL_AMBER, true]
		]
		for idx in range(dream_windows.size()):
			var winfo: Array = dream_windows[idx] as Array
			var wx: int = int(winfo[0])
			var wy: int = int(winfo[1])
			var ww: int = int(winfo[2])
			var wh: int = int(winfo[3])
			var wcol: Color = winfo[4] as Color
			var has_mullion: bool = bool(winfo[5])
			var phase: int = (_step + idx * 3) % 8
			var alpha_val: float = 0.45 if phase == 0 else (0.85 if phase == 4 else 0.64)
			draw_rect(Rect2(wx - 1, wy - 1, ww + 2, wh + 2), Color(wcol.r, wcol.g, wcol.b, alpha_val * 0.22))
			var tint: Color = Color(wcol.r, wcol.g, wcol.b, alpha_val)
			draw_rect(Rect2(wx, wy, ww, wh), tint)
			if has_mullion:
				var mx: int = wx + (3 if ww >= 6 else 2)
				draw_rect(Rect2(mx, wy, 1, wh), Color(0.05, 0.06, 0.11, 0.85))
				if ww == 5:
					draw_rect(Rect2(wx, wy + 2, ww, 1), Color(0.10, 0.13, 0.22, 0.65))

	func _draw_base_desk_lamp_glow() -> void:
		# Subtle warm showcase / desk lamp stepped halo on left counter lamp (always active)
		var warm_pulse: float = 0.85 + 0.15 * sin(_pulse_time * 2.1)
		draw_rect(Rect2(20, 132, 31, 14), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.10 * warm_pulse))
		draw_rect(Rect2(24, 133, 23, 9), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.18 * warm_pulse))
		draw_rect(Rect2(29, 134, 13, 4), Color(COL_AMBER_BRIGHT.r, COL_AMBER_BRIGHT.g, COL_AMBER_BRIGHT.b, 0.34 * warm_pulse))

	func _draw_neon_window_sign() -> void:
		var npulse: float = _get_neon_pulse()
		# Outer stepped pixel neon halo behind sign (cyan left, pink right)
		draw_rect(Rect2(55, 97, 25, 29), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.13 * npulse))
		draw_rect(Rect2(80, 97, 25, 29), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.13 * npulse))
		draw_rect(Rect2(57, 99, 23, 25), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.22 * npulse))
		draw_rect(Rect2(80, 99, 23, 25), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.22 * npulse))

		# Lower-left window neon sign (x: 60..100, y: 101..122), clear of visitor & bubble
		draw_rect(Rect2(65, 94, 1, 7), COL_STEEL)
		draw_rect(Rect2(94, 94, 1, 7), COL_STEEL)
		draw_rect(Rect2(59, 100, 42, 23), COL_OUTLINE)
		draw_rect(Rect2(60, 101, 40, 21), COL_METAL)

		var bright_tick: bool = (npulse > 0.78)
		var rim_top: Color = COL_CYAN if bright_tick else COL_CYAN_DIM
		var rim_bot: Color = COL_PINK if bright_tick else COL_PINK_DIM

		# Stepped neon border (cyan top/left, pink bottom/right) + inner core highlights
		draw_rect(Rect2(61, 102, 24, 1), rim_top)
		draw_rect(Rect2(85, 102, 14, 1), rim_bot)
		draw_rect(Rect2(61, 102, 1, 12), rim_top)
		draw_rect(Rect2(61, 114, 1, 7), rim_bot)
		draw_rect(Rect2(98, 102, 1, 19), rim_bot)
		draw_rect(Rect2(61, 120, 38, 1), rim_bot)
		if bright_tick:
			draw_rect(Rect2(63, 102, 8, 1), COL_CORE_WHITE)
			draw_rect(Rect2(89, 120, 8, 1), COL_CORE_WHITE)

		# Pixel dream-crescent (left) + stepped inner glow + bright core
		draw_rect(Rect2(63, 105, 8, 11), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.18 * npulse))
		draw_rect(Rect2(66, 106, 4, 1), COL_CYAN)
		draw_rect(Rect2(65, 107, 2, 1), COL_CYAN)
		draw_rect(Rect2(64, 108, 2, 5), COL_CYAN)
		draw_rect(Rect2(65, 113, 2, 1), COL_CYAN)
		draw_rect(Rect2(66, 114, 4, 1), COL_CYAN)
		if bright_tick:
			draw_rect(Rect2(64, 109, 1, 3), COL_CORE_WHITE)
		draw_rect(Rect2(68, 109, 1, 2), COL_AMBER_BRIGHT)

		# Neon mini-cassette bars inside sign
		draw_rect(Rect2(74, 107, 19, 8), COL_OUTLINE)
		draw_rect(Rect2(75, 108, 17, 6), Color("#111726"))
		draw_rect(Rect2(76, 108, 6, 6), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.24 * npulse))
		draw_rect(Rect2(85, 108, 6, 6), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.24 * npulse))
		draw_rect(Rect2(77, 109, 4, 4), COL_PINK)
		draw_rect(Rect2(78, 110, 2, 2), COL_OUTLINE)
		draw_rect(Rect2(86, 109, 4, 4), COL_CYAN)
		draw_rect(Rect2(87, 110, 2, 2), COL_OUTLINE)
		if bright_tick:
			draw_rect(Rect2(77, 109, 1, 1), COL_CORE_WHITE)
			draw_rect(Rect2(86, 109, 1, 1), COL_CORE_WHITE)
		draw_rect(Rect2(82, 111, 3, 1), COL_AMBER_BRIGHT)

		# Sill & left jamb colored neon reflection with layered spill
		draw_rect(Rect2(57, 129, 23, 4), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.18 * npulse))
		draw_rect(Rect2(80, 129, 23, 4), Color(COL_PINK.r, COL_PINK.g, COL_PINK.b, 0.18 * npulse))
		draw_rect(Rect2(58, 130, 22, 1), rim_top)
		draw_rect(Rect2(80, 130, 22, 1), rim_bot)
		draw_rect(Rect2(55, 101, 1, 12), rim_top)
		draw_rect(Rect2(55, 113, 1, 10), rim_bot)

	func _draw_warm_awning_and_shelf() -> void:
		var warm_pulse: float = 0.86 + 0.14 * sin(_pulse_time * 2.2)
		# Exterior striped awning valance visible along top of window (x: 56..213, y: 15..21)
		for ax in range(56, 214, 8):
			var seg_w: int = mini(8, 214 - ax)
			var stripe_col: Color = COL_CRIMSON if (((ax - 56) / 8) % 2 == 0) else COL_AMBER
			draw_rect(Rect2(ax, 15, seg_w, 5), stripe_col)
			draw_rect(Rect2(ax, 20, seg_w, 1), COL_AMBER_BRIGHT if stripe_col == COL_AMBER else Color("#5E111B"))
		# Warm valance underside glow
		draw_rect(Rect2(56, 21, 158, 2), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.14 * warm_pulse))

		# Warm brass & glowing amber accent on left desk lamp (x: 22..50, y: 115..136) with stepped halo
		draw_rect(Rect2(17, 129, 37, 19), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.12 * warm_pulse))
		draw_rect(Rect2(22, 131, 27, 12), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.22 * warm_pulse))
		draw_rect(Rect2(27, 115, 6, 3), COL_BRASS)
		draw_rect(Rect2(23, 133, 27, 1), COL_BRASS)
		draw_rect(Rect2(26, 134, 21, 2), COL_AMBER)
		draw_rect(Rect2(32, 132, 7, 4), COL_AMBER_BRIGHT)
		draw_rect(Rect2(34, 133, 3, 2), COL_CORE_WHITE)
		draw_rect(Rect2(29, 136, 13, 1), COL_AMBER_BRIGHT)

		# Right-wall illuminated 2-tier cassette display shelf (x: 225..265, y: 88..134)
		draw_rect(Rect2(223, 86, 44, 50), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.10 * warm_pulse))
		draw_rect(Rect2(225, 88, 40, 46), Color(0.04, 0.05, 0.09, 0.85))
		draw_rect(Rect2(226, 89, 38, 44), Color("#15111B"))
		draw_rect(Rect2(226, 89, 38, 1), COL_BRASS)
		draw_rect(Rect2(226, 110, 38, 2), COL_BRASS)
		draw_rect(Rect2(226, 131, 38, 2), COL_BRASS)
		# Warm under-shelf LED glow strips + stepped halo spill
		draw_rect(Rect2(227, 90, 36, 4), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.24 * warm_pulse))
		draw_rect(Rect2(228, 90, 34, 1), COL_AMBER_BRIGHT)
		draw_rect(Rect2(236, 90, 18, 1), COL_CORE_WHITE)
		draw_rect(Rect2(227, 112, 36, 4), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.20 * warm_pulse))
		draw_rect(Rect2(228, 112, 34, 1), COL_AMBER)

		var spine_cols_top: Array[Color] = [COL_CYAN, COL_PINK, COL_AMBER, COL_LAVENDER, COL_TURQ, COL_PALE_PINK]
		for si in range(spine_cols_top.size()):
			var sx: int = 229 + si * 5
			draw_rect(Rect2(sx, 97, 4, 13), COL_OUTLINE)
			draw_rect(Rect2(sx + 1, 98, 2, 11), spine_cols_top[si])
			draw_rect(Rect2(sx + 1, 100, 2, 2), COL_AMBER_BRIGHT)

		var spine_cols_bot: Array[Color] = [COL_AMBER, COL_TURQ, COL_PINK, COL_CYAN, COL_LAVENDER]
		for si in range(spine_cols_bot.size()):
			var sx: int = 230 + si * 6
			draw_rect(Rect2(sx, 119, 5, 12), COL_OUTLINE)
			draw_rect(Rect2(sx + 1, 120, 3, 10), spine_cols_bot[si])
			draw_rect(Rect2(sx + 1, 122, 3, 2), COL_OUTLINE)

	func _draw_cabinet_rem_receiver() -> void:
		var pulse: float = 0.80 + 0.20 * sin(_pulse_time * 3.8)
		# Small REM receiver box sitting on top of left filing cabinet (x: 6..27, y: 45..54)
		var tip_col: Color = COL_CYAN if (_step % 4 < 2) else COL_LAVENDER
		draw_rect(Rect2(13, 37, 7, 5), Color(tip_col.r, tip_col.g, tip_col.b, 0.22 * pulse))
		draw_rect(Rect2(16, 40, 1, 7), COL_STEEL)
		draw_rect(Rect2(15, 39, 3, 1), tip_col)
		draw_rect(Rect2(16, 39, 1, 1), COL_CORE_WHITE)
		draw_rect(Rect2(7, 47, 19, 7), COL_OUTLINE)
		draw_rect(Rect2(8, 48, 17, 5), COL_METAL)
		var led_a: Color = COL_CYAN if (_step % 4 < 2) else COL_CYAN_DIM
		var led_b: Color = COL_LAVENDER if (_step % 4 >= 2) else COL_PINK_DIM
		draw_rect(Rect2(9, 49, 4, 4), Color(led_a.r, led_a.g, led_a.b, 0.28))
		draw_rect(Rect2(13, 49, 4, 4), Color(led_b.r, led_b.g, led_b.b, 0.28))
		draw_rect(Rect2(10, 50, 2, 2), led_a)
		draw_rect(Rect2(14, 50, 2, 2), led_b)
		draw_rect(Rect2(19, 50, 4, 1), COL_STEEL)


class WindowAtmosphereLayer extends Control:
	const WINDOW_RECT := Rect2i(56, 15, 158, 114)
	const DROP_COUNT := 24
	const SWEEP_COLORS: Array[Color] = [
		Color("#FFE099"),
		Color("#78E8FF"),
		Color("#FF7AD9")
	]

	var _drops: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()
	var _sweep_cooldown: float = 4.5
	var _sweep_active: bool = false
	var _sweep_progress: float = 0.0
	var _sweep_duration: float = 1.35
	var _sweep_dir: int = 1
	var _sweep_color: Color = Color("#FFE099")
	var _redraw_accum: float = 0.0

	func _ready() -> void:
		_rng.randomize()
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		position = Vector2(WINDOW_RECT.position.x, WINDOW_RECT.position.y)
		size = Vector2(WINDOW_RECT.size.x, WINDOW_RECT.size.y)
		clip_contents = true
		_init_drops()
		_sweep_cooldown = _rng.randf_range(7.0, 11.0)

	func _init_drops() -> void:
		_drops.clear()
		var w: int = WINDOW_RECT.size.x
		var h: int = WINDOW_RECT.size.y
		for i in range(DROP_COUNT):
			var is_glass_trickle: bool = (i % 3 == 0)
			_drops.append({
				"x": float((i * 29 + 7) % maxi(1, w - 2)),
				"y": float((i * 17 + 5) % maxi(1, h)),
				"vy": _rng.randf_range(14.0, 26.0) if is_glass_trickle else _rng.randf_range(68.0, 108.0),
				"vx": 0.0 if is_glass_trickle else -14.0,
				"len": 2 if is_glass_trickle else 4,
				"alpha": _rng.randf_range(0.24, 0.42) if is_glass_trickle else _rng.randf_range(0.18, 0.30),
				"trickle": is_glass_trickle
			})

	func _process(delta: float) -> void:
		if not visible:
			return
		var w: float = float(WINDOW_RECT.size.x)
		var h: float = float(WINDOW_RECT.size.y)

		for i in range(_drops.size()):
			var d: Dictionary = _drops[i]
			var nx: float = float(d["x"]) + float(d["vx"]) * delta
			var ny: float = float(d["y"]) + float(d["vy"]) * delta
			if ny >= h + 4.0:
				ny = -float(int(d["len"]))
				nx = _rng.randf_range(2.0, w - 2.0)
			if nx < 0.0:
				nx += w
			d["x"] = nx
			d["y"] = ny
			_drops[i] = d

		if _sweep_active:
			_sweep_progress += delta / maxf(0.1, _sweep_duration)
			if _sweep_progress >= 1.0:
				_sweep_active = false
				_sweep_progress = 0.0
				_sweep_cooldown = _rng.randf_range(7.0, 11.0)
		else:
			_sweep_cooldown -= delta
			if _sweep_cooldown <= 0.0:
				_sweep_active = true
				_sweep_progress = 0.0
				_sweep_duration = _rng.randf_range(1.15, 1.55)
				_sweep_dir = 1 if _rng.randi_range(0, 1) == 0 else -1
				_sweep_color = SWEEP_COLORS[_rng.randi_range(0, SWEEP_COLORS.size() - 1)]

		_redraw_accum += delta
		if _redraw_accum >= 0.05:
			_redraw_accum = fmod(_redraw_accum, 0.05)
			queue_redraw()

	func _draw() -> void:
		var w: int = int(size.x)
		var h: int = int(size.y)

		# Soft passing car headlight / neon sweep across window glass (pixel-stepped diagonal bands)
		if _sweep_active:
			var t: float = clampf(_sweep_progress, 0.0, 1.0)
			var fade: float = sin(t * PI)
			var start_x: float = -34.0 if _sweep_dir > 0 else float(w + 34)
			var end_x: float = float(w + 34) if _sweep_dir > 0 else -34.0
			var head_x: float = lerpf(start_x, end_x, t)
			var outer_col: Color = Color(_sweep_color.r, _sweep_color.g, _sweep_color.b, 0.11 * fade)
			var core_col: Color = Color(_sweep_color.r, _sweep_color.g, _sweep_color.b, 0.21 * fade)
			var strip_h: int = 8
			for sy in range(0, h, strip_h):
				var slant_px: int = int(float(sy) * 0.22) * _sweep_dir
				var bx: int = roundi(head_x) - slant_px
				draw_rect(Rect2(bx - 16, sy, 32, strip_h), outer_col)
				draw_rect(Rect2(bx - 5, sy, 10, strip_h), core_col)

		# Thin pixel raindrops & glass trickles
		for i in range(_drops.size()):
			var d: Dictionary = _drops[i]
			var dx: int = roundi(float(d["x"]))
			var dy: int = roundi(float(d["y"]))
			var dlen: int = int(d["len"])
			var a: float = float(d["alpha"])
			var is_trickle: bool = bool(d["trickle"])
			if is_trickle:
				draw_rect(Rect2(dx, dy, 1, dlen), Color(0.75, 0.92, 1.0, a * 0.65))
				draw_rect(Rect2(dx, dy + dlen, 1, 1), Color(0.92, 0.97, 1.0, a))
			else:
				var half_l: int = maxi(1, int(dlen / 2))
				draw_rect(Rect2(dx, dy, 1, half_l), Color(0.55, 0.86, 1.0, a))
				draw_rect(Rect2(dx - 1, dy + half_l, 1, half_l), Color(0.78, 0.94, 1.0, a * 0.85))


func _ready() -> void:
	_load_backdrop_texture()
	_build_debug_aura_buttons()
	debug_layer.visible = show_aura_debug_buttons
	_setup_interior_detail_layer()
	_setup_hud_indicators()
	_setup_rem_badge()
	top_left_label.text = tr("GAME_TITLE")
	actor_overlay.connect("walk_in_finished", func() -> void: visitor_entered.emit())
	actor_overlay.connect("walk_out_finished", func() -> void: visitor_exited.emit())
	speech_bubble.connect("choice_selected", _on_bubble_choice_selected)
	set_aura_immediate("midnight_blue")
	GameState.player_name_changed.connect(_on_player_name_changed)
	GameState.credits_changed.connect(_on_credits_changed)
	GameState.trust_changed.connect(_on_trust_changed)
	GameState.street_upgrades_changed.connect(_on_street_visuals_changed)
	GameState.shop_tier_changed.connect(_on_shop_tier_visuals_changed)
	_displayed_credits = GameState.credits
	_refresh_credit_display()
	_refresh_trust_display()


func _process(delta: float) -> void:
	if _hud_pulse_timer > 0.0:
		_hud_pulse_timer = maxf(0.0, _hud_pulse_timer - delta)
		if _hud_pulse_timer <= 0.0 and top_credit_label != null:
			top_credit_label.add_theme_color_override("font_color", Color("#78E8FF"))

	_shader_pulse_time += delta
	var mat: ShaderMaterial = aura_backdrop.material as ShaderMaterial
	if mat != null:
		var pulse_val: float = 1.0 + 0.045 * sin(_shader_pulse_time * 1.9)
		mat.set_shader_parameter("glow_pulse", pulse_val)


func set_aura_debug_visible(enabled: bool) -> void:
	show_aura_debug_buttons = enabled
	if debug_layer != null:
		debug_layer.visible = enabled


func _load_backdrop_texture() -> void:
	aura_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(BACKDROP_SPRITE_PATH):
		var loaded := ResourceLoader.load(BACKDROP_SPRITE_PATH)
		if loaded is Texture2D:
			var tex := loaded as Texture2D
			if tex.get_width() == 270 and tex.get_height() == 222:
				aura_backdrop.texture = tex
				return
	if FileAccess.file_exists(BACKDROP_SPRITE_PATH):
		var img := Image.load_from_file(ProjectSettings.globalize_path(BACKDROP_SPRITE_PATH))
		if img != null and not img.is_empty():
			aura_backdrop.texture = ImageTexture.create_from_image(img)


func _build_debug_aura_buttons() -> void:
	for def in DEBUG_BUTTON_DEFS:
		var aura_id := String(def["aura"])
		var btn := Button.new()
		btn.position = def["pos"]
		btn.size = Vector2(28, 28)
		btn.custom_minimum_size = Vector2(28, 28)
		btn.text = tr(String(def["label_key"]))
		btn.focus_mode = Control.FOCUS_NONE

		var pal: Dictionary = AURA_PALETTES[aura_id]
		var swatch := ColorRect.new()
		swatch.position = Vector2(3, 22)
		swatch.size = Vector2(22, 3)
		swatch.color = pal["glow"]
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(swatch)

		btn.pressed.connect(func() -> void:
			AudioManager.play_btn_click()
			AudioManager.haptic_light()
			transition_to_aura(aura_id, AURA_TRANSITION_SEC)
			aura_debug_requested.emit(aura_id)
		)
		debug_layer.add_child(btn)
		_debug_buttons[aura_id] = btn


func set_header_info(night_num: int, clock_text: String) -> void:
	_current_night = night_num
	_current_clock = clock_text
	top_left_label.text = tr("GAME_TITLE")
	top_right_label.text = GameState.tr_fmt("HUD_SHIFT_INFO", {
		"night": str(_current_night),
		"clock": _current_clock
	})
	_refresh_credit_display()


func _setup_hud_indicators() -> void:
	top_token_icon = SleepTokenIconScript.new()
	top_token_icon.name = "TopTokenIcon"
	top_token_icon.position = Vector2(66, 4)
	top_token_icon.call("setup_icon", true)
	top_bar.add_child(top_token_icon)

	top_credit_label = Label.new()
	top_credit_label.name = "TopCreditLabel"
	top_credit_label.position = Vector2(78, 4)
	top_credit_label.size = Vector2(28, 12)
	top_credit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top_credit_label.clip_text = true
	top_credit_label.add_theme_color_override("font_color", Color("#78E8FF"))
	top_bar.add_child(top_credit_label)

	top_trust_icon = TrustHudIcon.new()
	top_trust_icon.name = "TopTrustIcon"
	top_trust_icon.position = Vector2(109, 4)
	top_bar.add_child(top_trust_icon)

	top_trust_label = Label.new()
	top_trust_label.name = "TopTrustLabel"
	top_trust_label.position = Vector2(120, 4)
	top_trust_label.size = Vector2(28, 12)
	top_trust_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top_trust_label.clip_text = true
	top_bar.add_child(top_trust_label)


func _setup_interior_detail_layer() -> void:
	interior_detail_layer = InteriorNeonDetailLayer.new()
	interior_detail_layer.name = "InteriorNeonDetailLayer"
	shop_area.add_child(interior_detail_layer)
	shop_area.move_child(interior_detail_layer, aura_backdrop.get_index() + 1)

	window_atmosphere_layer = WindowAtmosphereLayer.new()
	window_atmosphere_layer.name = "WindowAtmosphereLayer"
	shop_area.add_child(window_atmosphere_layer)
	shop_area.move_child(window_atmosphere_layer, interior_detail_layer.get_index() + 1)


func _setup_rem_badge() -> void:
	rem_status_badge = RemStatusBadge.new()
	rem_status_badge.name = "RemStatusBadge"
	rem_status_badge.visible = false
	shop_area.add_child(rem_status_badge)
	shop_area.move_child(rem_status_badge, actor_overlay.get_index() + 1)

	deep_dream_badge = DeepDreamBadge.new()
	deep_dream_badge.name = "DeepDreamBadge"
	deep_dream_badge.visible = false
	shop_area.add_child(deep_dream_badge)
	shop_area.move_child(deep_dream_badge, rem_status_badge.get_index() + 1)


func _on_street_visuals_changed() -> void:
	if interior_detail_layer != null:
		interior_detail_layer.queue_redraw()


func _on_shop_tier_visuals_changed(_new_tier: int) -> void:
	if interior_detail_layer != null:
		interior_detail_layer.queue_redraw()


func _on_credits_changed(_new_credits: int) -> void:
	if not _credit_hold_active:
		_displayed_credits = GameState.credits
		_refresh_credit_display()


func _on_trust_changed(_new_trust: int, _delta: int) -> void:
	_refresh_trust_display()


func _refresh_credit_display() -> void:
	if top_credit_label == null:
		return
	top_credit_label.text = GameState.tr_fmt("HUD_TOKENS_SHORT", {"cr": str(_displayed_credits)})


func _refresh_trust_display() -> void:
	if top_trust_label == null:
		return
	var tier := GameState.get_trust_tier_info()
	var t_col := Color(String(tier.get("color", "#E09F3E")))
	top_trust_label.text = GameState.tr_fmt("HUD_TRUST_PCT", {"trust": str(GameState.trust)})
	top_trust_label.add_theme_color_override("font_color", t_col)
	if top_trust_icon != null:
		top_trust_icon.call("set_icon_color", t_col)


func hold_displayed_credits(val: int) -> void:
	_credit_hold_active = true
	_displayed_credits = val
	_refresh_credit_display()


func add_displayed_credits_step(delta_cr: int, is_final: bool = false) -> void:
	_displayed_credits += delta_cr
	if is_final:
		_credit_hold_active = false
		_displayed_credits = GameState.credits
	if top_token_icon != null:
		top_token_icon.call("trigger_pulse", 0.26)
	_hud_pulse_timer = 0.24
	if top_credit_label != null:
		top_credit_label.add_theme_color_override("font_color", Color("#FF7AD9"))
	_refresh_credit_display()


func get_token_hud_target_pos() -> Vector2:
	return Vector2(71, 9)


func set_rem_status(state_id: String) -> void:
	if rem_status_badge != null:
		rem_status_badge.call("set_rem_state", state_id)


func set_rem_status_visible(vis: bool) -> void:
	if rem_status_badge != null:
		rem_status_badge.visible = vis
	if deep_dream_badge != null:
		deep_dream_badge.visible = vis and _is_deep_dream_case


func set_deep_dream_active(active: bool) -> void:
	_is_deep_dream_case = active
	if deep_dream_badge != null:
		deep_dream_badge.call("refresh_text")
		var rem_vis: bool = (rem_status_badge != null and rem_status_badge.visible)
		deep_dream_badge.visible = active and rem_vis


func set_visitor_visuals(visitor_style: String, actor_sprite_path: String, expression_paths: Variant = {}) -> void:
	actor_overlay.call("set_visitor_style", visitor_style)
	actor_overlay.call("set_actor_sprite_path", actor_sprite_path)
	var expr_dict: Dictionary = expression_paths if expression_paths is Dictionary else {}
	actor_overlay.call("set_actor_expression_paths", expr_dict)
	speech_bubble.call("set_voice_pitch", float(VISITOR_VOICE_PITCHES.get(visitor_style, 1.0)))


func hide_visitor_immediate() -> void:
	actor_overlay.call("hide_actor_immediate")


func play_visitor_enter(duration: float = 0.82) -> void:
	actor_overlay.call("play_enter_animation", duration)


func play_visitor_exit(duration: float = 0.80, exit_mode: String = "auto") -> void:
	speech_bubble.call("hide_bubble")
	actor_overlay.call("play_exit_animation", duration, exit_mode)


func set_cassette_on_counter(on_counter: bool, animate_drop: bool = true) -> void:
	actor_overlay.call("set_cassette_on_counter", on_counter, animate_drop)


func set_visitor_mood(mood: String) -> void:
	current_mood = mood
	actor_overlay.call("set_visitor_mood", current_mood)


func trigger_anomaly_flinch(duration: float = 0.60) -> void:
	actor_overlay.call("trigger_anomaly_flinch", duration)


func trigger_subconscious_glitch(duration: float = 0.42, amp_px: int = 2) -> void:
	actor_overlay.call("trigger_subconscious_glitch", duration, amp_px)


func set_dialogue(speaker_key: String, dialogue_key: String, mood: String = "neutral", choices: Array = [], instant: bool = false) -> void:
	_current_speaker_key = speaker_key
	_current_dialogue_key = dialogue_key
	_current_choices = choices.duplicate(true)
	current_mood = mood

	var speaker_str := tr(_current_speaker_key)
	var text_str := GameState.tr_fmt(_current_dialogue_key)
	var formatted_choices := _build_formatted_choices(_current_choices)

	actor_overlay.call("set_visitor_mood", current_mood)
	var anchor_var: Variant = actor_overlay.call("get_actor_anchor")
	var tail_x := (anchor_var as Vector2i).x if anchor_var is Vector2i else 135
	speech_bubble.call("set_tail_target_x", tail_x)
	speech_bubble.call("show_bubble", speaker_str, text_str, formatted_choices, instant)
	_sync_live_overlays()


func hide_dialogue() -> void:
	_current_speaker_key = ""
	_current_dialogue_key = ""
	_current_choices.clear()
	speech_bubble.call("hide_bubble")


func _build_formatted_choices(choices: Array) -> Array:
	var formatted: Array = []
	for c in choices:
		if c is Dictionary:
			var d := (c as Dictionary).duplicate()
			d["label_text"] = GameState.tr_fmt(String(d.get("label_key", "")))
			formatted.append(d)
	return formatted


func _on_bubble_choice_selected(choice_index: int, choice_data: Dictionary) -> void:
	_current_choices.clear()
	dialogue_choice_selected.emit(choice_index, choice_data)


func _on_player_name_changed(_new_name: String) -> void:
	if _current_dialogue_key.is_empty():
		return
	var speaker_str := tr(_current_speaker_key)
	var text_str := GameState.tr_fmt(_current_dialogue_key)
	var formatted_choices := _build_formatted_choices(_current_choices)
	speech_bubble.call("refresh_displayed_text", speaker_str, text_str, formatted_choices)


func set_aura_immediate(aura_id: String) -> void:
	if not AURA_PALETTES.has(aura_id):
		aura_id = "midnight_blue"
	if _aura_tween != null and _aura_tween.is_valid():
		_aura_tween.kill()
	current_aura = aura_id
	_from_palette = AURA_PALETTES[aura_id].duplicate()
	_to_palette = AURA_PALETTES[aura_id].duplicate()
	_transition_progress = 1.0
	_push_shader_palettes()
	_set_transition_progress(1.0)
	_highlight_active_debug_button()


func transition_to_aura(aura_id: String, duration: float = AURA_TRANSITION_SEC) -> void:
	if not AURA_PALETTES.has(aura_id):
		return
	var live := _get_interpolated_palette()
	if _aura_tween != null and _aura_tween.is_valid():
		_aura_tween.kill()

	current_aura = aura_id
	_from_palette = live
	_to_palette = AURA_PALETTES[aura_id].duplicate()
	_transition_progress = 0.0
	_push_shader_palettes()
	_set_transition_progress(0.0)
	_highlight_active_debug_button()

	_aura_tween = create_tween()
	_aura_tween.set_trans(Tween.TRANS_SINE)
	_aura_tween.set_ease(Tween.EASE_IN_OUT)
	_aura_tween.tween_method(_set_transition_progress, 0.0, 1.0, duration)


func _get_interpolated_palette() -> Dictionary:
	var t := clampf(_transition_progress, 0.0, 1.0)
	return {
		"dark": (_from_palette["dark"] as Color).lerp(_to_palette["dark"] as Color, t),
		"mid": (_from_palette["mid"] as Color).lerp(_to_palette["mid"] as Color, t),
		"light": (_from_palette["light"] as Color).lerp(_to_palette["light"] as Color, t),
		"glow": (_from_palette["glow"] as Color).lerp(_to_palette["glow"] as Color, t)
	}


func _push_shader_palettes() -> void:
	var mat := aura_backdrop.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("col_dark", _from_palette["dark"])
	mat.set_shader_parameter("col_mid", _from_palette["mid"])
	mat.set_shader_parameter("col_light", _from_palette["light"])
	mat.set_shader_parameter("col_glow", _from_palette["glow"])
	mat.set_shader_parameter("target_dark", _to_palette["dark"])
	mat.set_shader_parameter("target_mid", _to_palette["mid"])
	mat.set_shader_parameter("target_light", _to_palette["light"])
	mat.set_shader_parameter("target_glow", _to_palette["glow"])


func _set_transition_progress(value: float) -> void:
	_transition_progress = clampf(value, 0.0, 1.0)
	var mat := aura_backdrop.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("transition_progress", _transition_progress)
	_sync_live_overlays()


func _sync_live_overlays() -> void:
	var live := _get_interpolated_palette()
	actor_overlay.call("set_live_palette", live["dark"], live["mid"], live["light"], live["glow"])
	speech_bubble.call("set_live_palette", live["dark"], live["mid"], live["light"], live["glow"])


func _highlight_active_debug_button() -> void:
	for key in _debug_buttons.keys():
		var btn: Button = _debug_buttons[key]
		var pal: Dictionary = AURA_PALETTES[key]
		if key == current_aura:
			btn.add_theme_color_override("font_color", pal["glow"])
		else:
			btn.add_theme_color_override("font_color", Color("#E8ECF2"))
