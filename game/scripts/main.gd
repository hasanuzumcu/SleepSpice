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
const VISITOR_ENTER_SEC := 0.82
const VISITOR_EXIT_SEC := 0.80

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
var _case_seq_id: int = 0
var _awaiting_exit_advance: bool = false
var _post_handover_dlg_key: String = ""
var _post_handover_mood: String = "neutral"


func _ready() -> void:
	get_viewport().size_changed.connect(_center_safe_frame)
	_center_safe_frame()
	_setup_overlays()

	lower_deck.connect("case_evaluated", _on_case_evaluated)
	upper_scene.connect("visitor_entered", _on_visitor_entered)
	upper_scene.connect("visitor_exited", _on_visitor_exited)
	upper_scene.connect("dialogue_choice_selected", _on_dialogue_choice_selected)
	$SafeFrame/LowerTapeDeck/TapeStripView.connect("frame_selected", _on_tape_frame_selected)

	GameState.begin_night_shift()
	current_case_idx = 0
	_prepare_boot_backdrop(NIGHT_CASE_PATHS[current_case_idx])
	_set_deck_interactive(false)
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


func _on_continue_shift_requested() -> void:
	GameState.begin_night_shift()
	current_case_idx = 0
	_load_case_from_json(NIGHT_CASE_PATHS[0], false)


func _on_shop_requested() -> void:
	shop_overlay.call("open_shop")


func _on_next_night_requested() -> void:
	_kill_advance_tween()
	GameState.advance_to_next_night()
	SaveManager.save_game()
	current_case_idx = 0
	_load_case_from_json(NIGHT_CASE_PATHS[0], true)


func _set_deck_interactive(enabled: bool) -> void:
	lower_deck.call("set_deck_paused", not enabled)
	var tape_strip := lower_deck.get_node_or_null("TapeStripView")
	if tape_strip != null:
		tape_strip.set("interaction_locked", not enabled)


func _prepare_boot_backdrop(path: String) -> void:
	var aura_id := "midnight_blue"
	var clock_str := "01:15"
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			var data := parsed as Dictionary
			aura_id = String(data.get("aura", aura_id))
			clock_str = String(data.get("clock", clock_str))
	upper_scene.call("set_header_info", GameState.current_night, clock_str)
	upper_scene.call("set_aura_immediate", aura_id)
	upper_scene.call("hide_visitor_immediate")
	upper_scene.call("hide_dialogue")
	upper_scene.call("set_cassette_on_counter", false, false)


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

	_case_seq_id += 1
	_awaiting_exit_advance = false
	_kill_advance_tween()

	active_case = parsed as Dictionary
	var aura_id := String(active_case.get("aura", "midnight_blue"))
	var clock_str := String(active_case.get("clock", "01:15"))
	var visitor_style := String(active_case.get("visitor_style", "leyla"))
	var intro_key := String(active_case.get("intro_dialogue_key", ""))
	var intro_mood := String(active_case.get("intro_mood", "neutral"))
	var actor_sprite_path := String(active_case.get("actor_sprite_path", ""))
	var expr_paths: Variant = active_case.get("actor_expression_paths", {})

	_post_handover_dlg_key = intro_key
	_post_handover_mood = intro_mood

	upper_scene.call("set_header_info", GameState.current_night, clock_str)
	upper_scene.call("set_visitor_visuals", visitor_style, actor_sprite_path, expr_paths)
	upper_scene.call("set_visitor_mood", intro_mood)
	upper_scene.call("hide_dialogue")
	upper_scene.call("set_cassette_on_counter", false, false)
	if smooth_aura:
		upper_scene.call("transition_to_aura", aura_id, AURA_TRANSITION_SEC)
	else:
		upper_scene.call("set_aura_immediate", aura_id)

	lower_deck.call("load_case", active_case, false, false)
	_set_deck_interactive(false)
	upper_scene.call("play_visitor_enter", VISITOR_ENTER_SEC)


