extends Control

const ShiftLogOverlayScript := preload("res://scripts/shift_log_overlay.gd")
const MorningNotesOverlayScript := preload("res://scripts/morning_notes_overlay.gd")
const StreetHubOverlayScript := preload("res://scripts/street_hub_overlay.gd")
const ShopOverlayScript := preload("res://scripts/shop_overlay.gd")
const MuteToggleButtonScript := preload("res://scripts/mute_toggle_button.gd")
const TokenFxOverlayScript := preload("res://scripts/token_fx_overlay.gd")
const JuiceFxOverlayScript := preload("res://scripts/juice_fx_overlay.gd")
const ScanlineOverlayScript := preload("res://scripts/scanline_overlay.gd")
const MinigameRegistryScript := preload("res://scripts/minigames/minigame_registry.gd")

const NIGHT_1_CASE_PATHS: Array[String] = [
	"res://data/cases/test_case_01.json",
	"res://data/cases/test_case_02.json",
	"res://data/cases/test_case_03.json",
	"res://data/cases/test_case_04.json"
]
const NIGHT_2_CASE_PATHS: Array[String] = [
	"res://data/cases/test_case_05.json",
	"res://data/cases/test_case_06.json",
	"res://data/cases/test_case_07.json",
	"res://data/cases/test_case_08.json"
]
const AURA_ORDER: Array[String] = [
	"midnight_blue",
	"violet_haze",
	"crimson_alert",
	"amber_fog"
]
const AURA_CASE_PAIRS := {
	"midnight_blue": ["res://data/cases/test_case_01.json", "res://data/cases/test_case_05.json"],
	"violet_haze": ["res://data/cases/test_case_02.json", "res://data/cases/test_case_06.json"],
	"crimson_alert": ["res://data/cases/test_case_03.json", "res://data/cases/test_case_07.json"],
	"amber_fog": ["res://data/cases/test_case_04.json", "res://data/cases/test_case_08.json"]
}
const NIGHT3_AURA_ORDERS := [
	["violet_haze", "midnight_blue", "crimson_alert", "amber_fog"],
	["amber_fog", "crimson_alert", "violet_haze", "midnight_blue"],
	["midnight_blue", "amber_fog", "violet_haze", "crimson_alert"],
	["violet_haze", "amber_fog", "crimson_alert", "midnight_blue"],
	["amber_fog", "violet_haze", "midnight_blue", "crimson_alert"],
	["midnight_blue", "crimson_alert", "amber_fog", "violet_haze"]
]
const SHIFT_CLOCK_SLOTS: Array[String] = ["01:15", "02:45", "04:10", "05:30"]
const SHIFT_CLOCK_SLOTS_4: Array[String] = ["01:15", "02:45", "04:10", "05:30"]
const SHIFT_CLOCK_SLOTS_5: Array[String] = ["00:45", "02:00", "03:15", "04:25", "05:35"]
const SHIFT_CLOCK_SLOTS_6: Array[String] = ["00:30", "01:30", "02:30", "03:30", "04:30", "05:30"]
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
var street_hub_overlay: Control = null
var shop_overlay: Control = null
var mute_toggle_button: Button = null
var token_fx_overlay: Control = null
var juice_fx_overlay: Control = null
var scanline_overlay: Control = null

var active_case: Dictionary = {}
var current_case_idx: int = 0
var _advance_tween: Tween = null
var _safe_frame_base_pos: Vector2 = Vector2.ZERO
var _screen_shake_tween: Tween = null
var _case_seq_id: int = 0
var _awaiting_exit_advance: bool = false
var _post_handover_dlg_key: String = ""
var _post_handover_mood: String = "neutral"
var _active_night_cases: Array[Dictionary] = []
var _minigame_bag: Array[String] = []
var _rng := RandomNumberGenerator.new()
var _night_registry: RefCounted = null


