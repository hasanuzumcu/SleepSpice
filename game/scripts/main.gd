extends Control

const ShiftLogOverlayScript := preload("res://scripts/shift_log_overlay.gd")
const MorningNotesOverlayScript := preload("res://scripts/morning_notes_overlay.gd")
const ShopOverlayScript := preload("res://scripts/shop_overlay.gd")
const MuteToggleButtonScript := preload("res://scripts/mute_toggle_button.gd")

const NIGHT_CASE_PATHS: Array[String] = [
	"res://data/cases/test_case_01.json",
	"res://data/cases/test_case_02.json",
	"res://data/cases/test_case_03.json",
	"res://data/cases/test_case_04.json"
]
const BASE_WIDTH := 270
const BASE_HEIGHT := 480
const AURA_TRANSITION_SEC := 1.5
const OUTCOME_READ_DELAY_SEC := 2.6

@onready var safe_frame: Control = $SafeFrame
@onready var upper_scene: Control = $SafeFrame/UpperScene
@onready var lower_deck: Control = $SafeFrame/LowerTapeDeck

var shift_log_overlay: Control = null
var morning_notes_overlay: Control = null
var shop_overlay: Control = null
var mute_toggle_button: Button = null

var active_case: Dictionary = {}
var current_case_idx: int = 0
var _advance_tween: Tween = null


func _ready() -> void:
	get_viewport().size_changed.connect(_center_safe_frame)
	_center_safe_frame()
	_setup_overlays()

	lower_deck.connect("case_evaluated", _on_case_evaluated)

	GameState.begin_night_shift()
	current_case_idx = 0
	_load_case_from_json(NIGHT_CASE_PATHS[current_case_idx], false)

	lower_deck.call("set_deck_paused", true)
	shift_log_overlay.call("open_logbook")


func _setup_overlays() -> void:
	shift_log_overlay = ShiftLogOverlayScript.new()
	shift_log_overlay.position = Vector2.ZERO
	shift_log_overlay.size = Vector2(BASE_WIDTH, BASE_HEIGHT)
	shift_log_overlay.z_index = 20
	shift_log_overlay.visible = false
	shift_log_overlay.connect("shift_started", _on_shift_started)
	shift_log_overlay.connect("continue_shift_requested", _on_continue_shift_requested)
	safe_frame.add_child(shift_log_overlay)

	morning_notes_overlay = MorningNotesOverlayScript.new()
	morning_notes_overlay.position = Vector2.ZERO
	morning_notes_overlay.size = Vector2(BASE_WIDTH, BASE_HEIGHT)
	morning_notes_overlay.z_index = 20
	morning_notes_overlay.visible = false
	morning_notes_overlay.connect("shop_requested", _on_shop_requested)
	safe_frame.add_child(morning_notes_overlay)

	shop_overlay = ShopOverlayScript.new()
	shop_overlay.position = Vector2.ZERO
	shop_overlay.size = Vector2(BASE_WIDTH, BASE_HEIGHT)
	shop_overlay.z_index = 21
	shop_overlay.visible = false
	shop_overlay.connect("next_night_requested", _on_next_night_requested)
	safe_frame.add_child(shop_overlay)

	mute_toggle_button = MuteToggleButtonScript.new()
	mute_toggle_button.position = Vector2(BASE_WIDTH - 28, 0)
	mute_toggle_button.size = Vector2(28, 28)
	mute_toggle_button.z_index = 25
	safe_frame.add_child(mute_toggle_button)


func _on_shift_started() -> void:
	GameState.reset_full_campaign(true)
	SaveManager.save_game()
	current_case_idx = 0
	_load_case_from_json(NIGHT_CASE_PATHS[0], false)
	lower_deck.call("set_deck_paused", false)


func _on_continue_shift_requested() -> void:
	GameState.begin_night_shift()
	current_case_idx = 0
	_load_case_from_json(NIGHT_CASE_PATHS[0], false)
	lower_deck.call("set_deck_paused", false)


func _on_shop_requested() -> void:
	shop_overlay.call("open_shop")


func _on_next_night_requested() -> void:
	_kill_advance_tween()
	GameState.advance_to_next_night()
	SaveManager.save_game()
	current_case_idx = 0
	lower_deck.call("set_deck_paused", false)
	_load_case_from_json(NIGHT_CASE_PATHS[0], true)


