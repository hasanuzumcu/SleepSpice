extends Control

signal aura_debug_requested(aura_id: String)

const BACKDROP_SPRITE_PATH := "res://assets/sprites/upper_scene_indexed.png"
const AURA_TRANSITION_SEC := 1.5

# Exact HEX palettes from docs/ART_BIBLE.md
const AURA_PALETTES := {
	"midnight_blue": {
		"dark": Color("#0B1020"),
		"mid": Color("#1B2845"),
		"light": Color("#3E5C76"),
		"glow": Color("#E09F3E")
	},
	"violet_haze": {
		"dark": Color("#140C1C"),
		"mid": Color("#301B3F"),
		"light": Color("#6B3FA0"),
		"glow": Color("#D4A5FF")
	},
	"crimson_alert": {
		"dark": Color("#1A090D"),
		"mid": Color("#4A121C"),
		"light": Color("#8F1D2C"),
		"glow": Color("#FF4D4D")
	},
	"amber_fog": {
		"dark": Color("#1C150A"),
		"mid": Color("#473314"),
		"light": Color("#8C621F"),
		"glow": Color("#F4C95D")
	}
}

const DEBUG_BUTTON_DEFS := [
	{"aura": "midnight_blue", "label_key": "DBG_AURA_MB", "pos": Vector2(210, 14)},
	{"aura": "violet_haze", "label_key": "DBG_AURA_VH", "pos": Vector2(240, 14)},
	{"aura": "crimson_alert", "label_key": "DBG_AURA_CA", "pos": Vector2(210, 44)},
	{"aura": "amber_fog", "label_key": "DBG_AURA_AF", "pos": Vector2(240, 44)}
]

@onready var top_bar: ColorRect = $TopBar
@onready var top_left_label: Label = $TopBar/TopLeftLabel
@onready var top_right_label: Label = $TopBar/TopRightLabel
@onready var aura_backdrop: TextureRect = $ShopArea/AuraBackdrop
@onready var actor_overlay: Control = $ShopArea/ShopActorOverlay
@onready var debug_layer: Control = $ShopArea/AuraDebugLayer
@onready var portrait_view: Control = $DialogueBox/PortraitBoxView
@onready var speaker_label: Label = $DialogueBox/SpeakerLabel
@onready var dialogue_label: Label = $DialogueBox/DialogueLabel

var top_credit_label: Label = null
var current_aura: String = "midnight_blue"
var current_mood: String = "anxious"

var _from_palette: Dictionary = AURA_PALETTES["midnight_blue"].duplicate()
var _to_palette: Dictionary = AURA_PALETTES["midnight_blue"].duplicate()
var _transition_progress: float = 1.0
var _aura_tween: Tween = null
var _debug_buttons: Dictionary = {}
var _current_dialogue_key: String = ""
var _current_speaker_key: String = ""
var _current_night: int = 1
var _current_clock: String = "01:15"


func _ready() -> void:
	_load_backdrop_texture()
	_build_debug_aura_buttons()
	_setup_credit_label()
	top_left_label.text = tr("GAME_TITLE")
	set_aura_immediate("midnight_blue")
	GameState.player_name_changed.connect(_on_player_name_changed)
	GameState.credits_changed.connect(_on_credits_changed)
	_refresh_credit_display()


func _load_backdrop_texture() -> void:
	aura_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(BACKDROP_SPRITE_PATH):
		var loaded := ResourceLoader.load(BACKDROP_SPRITE_PATH)
		if loaded is Texture2D:
			aura_backdrop.texture = loaded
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


func _setup_credit_label() -> void:
	top_credit_label = Label.new()
	top_credit_label.name = "TopCreditLabel"
	top_credit_label.position = Vector2(68, 4)
	top_credit_label.size = Vector2(84, 12)
	top_credit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_credit_label.clip_text = true
	top_credit_label.add_theme_color_override("font_color", Color("#F4C95D"))
	top_bar.add_child(top_credit_label)


func _on_credits_changed(_new_credits: int) -> void:
	_refresh_credit_display()


func _refresh_credit_display() -> void:
	if top_credit_label == null:
		return
	top_credit_label.text = GameState.tr_fmt("HUD_CREDITS", {"cr": str(GameState.credits)})


func set_dialogue(speaker_key: String, dialogue_key: String, mood: String = "anxious") -> void:
	_current_speaker_key = speaker_key
	_current_dialogue_key = dialogue_key
	current_mood = mood
	speaker_label.text = tr(_current_speaker_key) + ":"
	dialogue_label.text = GameState.tr_fmt(_current_dialogue_key)
	actor_overlay.call("set_visitor_mood", current_mood)
	_sync_live_overlays()


func set_visitor_visuals(visitor_style: String, actor_sprite_path: String, portrait_path: String) -> void:
	actor_overlay.call("set_visitor_style", visitor_style)
	actor_overlay.call("set_actor_sprite_path", actor_sprite_path)
	portrait_view.call("set_visitor_style", visitor_style)
	portrait_view.call("set_portrait_path", portrait_path)


func set_visitor_sprites(actor_sprite_path: String, portrait_path: String) -> void:
	actor_overlay.call("set_actor_sprite_path", actor_sprite_path)
	portrait_view.call("set_portrait_path", portrait_path)


func _on_player_name_changed(_new_name: String) -> void:
	if not _current_dialogue_key.is_empty():
		dialogue_label.text = GameState.tr_fmt(_current_dialogue_key)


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
	portrait_view.call("set_palette_and_mood", live["mid"], live["light"], live["glow"], current_mood)
	speaker_label.add_theme_color_override("font_color", live["glow"])


func _highlight_active_debug_button() -> void:
	for key in _debug_buttons.keys():
		var btn: Button = _debug_buttons[key]
		var pal: Dictionary = AURA_PALETTES[key]
		if key == current_aura:
			btn.add_theme_color_override("font_color", pal["glow"])
		else:
			btn.add_theme_color_override("font_color", Color("#E8ECF2"))