func _ready() -> void:
	_rng.randomize()
	_night_registry = MinigameRegistryScript.new()
	get_viewport().size_changed.connect(_center_safe_frame)
	_center_safe_frame()
	_setup_overlays()

	lower_deck.connect("case_evaluated", _on_case_evaluated)
	lower_deck.connect("rem_state_changed", _on_rem_state_changed)
	lower_deck.connect("visitor_glitch_requested", _on_visitor_glitch_requested)
	lower_deck.connect("juice_fx_requested", _on_juice_fx_requested)
	upper_scene.connect("visitor_entered", _on_visitor_entered)
	upper_scene.connect("visitor_exited", _on_visitor_exited)
	upper_scene.connect("dialogue_choice_selected", _on_dialogue_choice_selected)
	$SafeFrame/LowerTapeDeck/TapeStripView.connect("frame_selected", _on_tape_frame_selected)

	GameState.begin_night_shift()
	current_case_idx = 0
	var preview_night := maxi(1, int(SaveManager.get_save_preview().get("current_night", 1)))
	_prepare_boot_backdrop(preview_night)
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
	shift_log_overlay.connect("debug_skip_night2_requested", _on_debug_skip_night2_requested)
	safe_frame.add_child(shift_log_overlay)

	morning_notes_overlay = MorningNotesOverlayScript.new()
	morning_notes_overlay.position = Vector2.ZERO
	morning_notes_overlay.size = Vector2(BASE_WIDTH, BASE_HEIGHT)
	morning_notes_overlay.z_index = 20
	morning_notes_overlay.visible = false
	morning_notes_overlay.connect("shop_requested", _on_morning_street_requested)
	safe_frame.add_child(morning_notes_overlay)

	street_hub_overlay = StreetHubOverlayScript.new()
	street_hub_overlay.position = Vector2.ZERO
	street_hub_overlay.size = Vector2(BASE_WIDTH, BASE_HEIGHT)
	street_hub_overlay.z_index = 20
	street_hub_overlay.visible = false
	street_hub_overlay.connect("start_shift_requested", _on_street_start_shift_requested)
	street_hub_overlay.connect("workbench_requested", _on_shop_requested)
	street_hub_overlay.connect("item_purchased_fx", _on_shop_item_purchased_fx)
	safe_frame.add_child(street_hub_overlay)

	shop_overlay = ShopOverlayScript.new()
	shop_overlay.position = Vector2.ZERO
	shop_overlay.size = Vector2(BASE_WIDTH, BASE_HEIGHT)
	shop_overlay.z_index = 22
	shop_overlay.visible = false
	shop_overlay.connect("next_night_requested", _on_next_night_requested)
	shop_overlay.connect("closed_to_street", _on_shop_closed_to_street)
	shop_overlay.connect("item_purchased_fx", _on_shop_item_purchased_fx)
	safe_frame.add_child(shop_overlay)

	mute_toggle_button = MuteToggleButtonScript.new()
	mute_toggle_button.position = Vector2(BASE_WIDTH - 28, 0)
	mute_toggle_button.size = Vector2(28, 28)
	mute_toggle_button.z_index = 25
	safe_frame.add_child(mute_toggle_button)

	token_fx_overlay = TokenFxOverlayScript.new()
	token_fx_overlay.position = Vector2.ZERO
	token_fx_overlay.size = Vector2(BASE_WIDTH, BASE_HEIGHT)
	token_fx_overlay.z_index = 30
	safe_frame.add_child(token_fx_overlay)

	juice_fx_overlay = JuiceFxOverlayScript.new()
	juice_fx_overlay.name = "JuiceFxOverlay"
	juice_fx_overlay.position = Vector2.ZERO
	juice_fx_overlay.size = Vector2(BASE_WIDTH, BASE_HEIGHT)
	juice_fx_overlay.z_index = 35
	safe_frame.add_child(juice_fx_overlay)

	scanline_overlay = ScanlineOverlayScript.new()
	scanline_overlay.name = "ScanlineOverlay"
	scanline_overlay.position = Vector2.ZERO
	scanline_overlay.size = Vector2(BASE_WIDTH, BASE_HEIGHT)
	scanline_overlay.z_index = 40
	safe_frame.add_child(scanline_overlay)