func _center_safe_frame() -> void:
	var vp_size := get_viewport_rect().size
	var ox := floori((vp_size.x - float(BASE_WIDTH)) * 0.5)
	var oy := floori((vp_size.y - float(BASE_HEIGHT)) * 0.5)
	safe_frame.position = Vector2(ox, oy)
	safe_frame.size = Vector2(BASE_WIDTH, BASE_HEIGHT)


func _load_case_from_json(path: String, smooth_aura: bool = false) -> void:
	if not FileAccess.file_exists(path):
		push_error("Missing case JSON: " + path)
		return
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("Invalid case JSON: " + path)
		return

	active_case = parsed as Dictionary
	var aura_id := String(active_case.get("aura", "midnight_blue"))
	var clock_str := String(active_case.get("clock", "01:15"))
	var visitor_style := String(active_case.get("visitor_style", "leyla"))
	var visitor_key := String(active_case.get("visitor_name_key", ""))
	var intro_key := String(active_case.get("intro_dialogue_key", ""))
	var actor_sprite_path := String(active_case.get("actor_sprite_path", ""))
	var portrait_path := String(active_case.get("portrait_path", ""))

	upper_scene.call("set_header_info", GameState.current_night, clock_str)
	upper_scene.call("set_visitor_visuals", visitor_style, actor_sprite_path, portrait_path)
	if smooth_aura:
		upper_scene.call("transition_to_aura", aura_id, AURA_TRANSITION_SEC)
	else:
		upper_scene.call("set_aura_immediate", aura_id)
	upper_scene.call("set_dialogue", visitor_key, intro_key, "anxious")
	lower_deck.call("load_case", active_case, false, false)


func _on_case_evaluated(result: Dictionary) -> void:
	var visitor_key := String(active_case.get("visitor_name_key", ""))
	var dlg_key := String(result.get("dialogue_key", active_case.get("intro_dialogue_key", "")))
	var mood := String(result.get("mood", "anxious"))
	upper_scene.call("set_dialogue", visitor_key, dlg_key, mood)

	if bool(result.get("is_reset", false)):
		return

	var res_id := String(result.get("result_id", "UNTOUCHED"))
	var mg_score := float(result.get("minigame_score", 0.0))
	var reward: Dictionary = GameState.award_case_reward(res_id, mg_score)
	var earned_cr := int(reward.get("cr", 0))
	var earned_xp := int(reward.get("xp", 0))

	GameState.record_case_result({
		"case_id": String(active_case.get("case_id", "")),
		"case_number": int(active_case.get("case_number", current_case_idx + 1)),
		"visitor_name_key": visitor_key,
		"result_id": res_id,
		"applied_patch_id": String(result.get("applied_patch_id", "")),
		"morning_key": String(result.get("morning_key", "")),
		"status_color": String(result.get("status_color", "#FF3B4E")),
		"earned_cr": earned_cr,
		"earned_xp": earned_xp
	})
	SaveManager.save_game()

	_kill_advance_tween()
	_advance_tween = create_tween()
	_advance_tween.tween_interval(OUTCOME_READ_DELAY_SEC)
	_advance_tween.tween_callback(_advance_night_sequence)


func _advance_night_sequence() -> void:
	if current_case_idx + 1 < NIGHT_CASE_PATHS.size():
		current_case_idx += 1
		_load_case_from_json(NIGHT_CASE_PATHS[current_case_idx], true)
	else:
		_open_morning_notes()


func _open_morning_notes() -> void:
	upper_scene.call("set_header_info", GameState.current_night, tr("MORNING_CLOCK"))
	upper_scene.call("transition_to_aura", "amber_fog", AURA_TRANSITION_SEC)
	lower_deck.call("set_deck_paused", true)
	morning_notes_overlay.call(
		"show_summary",
		GameState.current_night,
		GameState.night_results,
		GameState.black_tape_archive.size(),
		GameState.night_credits_earned,
		GameState.night_xp_earned,
		GameState.night_rank_leveled_up
	)


func _kill_advance_tween() -> void:
	if _advance_tween != null and _advance_tween.is_valid():
		_advance_tween.kill()