func _on_visitor_entered() -> void:
	if active_case.is_empty():
		return
	var visitor_key := String(active_case.get("visitor_name_key", ""))
	var intro_key := String(active_case.get("intro_dialogue_key", ""))
	var intro_mood := String(active_case.get("intro_mood", "neutral"))
	var choices_var: Variant = active_case.get("intro_choices", [])
	var intro_choices: Array = choices_var if choices_var is Array else []

	upper_scene.call("set_dialogue", visitor_key, intro_key, intro_mood, intro_choices, false)
	if intro_choices.is_empty():
		upper_scene.call("set_cassette_on_counter", true, true)
		AudioManager.play_tape_tick()
		_set_deck_interactive(true)


func _on_dialogue_choice_selected(_idx: int, choice_data: Dictionary) -> void:
	if active_case.is_empty():
		return
	var visitor_key := String(active_case.get("visitor_name_key", ""))
	var reply_key := String(choice_data.get("reply_dialogue_key", active_case.get("intro_dialogue_key", "")))
	var reply_mood := String(choice_data.get("reply_mood", active_case.get("intro_mood", "neutral")))
	_post_handover_dlg_key = reply_key
	_post_handover_mood = reply_mood

	upper_scene.call("set_dialogue", visitor_key, reply_key, reply_mood, [], false)
	upper_scene.call("set_cassette_on_counter", true, true)
	AudioManager.play_tape_tick()
	_set_deck_interactive(true)


func _on_tape_frame_selected(idx: int) -> void:
	if bool(lower_deck.get("deck_paused")):
		return
	var tape_strip := lower_deck.get_node_or_null("TapeStripView")
	if tape_strip == null:
		return
	var frames_var: Variant = tape_strip.get("frames")
	if not (frames_var is Array):
		return
	var frames := frames_var as Array
	if idx < 0 or idx >= frames.size():
		return
	var frame_var: Variant = frames[idx]
	if frame_var is Dictionary and bool((frame_var as Dictionary).get("is_anomaly", false)):
		upper_scene.call("trigger_anomaly_flinch", 0.55)


func _on_case_evaluated(result: Dictionary) -> void:
	var visitor_key := String(active_case.get("visitor_name_key", ""))
	if bool(result.get("is_reset", false)):
		upper_scene.call("set_dialogue", visitor_key, _post_handover_dlg_key, _post_handover_mood, [], true)
		return

	_set_deck_interactive(false)
	var dlg_key := String(result.get("dialogue_key", active_case.get("intro_dialogue_key", "")))
	var mood := String(result.get("mood", "neutral"))
	upper_scene.call("set_dialogue", visitor_key, dlg_key, mood, [], false)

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

	var seq_id := _case_seq_id
	var read_delay := clampf(float(GameState.tr_fmt(dlg_key).length()) * 0.029 + 1.45, 2.6, 3.8)
	_kill_advance_tween()
	_advance_tween = create_tween()
	_advance_tween.tween_interval(read_delay)
	_advance_tween.tween_callback(func() -> void:
		if seq_id != _case_seq_id:
			return
		_awaiting_exit_advance = true
		upper_scene.call("play_visitor_exit", VISITOR_EXIT_SEC)
	)


func _on_visitor_exited() -> void:
	if not _awaiting_exit_advance:
		return
	_awaiting_exit_advance = false
	_advance_night_sequence()


func _advance_night_sequence() -> void:
	if current_case_idx + 1 < NIGHT_CASE_PATHS.size():
		current_case_idx += 1
		_load_case_from_json(NIGHT_CASE_PATHS[current_case_idx], true)
	else:
		_open_morning_notes()


func _open_morning_notes() -> void:
	upper_scene.call("set_header_info", GameState.current_night, tr("MORNING_CLOCK"))
	upper_scene.call("transition_to_aura", "amber_fog", AURA_TRANSITION_SEC)
	upper_scene.call("hide_dialogue")
	_set_deck_interactive(false)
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