func set_scanlines_enabled(enabled: bool) -> void:
	if scanline_overlay != null:
		scanline_overlay.call("set_scanlines_enabled", enabled)


func _on_shift_started() -> void:
	GameState.reset_full_campaign(true)
	SaveManager.save_game()
	_minigame_bag.clear()
	_open_street_hub()


func _on_continue_shift_requested() -> void:
	GameState.begin_night_shift()
	_open_street_hub()


func _on_debug_skip_night2_requested() -> void:
	_kill_advance_tween()
	GameState.current_night = 2
	if GameState.get_total_patch_stock() < 3:
		for def in GameState.PATCH_DEFS:
			var pid := String(def["id"])
			var cur := GameState.get_patch_stock(pid)
			if cur < GameState.INITIAL_PATCH_STOCK:
				GameState.add_patch(pid, GameState.INITIAL_PATCH_STOCK - cur)
	GameState.night_changed.emit(2)
	GameState.begin_night_shift()
	SaveManager.save_game()
	_open_street_hub()


func _open_street_hub(open_drawer: bool = false) -> void:
	_kill_advance_tween()
	if juice_fx_overlay != null:
		juice_fx_overlay.call("clear_fx")
	_set_deck_interactive(false)
	upper_scene.call("hide_visitor_immediate")
	upper_scene.call("hide_dialogue")
	upper_scene.call("set_cassette_on_counter", false, false)
	upper_scene.call("set_rem_status_visible", false)
	upper_scene.call("set_deep_dream_active", false)
	if street_hub_overlay != null:
		street_hub_overlay.call("open_street_hub", open_drawer)


func _on_morning_street_requested() -> void:
	_kill_advance_tween()
	if token_fx_overlay != null:
		token_fx_overlay.call("clear_fx")
	GameState.advance_to_next_night()
	SaveManager.save_game()
	_open_street_hub(false)


func _on_shop_requested() -> void:
	shop_overlay.call("open_shop")


func _on_shop_closed_to_street() -> void:
	if street_hub_overlay != null:
		street_hub_overlay.call("refresh_hub")


func _on_street_start_shift_requested() -> void:
	_kill_advance_tween()
	if token_fx_overlay != null:
		token_fx_overlay.call("clear_fx")
	GameState.begin_night_shift()
	_prepare_night_playlist(GameState.current_night)
	current_case_idx = 0
	if not _active_night_cases.is_empty():
		_load_case_dict(_active_night_cases[0], false)


func _on_next_night_requested() -> void:
	_kill_advance_tween()
	if token_fx_overlay != null:
		token_fx_overlay.call("clear_fx")
	GameState.advance_to_next_night()
	SaveManager.save_game()
	_prepare_night_playlist(GameState.current_night)
	current_case_idx = 0
	if not _active_night_cases.is_empty():
		_load_case_dict(_active_night_cases[0], true)


func _set_deck_interactive(enabled: bool) -> void:
	lower_deck.call("set_deck_paused", not enabled)
	var tape_strip := lower_deck.get_node_or_null("TapeStripView")
	if tape_strip != null:
		tape_strip.set("interaction_locked", not enabled)


func _prepare_boot_backdrop(night_num: int) -> void:
	var aura_id := "midnight_blue"
	var clock_str := "01:15"
	var preview_case := _get_preview_case_for_night(night_num)
	if not preview_case.is_empty():
		aura_id = String(preview_case.get("aura", aura_id))
		clock_str = String(preview_case.get("clock", clock_str))
	upper_scene.call("set_header_info", night_num, clock_str)
	upper_scene.call("set_aura_immediate", aura_id)
	upper_scene.call("hide_visitor_immediate")
	upper_scene.call("hide_dialogue")
	upper_scene.call("set_cassette_on_counter", false, false)
	upper_scene.call("set_rem_status_visible", false)
	upper_scene.call("set_deep_dream_active", bool(active_case.get("is_deep_dream", false)))


