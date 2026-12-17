extends Control

signal aura_debug_requested(aura_id: String)
signal visitor_entered()
signal visitor_exited()
signal dialogue_choice_selected(choice_index: int, choice_data: Dictionary)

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
@onready var aura_backdrop: TextureRect = $ShopArea/AuraBackdrop
@onready var actor_overlay: Control = $ShopArea/ShopActorOverlay
@onready var speech_bubble: Control = $ShopArea/SpeechBubbleView
@onready var debug_layer: Control = $ShopArea/AuraDebugLayer

var top_credit_label: Label = null
var current_aura: String = "midnight_blue"
var current_mood: String = "neutral"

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


func _ready() -> void:
	_load_backdrop_texture()
	_build_debug_aura_buttons()
	debug_layer.visible = show_aura_debug_buttons
	_setup_credit_label()
	top_left_label.text = tr("GAME_TITLE")
	actor_overlay.connect("walk_in_finished", func() -> void: visitor_entered.emit())
	actor_overlay.connect("walk_out_finished", func() -> void: visitor_exited.emit())
	speech_bubble.connect("choice_selected", _on_bubble_choice_selected)
	set_aura_immediate("midnight_blue")
	GameState.player_name_changed.connect(_on_player_name_changed)
	GameState.credits_changed.connect(_on_credits_changed)
	_refresh_credit_display()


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


func play_visitor_exit(duration: float = 0.80) -> void:
	speech_bubble.call("hide_bubble")
	actor_overlay.call("play_exit_animation", duration)


func set_cassette_on_counter(on_counter: bool, animate_drop: bool = true) -> void:
	actor_overlay.call("set_cassette_on_counter", on_counter, animate_drop)


func set_visitor_mood(mood: String) -> void:
	current_mood = mood
	actor_overlay.call("set_visitor_mood", current_mood)


func trigger_anomaly_flinch(duration: float = 0.60) -> void:
	actor_overlay.call("trigger_anomaly_flinch", duration)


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