func _get_preview_case_for_night(night_num: int) -> Dictionary:
	if night_num <= 1:
		return _read_case_dict(NIGHT_1_CASE_PATHS[0])
	if night_num == 2:
		var n2_case := _read_case_dict(NIGHT_2_CASE_PATHS[0])
		return n2_case if not n2_case.is_empty() else _read_case_dict(NIGHT_1_CASE_PATHS[0])
	var aura_order := _get_night_aura_order(night_num)
	var first_aura := String(aura_order[0])
	var aura_idx := AURA_ORDER.find(first_aura)
	var pair: Array = AURA_CASE_PAIRS.get(first_aura, [])
	if pair.is_empty():
		return _read_case_dict(NIGHT_1_CASE_PATHS[0])
	var pair_idx := (night_num + aura_idx) % pair.size()
	var preview := _read_case_dict(String(pair[pair_idx]))
	if preview.is_empty():
		return _read_case_dict(NIGHT_1_CASE_PATHS[0])
	preview["clock"] = SHIFT_CLOCK_SLOTS[0]
	return preview


func _get_night_aura_order(night_num: int) -> Array:
	var idx := posmod(night_num - 3, NIGHT3_AURA_ORDERS.size())
	return NIGHT3_AURA_ORDERS[idx]


func _get_clock_slots_for_count(count: int) -> Array[String]:
	if count >= 6:
		return SHIFT_CLOCK_SLOTS_6
	if count == 5:
		return SHIFT_CLOCK_SLOTS_5
	return SHIFT_CLOCK_SLOTS_4


func _prepare_night_playlist(night_num: int) -> void:
	_active_night_cases.clear()
	if _night_registry == null:
		_night_registry = MinigameRegistryScript.new()

	var target_count: int = clampi(GameState.get_cases_per_night(), 4, 6)
	var clock_slots: Array[String] = _get_clock_slots_for_count(target_count)
	var selected_paths: Array[String] = []
	var assign_dynamic_flags: Array[bool] = []

	if night_num <= 1:
		for path in NIGHT_1_CASE_PATHS:
			selected_paths.append(path)
			assign_dynamic_flags.append(false)
		for extra_i in range(target_count - 4):
			if extra_i < NIGHT_2_CASE_PATHS.size():
				selected_paths.append(NIGHT_2_CASE_PATHS[extra_i])
				assign_dynamic_flags.append(true)
	elif night_num == 2:
		for path in NIGHT_2_CASE_PATHS:
			selected_paths.append(path)
			assign_dynamic_flags.append(false)
		for extra_i in range(target_count - 4):
			if extra_i < NIGHT_1_CASE_PATHS.size():
				selected_paths.append(NIGHT_1_CASE_PATHS[extra_i])
				assign_dynamic_flags.append(true)
	else:
		var aura_order: Array = _get_night_aura_order(night_num)
		var extra_paths: Array[String] = []
		for i in range(aura_order.size()):
			var aura_id: String = String(aura_order[i])
			var aura_idx: int = AURA_ORDER.find(aura_id)
			var pair_var: Variant = AURA_CASE_PAIRS.get(aura_id, [])
			var pair: Array = pair_var as Array if pair_var is Array else []
			if pair.is_empty():
				continue
			var pair_idx: int = (night_num + aura_idx) % pair.size()
			var main_path: String = String(pair[pair_idx])
			if not selected_paths.has(main_path):
				selected_paths.append(main_path)
				assign_dynamic_flags.append(true)
			var alt_idx: int = (pair_idx + 1) % pair.size()
			var alt_path: String = String(pair[alt_idx])
			if not extra_paths.has(alt_path):
				extra_paths.append(alt_path)
		for extra_path in extra_paths:
			if selected_paths.size() >= target_count:
				break
			if not selected_paths.has(extra_path):
				selected_paths.append(extra_path)
				assign_dynamic_flags.append(true)

	var limit: int = mini(target_count, selected_paths.size())
	for i in range(limit):
		var case_dict: Dictionary = _read_case_dict(selected_paths[i])
		if case_dict.is_empty():
			continue
		case_dict["case_number"] = i + 1
		case_dict["night"] = night_num
		case_dict["clock"] = clock_slots[i] if i < clock_slots.size() else SHIFT_CLOCK_SLOTS[0]
		case_dict["is_deep_dream"] = false
		if assign_dynamic_flags[i] and _night_registry != null and _night_registry.has_method("build_dynamic_night_actions"):
			var dynamic_actions: Variant = _night_registry.call(
				"build_dynamic_night_actions",
				case_dict,
				night_num,
				_minigame_bag,
				_rng
			)
			if dynamic_actions is Dictionary and not (dynamic_actions as Dictionary).is_empty():
				case_dict["action_minigames"] = dynamic_actions
		_active_night_cases.append(case_dict)

	if GameState.has_street_upgrade("roof_rem_antenna") and not _active_night_cases.is_empty():
		var deep_idx: int = _rng.randi_range(0, _active_night_cases.size() - 1)
		_active_night_cases[deep_idx]["is_deep_dream"] = true


func _read_case_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Missing case JSON: " + path)
		return {}
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("Invalid case JSON: " + path)
		return {}
	return (parsed as Dictionary).duplicate(true)


func _center_safe_frame() -> void:
	var vp_size := get_viewport_rect().size
	var ox := floori((vp_size.x - float(BASE_WIDTH)) * 0.5)
	var oy := floori((vp_size.y - float(BASE_HEIGHT)) * 0.5)
	_safe_frame_base_pos = Vector2(ox, oy)
	safe_frame.position = _safe_frame_base_pos
	safe_frame.size = Vector2(BASE_WIDTH, BASE_HEIGHT)


func trigger_micro_shake(duration: float = 0.18, amp_px: int = 2, with_red_vignette: bool = true) -> void:
	if _screen_shake_tween != null and _screen_shake_tween.is_valid():
		_screen_shake_tween.kill()
	safe_frame.position = _safe_frame_base_pos

	var clamped_dur: float = clampf(duration, 0.14, 0.22)
	var amp: int = clampi(amp_px, 1, 2)
	var offsets: Array[Vector2i] = [
		Vector2i(-amp, amp),
		Vector2i(amp, -1),
		Vector2i(-amp, 0),
		Vector2i(1, amp),
		Vector2i(-1, -1),
		Vector2i(1, 0)
	]
	var step_sec: float = clamped_dur / float(offsets.size())
	_screen_shake_tween = create_tween()
	for ofs in offsets:
		var delta_vec: Vector2 = Vector2(ofs.x, ofs.y)
		_screen_shake_tween.tween_callback(func() -> void:
			safe_frame.position = _safe_frame_base_pos + delta_vec
		)
		_screen_shake_tween.tween_interval(step_sec)
	_screen_shake_tween.tween_callback(func() -> void:
		safe_frame.position = _safe_frame_base_pos
	)

	if with_red_vignette and juice_fx_overlay != null:
		var vig_intensity: float = 0.42 if amp >= 2 else 0.30
		juice_fx_overlay.call("trigger_red_vignette", clamped_dur + 0.04, vig_intensity)


func _on_juice_fx_requested(fx_type: String, payload: Dictionary) -> void:
	if fx_type == "sparks" and juice_fx_overlay != null:
		var origin_var: Variant = payload.get("origin", Vector2(135, 340))
		var origin: Vector2 = origin_var as Vector2 if origin_var is Vector2 else Vector2(135, 340)
		var count: int = int(payload.get("count", 16))
		juice_fx_overlay.call("spawn_sparks", origin, count)
	elif fx_type == "action_flash" and juice_fx_overlay != null:
		var rect_var: Variant = payload.get("rect", Rect2i(111, 352, 48, 46))
		var rect: Rect2i = rect_var as Rect2i if rect_var is Rect2i else Rect2i(111, 352, 48, 46)
		var col_var: Variant = payload.get("color", Color("#78E8FF"))
		var col: Color = col_var as Color if col_var is Color else Color("#78E8FF")
		var dur: float = float(payload.get("duration", 0.14))
		juice_fx_overlay.call("trigger_action_flash", rect, col, dur)
	elif fx_type == "shake_error":
		var dur: float = float(payload.get("duration", 0.18))
		var amp: int = int(payload.get("amp_px", 2))
		var with_red: bool = bool(payload.get("red_vignette", true))
		trigger_micro_shake(dur, amp, with_red)


func _load_case_from_json(path: String, smooth_aura: bool = false) -> void:
	var parsed := _read_case_dict(path)
	if parsed.is_empty():
		return
	_load_case_dict(parsed, smooth_aura)


func _load_case_dict(case_dict: Dictionary, smooth_aura: bool = false) -> void:
	if case_dict.is_empty():
		push_error("Empty case dictionary.")
		return

	_case_seq_id += 1
	_awaiting_exit_advance = false
	_kill_advance_tween()

	active_case = case_dict.duplicate(true)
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
	upper_scene.call("set_rem_status_visible", false)
	upper_scene.call("set_deep_dream_active", bool(active_case.get("is_deep_dream", false)))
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

	upper_scene.call("set_rem_status_visible", true)
	upper_scene.call("set_dialogue", visitor_key, intro_key, intro_mood, intro_choices, false)
	if intro_choices.is_empty():
		upper_scene.call("set_cassette_on_counter", true, true)
		AudioManager.play_tape_tick()
		_trigger_cassette_drop_flash()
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
	_trigger_cassette_drop_flash()
	_set_deck_interactive(true)


func _trigger_cassette_drop_flash() -> void:
	if juice_fx_overlay != null:
		juice_fx_overlay.call("trigger_action_flash", Rect2i(37, 244, 110, 64), Color("#78E8FF"), 0.15)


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
	var rem_penalty := float(result.get("rem_penalty", 0.0))
	var is_deep_dream: bool = bool(active_case.get("is_deep_dream", false))
	var prev_cr := GameState.credits
	var reward: Dictionary = GameState.award_case_reward(res_id, mg_score, rem_penalty, is_deep_dream)
	var earned_cr := int(reward.get("cr", 0))
	var earned_xp := int(reward.get("xp", 0))
	var trust_delta := int(reward.get("trust_delta", 0))

	if earned_cr > 0 and token_fx_overlay != null:
		upper_scene.call("hold_displayed_credits", prev_cr)
		var target_pos: Vector2 = upper_scene.call("get_token_hud_target_pos")
		token_fx_overlay.call(
			"play_earn_fx",
			earned_cr,
			Vector2(135, 198),
			target_pos,
			func(step_amt: int, is_last: bool) -> void:
				upper_scene.call("add_displayed_credits_step", step_amt, is_last)
		)
	else:
		upper_scene.call("hold_displayed_credits", GameState.credits)
		upper_scene.call("add_displayed_credits_step", 0, true)

	if res_id == "WRONG_FRAME" or res_id == "OVERHEAT" or res_id == "UNTOUCHED":
		upper_scene.call("trigger_subconscious_glitch", 0.65, 2)
		if res_id == "WRONG_FRAME" or res_id == "OVERHEAT":
			trigger_micro_shake(0.22, 2, true)
	elif res_id == "PATCH" or res_id == "COPY_PATCH":
		if juice_fx_overlay != null:
			juice_fx_overlay.call("spawn_sparks", Vector2(135, 336), 20, 26.0, 10.0)
			juice_fx_overlay.call("trigger_action_flash", Rect2i(37, 244, 110, 64), Color("#78E8FF"), 0.16)

	GameState.record_case_result({
		"case_id": String(active_case.get("case_id", "")),
		"case_number": int(active_case.get("case_number", current_case_idx + 1)),
		"visitor_name_key": visitor_key,
		"result_id": res_id,
		"applied_patch_id": String(result.get("applied_patch_id", "")),
		"morning_key": String(result.get("morning_key", "")),
		"status_color": String(result.get("status_color", "#FF3B4E")),
		"earned_cr": earned_cr,
		"earned_xp": earned_xp,
		"trust_delta": trust_delta
	})
	SaveManager.save_game()

	var exit_mode := _resolve_wake_fx(result, res_id)
	var seq_id := _case_seq_id
	var read_delay := clampf(float(GameState.tr_fmt(dlg_key).length()) * 0.029 + 1.45, 2.6, 3.8)
	_kill_advance_tween()
	_advance_tween = create_tween()
	_advance_tween.tween_interval(read_delay)
	_advance_tween.tween_callback(func() -> void:
		if seq_id != _case_seq_id:
			return
		_awaiting_exit_advance = true
		upper_scene.call("set_rem_status_visible", false)
		upper_scene.call("play_visitor_exit", VISITOR_EXIT_SEC, exit_mode)
	)


func _resolve_wake_fx(result: Dictionary, res_id: String) -> String:
	var explicit_fx := String(result.get("wake_fx", ""))
	if not explicit_fx.is_empty():
		return explicit_fx
	match res_id:
		"PATCH", "COPY_PATCH":
			return "peaceful"
		"WRONG_FRAME", "OVERHEAT", "UNTOUCHED":
			return "harsh"
		_:
			return "fading"


func _on_rem_state_changed(rem_state: String) -> void:
	upper_scene.call("set_rem_status", rem_state)


func _on_visitor_glitch_requested(duration: float, amp_px: int) -> void:
	upper_scene.call("trigger_subconscious_glitch", duration, amp_px)


func _on_shop_item_purchased_fx(cost: int, anchor_pos: Vector2) -> void:
	if token_fx_overlay != null:
		token_fx_overlay.call("play_spend_fx", cost, anchor_pos)


func _on_visitor_exited() -> void:
	if not _awaiting_exit_advance:
		return
	_awaiting_exit_advance = false
	_advance_night_sequence()


func _advance_night_sequence() -> void:
	if current_case_idx + 1 < _active_night_cases.size():
		current_case_idx += 1
		_load_case_dict(_active_night_cases[current_case_idx], true)
	else:
		_open_morning_notes()


func _open_morning_notes() -> void:
	var neon_bonus: int = GameState.finalize_night_bonuses()
	if neon_bonus > 0:
		SaveManager.save_game()
	upper_scene.call("set_header_info", GameState.current_night, tr("MORNING_CLOCK"))
	upper_scene.call("transition_to_aura", "amber_fog", AURA_TRANSITION_SEC)
	upper_scene.call("hide_dialogue")
	upper_scene.call("set_rem_status_visible", false)
	upper_scene.call("set_deep_dream_active", false)
	_set_deck_interactive(false)
	morning_notes_overlay.call(
		"show_summary",
		GameState.current_night,
		GameState.night_results,
		GameState.black_tape_archive.size(),
		GameState.night_credits_earned,
		GameState.night_xp_earned,
		GameState.night_rank_leveled_up,
		GameState.night_trust_delta
	)


func _kill_advance_tween() -> void:
	if _advance_tween != null and _advance_tween.is_valid():
		_advance_tween.kill()
