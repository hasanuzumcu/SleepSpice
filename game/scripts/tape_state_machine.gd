extends Control

signal case_evaluated(result: Dictionary)
signal rem_state_changed(rem_state: String)
signal visitor_glitch_requested(duration: float, amp_px: int)
signal juice_fx_requested(fx_type: String, payload: Dictionary)

enum State {
	LOADING_CASE,
	SCRUBBING,
	APPLYING_ACTION,
	MINIGAME,
	PLAYING,
	RESULT
}

const PatchSelectorBarScript := preload("res://scripts/patch_selector_bar.gd")
const MinigameRegistryScript := preload("res://scripts/minigames/minigame_registry.gd")
const MinigameOverlayScript := preload("res://scripts/minigames/minigame_overlay.gd")
const FREQ_STEP_SHORT_KEYS: Array[String] = [
	"FREQ_STEP_LOW_SHORT",
	"FREQ_STEP_MID_SHORT",
	"FREQ_STEP_HIGH_SHORT"
]
const FREQ_STEP_FULL_KEYS: Array[String] = [
	"FREQ_STEP_LOW",
	"FREQ_STEP_MID",
	"FREQ_STEP_HIGH"
]
const FREQ_STEP_DELTA := 0.75
const ACTION_SETTLE_SEC := 0.22
const PLAY_STEP_SEC := 0.44
const HEAT_BAR_RECT := Rect2i(6, 85, 258, 11)
const OVERHEAT_WARN_SEC := 10

@onready var freq_button: Button = $UpperDeck/FreqButton
@onready var rewind_button: Button = $UpperDeck/RewindButton
@onready var cassette_bay: Control = $UpperDeck/CassetteBayView
@onready var oscilloscope: Control = $UpperDeck/OscilloscopeView
@onready var tape_strip: Control = $TapeStripView
@onready var freq_label: Label = $TelemetryBar/FreqLabel
@onready var status_label: Label = $TelemetryBar/StatusLabel
@onready var time_label: Label = $TelemetryBar/TimeLabel
@onready var cut_button: Button = $ActionRow/CutButton
@onready var patch_button: Button = $ActionRow/PatchButton
@onready var copy_button: Button = $ActionRow/CopyButton
@onready var play_button: Button = $ActionRow/PlayButton

var patch_selector: Control = null
var minigame_registry: RefCounted = null
var minigame_overlay: Control = null
var coolant_button: Button = null
var _pending_mg_ctx: Dictionary = {}
var _case_mg_scores: Array[float] = []

var current_state: State = State.LOADING_CASE
var case_data: Dictionary = {}
var runtime_frames: Array[Dictionary] = []
var selected_frame_idx: int = 0
var base_freq: float = 4.20
var freq_step: int = 1
var initial_freq_step: int = 1
var target_freq_step: int = 1
var total_duration_str: String = "03:00"

var deck_paused: bool = false
var _requires_head_clean: bool = false
var _head_dirty: bool = false
var _overheat_limit: float = 0.0
var _heat_elapsed: float = 0.0
var _overheat_active: bool = false
var _is_burned: bool = false
var _heat_blink_accum: float = 0.0
var _state_tween: Tween = null
var _shake_tween: Tween = null
var _osc_base_pos: Vector2 = Vector2(150, 4)
var _deck_base_pos: Vector2 = Vector2(0, 240)
var _rem_shock: float = 0.0
var _rem_penalty_points: float = 0.0
var _current_rem_state: String = "deep"
var _ambient_glitch_accum: float = 0.0
var _heat_glitch_accum: float = 0.0


func _ready() -> void:
	_osc_base_pos = Vector2(roundi(oscilloscope.position.x), roundi(oscilloscope.position.y))
	_deck_base_pos = Vector2(roundi(position.x), roundi(position.y))
	minigame_registry = MinigameRegistryScript.new()
	_setup_patch_selector()
	_setup_minigame_overlay()
	_setup_coolant_button()
	_apply_localized_button_captions()
	GameState.coolant_stock_changed.connect(func(_new_stock: int) -> void: _refresh_coolant_button())
	_refresh_coolant_button()
	freq_button.pressed.connect(_on_freq_pressed)
	rewind_button.pressed.connect(_on_rewind_pressed)
	cut_button.pressed.connect(func() -> void: _on_action_requested("CUT"))
	patch_button.pressed.connect(_on_patch_button_pressed)
	copy_button.pressed.connect(func() -> void: _on_action_requested("COPY"))
	play_button.pressed.connect(_on_play_pressed)

	tape_strip.connect("frame_selected", _on_strip_frame_selected)
	tape_strip.connect("strip_scrubbed", _on_strip_scrubbed)


func _setup_patch_selector() -> void:
	patch_selector = PatchSelectorBarScript.new()
	patch_selector.position = Vector2(4, 130)
	patch_selector.size = Vector2(262, 66)
	patch_selector.z_index = 5
	patch_selector.visible = false
	patch_selector.connect("patch_selected", _on_patch_symbol_selected)
	add_child(patch_selector)


func _setup_minigame_overlay() -> void:
	minigame_overlay = MinigameOverlayScript.new()
	minigame_overlay.position = Vector2.ZERO
	minigame_overlay.size = Vector2(270, 240)
	minigame_overlay.z_index = 10
	minigame_overlay.visible = false
	minigame_overlay.connect("completed", _on_minigame_completed)
	minigame_overlay.connect("minigame_mistake", _on_minigame_mistake)
	minigame_overlay.connect("stage_cleared", _on_minigame_stage_cleared)
	add_child(minigame_overlay)


func _setup_coolant_button() -> void:
	coolant_button = Button.new()
	coolant_button.position = Vector2(212, 77)
	coolant_button.size = Vector2(52, 28)
	coolant_button.custom_minimum_size = Vector2(52, 28)
	coolant_button.z_index = 4
	coolant_button.focus_mode = Control.FOCUS_NONE
	coolant_button.visible = false
	coolant_button.clip_text = true
	coolant_button.add_theme_stylebox_override("normal", _make_pixel_button_style(Color("#142A36"), Color("#5AD2F4")))
	coolant_button.add_theme_stylebox_override("hover", _make_pixel_button_style(Color("#1C3B4D"), Color("#8BE3FF")))
	coolant_button.add_theme_stylebox_override("pressed", _make_pixel_button_style(Color("#0B1922"), Color("#5AD2F4")))
	coolant_button.add_theme_stylebox_override("disabled", _make_pixel_button_style(Color("#181C24"), Color("#2A313D")))
	coolant_button.add_theme_color_override("font_color", Color("#5AD2F4"))
	coolant_button.add_theme_color_override("font_hover_color", Color("#E8ECF2"))
	coolant_button.add_theme_color_override("font_pressed_color", Color("#E8ECF2"))
	coolant_button.add_theme_color_override("font_disabled_color", Color("#475263"))
	coolant_button.pressed.connect(_on_coolant_pressed)
	add_child(coolant_button)


func _make_pixel_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(0)
	box.anti_aliasing = false
	box.content_margin_left = 2.0
	box.content_margin_right = 2.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	return box


func _refresh_coolant_button() -> void:
	if coolant_button == null:
		return
	var stock := GameState.get_coolant_stock()
	coolant_button.text = GameState.tr_fmt("BTN_COOLANT_FMT", {"count": str(stock)})
	var should_show := (_overheat_limit > 0.0 and not _is_burned and _overheat_active and not deck_paused)
	coolant_button.visible = should_show
	coolant_button.disabled = (stock <= 0 or current_state != State.SCRUBBING or deck_paused)


func _apply_localized_button_captions() -> void:
	_update_freq_button_caption()
	rewind_button.text = tr("BTN_REWIND")
	cut_button.text = tr("ACT_CUT")
	patch_button.text = tr("ACT_PATCH")
	copy_button.text = tr("ACT_COPY")
	play_button.text = tr("ACT_PLAY")
	_refresh_coolant_button()


func set_deck_paused(paused: bool) -> void:
	deck_paused = paused
	if paused:
		_hide_patch_selector()
		_close_minigame_silently()
	_sync_live_reels()
	_refresh_coolant_button()


func _sync_live_reels() -> void:
	var loaded: bool = (not deck_paused and not runtime_frames.is_empty() and not _is_burned)
	cassette_bay.call("set_tape_loaded", loaded)
	tape_strip.call("set_tape_loaded", loaded)
	if not loaded:
		tape_strip.call("set_reel_drive_speed", 0.0)
		cassette_bay.call("set_reel_drive_speed", 0.0)
		return
	var drive_speed: float = 0.0
	if current_state == State.PLAYING:
		drive_speed = 11.5
	elif current_state == State.MINIGAME:
		drive_speed = 7.0
	elif current_state == State.APPLYING_ACTION:
		drive_speed = 14.0
	tape_strip.call("set_reel_drive_speed", drive_speed)
	var active_vel_var: Variant = tape_strip.call("get_active_reel_speed")
	var active_vel: float = float(active_vel_var) if (active_vel_var is float or active_vel_var is int) else drive_speed
	cassette_bay.call("set_reel_drive_speed", active_vel)


func load_case(data: Dictionary, clear_case_archive: bool = false, preserve_heat: bool = false) -> void:
	_close_minigame_silently()
	_kill_state_tween()
	_kill_shake_tween()
	_hide_patch_selector()
	_case_mg_scores.clear()
	_rem_shock = 0.0
	_ambient_glitch_accum = 0.0
	_heat_glitch_accum = 0.0
	if not clear_case_archive:
		_rem_penalty_points = 0.0
	current_state = State.LOADING_CASE
	case_data = data.duplicate(true)

	var cid := String(case_data.get("case_id", "test_case_01"))
	if clear_case_archive:
		_remove_case_from_black_tape(cid)

	base_freq = float(case_data.get("base_freq", 4.20))
	initial_freq_step = clampi(int(case_data.get("initial_freq_step", 1)), 0, 2)
	target_freq_step = clampi(int(case_data.get("target_freq_step", 1)), 0, 2)
	freq_step = initial_freq_step
	total_duration_str = String(case_data.get("total_duration", "03:00"))

	var base_overheat := maxf(0.0, float(case_data.get("overheat_seconds", 0.0)))
	if base_overheat > 0.0:
		var night_penalty := minf(8.0, float(GameState.get_night_difficulty_level()) * 2.0)
		var fan_bonus := 12.0 if GameState.has_upgrade("copper_fan") else 0.0
		var is_crimson: bool = (String(case_data.get("aura", "")) == "crimson_alert")
		var awning_bonus: float = 6.0 if (is_crimson and GameState.has_street_upgrade("warm_awning")) else 0.0
		_overheat_limit = maxf(20.0, base_overheat - night_penalty + fan_bonus + awning_bonus)
	else:
		_overheat_limit = 0.0
	if not preserve_heat:
		_heat_elapsed = 0.0
	_is_burned = false
	_overheat_active = (_overheat_limit > 0.0)
	_requires_head_clean = bool(case_data.get("head_dirty", false))
	_head_dirty = _requires_head_clean

	runtime_frames.clear()
	var raw_frames: Array = case_data.get("frames", [])
	for i in range(raw_frames.size()):
		var f: Dictionary = (raw_frames[i] as Dictionary).duplicate(true)
		var fid := String(f.get("id", "f_" + str(i)))
		f["intervention"] = "NONE"
		f["patch_id"] = ""
		f["archived"] = GameState.has_archived_signal(cid, fid, GameState.current_night)
		f["seed"] = i + 1
		runtime_frames.append(f)

	selected_frame_idx = clampi(int(case_data.get("initial_frame_index", 0)), 0, max(0, runtime_frames.size() - 1))

	var case_num := int(case_data.get("case_number", 1))
	var visitor_key := String(case_data.get("visitor_name_key", ""))
	cassette_bay.call("set_case_tape_label", case_num, visitor_key)
	cassette_bay.call("set_burned", false)
	oscilloscope.call("set_burned", false)
	oscilloscope.call("set_head_foggy", _head_dirty)
	tape_strip.call("setup_frames", runtime_frames, selected_frame_idx, _is_freq_tuned())
	tape_strip.call("set_head_foggy", _head_dirty)

	_update_freq_button_caption()
	_transition_to(State.SCRUBBING)
	_refresh_all_views()
	_update_rem_state(true)
	queue_redraw()


func _process(delta: float) -> void:
	if deck_paused:
		return

	_sync_live_reels()

	if _rem_shock > 0.0:
		_rem_shock = maxf(0.0, _rem_shock - delta * 0.22)

	if current_state == State.SCRUBBING and not runtime_frames.is_empty() and _is_frame_unresolved_glitch(runtime_frames[selected_frame_idx]):
		_ambient_glitch_accum += delta
		if _ambient_glitch_accum >= 1.7:
			_ambient_glitch_accum = fmod(_ambient_glitch_accum, 1.7)
			visitor_glitch_requested.emit(0.20, 1)
	else:
		_ambient_glitch_accum = 0.0

	if (
		_overheat_active
		and (
			current_state == State.SCRUBBING
			or current_state == State.APPLYING_ACTION
			or current_state == State.MINIGAME
		)
	):
		var prev_rem := ceili(_overheat_limit - _heat_elapsed)
		_heat_elapsed = minf(_overheat_limit, _heat_elapsed + delta)
		var new_rem := ceili(_overheat_limit - _heat_elapsed)
		_heat_blink_accum += delta

		if new_rem < prev_rem and new_rem >= 1 and new_rem <= OVERHEAT_WARN_SEC:
			var urgency_pitch := 1.0 + float(OVERHEAT_WARN_SEC - new_rem) * 0.018
			AudioManager.play_overheat_beep(urgency_pitch)
			visitor_glitch_requested.emit(0.28, 2)

		var heat_ratio := _heat_elapsed / maxf(0.001, _overheat_limit)
		if heat_ratio >= 0.55:
			_heat_glitch_accum += delta
			if _heat_glitch_accum >= 1.5:
				_heat_glitch_accum = fmod(_heat_glitch_accum, 1.5)
				visitor_glitch_requested.emit(0.22, 1)
		else:
			_heat_glitch_accum = 0.0

		if minigame_overlay != null and minigame_overlay.visible:
			minigame_overlay.call(
				"set_overheat_state",
				_overheat_active,
				_heat_elapsed,
				_overheat_limit,
				_is_burned,
				_heat_blink_accum
			)

		queue_redraw()

		if _heat_elapsed >= _overheat_limit:
			_trigger_overheat_burn()
			return

	_update_rem_state()


func _trigger_overheat_burn() -> void:
	_close_minigame_silently()
	_overheat_active = false
	_is_burned = true
	_kill_state_tween()
	_hide_patch_selector()
	_transition_to(State.RESULT)

	AudioManager.play_result_tone(false)
	AudioManager.haptic_error()
	_trigger_panel_shake(2, 0.056, true)
	juice_fx_requested.emit("shake_error", {"duration": 0.22, "amp_px": 2, "red_vignette": true})

	cassette_bay.call("set_burned", true)
	oscilloscope.call("set_burned", true)
	oscilloscope.call("trigger_flash", "DENY")
	tape_strip.call("set_burned", true)
	_set_status_text("STATUS_TAPE_BURNED", Color("#FF3B4E"))
	_update_rem_state(true)
	queue_redraw()

	var outcomes: Dictionary = case_data.get("outcomes", {})
	var outcome: Dictionary = outcomes.get("OVERHEAT", outcomes.get("UNTOUCHED", {})).duplicate(true)
	outcome["result_id"] = "OVERHEAT"
	outcome["applied_patch_id"] = ""
	outcome["minigame_score"] = 0.0
	outcome["rem_penalty"] = _rem_penalty_points
	case_evaluated.emit(outcome)


func _is_frame_unresolved_glitch(frame: Dictionary) -> bool:
	if _head_dirty and current_state != State.PLAYING:
		return false
	var interv := String(frame.get("intervention", "NONE"))
	if interv != "NONE":
		return false
	var is_anom := bool(frame.get("is_anomaly", false))
	var false_anom := bool(frame.get("false_anomaly", false))
	return is_anom or (false_anom and not _is_freq_tuned())


func _trigger_panel_shake(amp_px: int = 1, duration_sec: float = 0.048, include_deck: bool = false) -> void:
	_kill_shake_tween()
	var offsets: Array[Vector2i] = [
		Vector2i(-amp_px, 1),
		Vector2i(amp_px, -1),
		Vector2i(-1, 0),
		Vector2i(1, 0)
	]
	var step_sec := clampf(duration_sec, 0.040, 0.060) / float(offsets.size())
	_shake_tween = create_tween()
	for ofs in offsets:
		var delta_vec := Vector2(ofs.x, ofs.y)
		_shake_tween.tween_callback(func() -> void:
			oscilloscope.position = _osc_base_pos + delta_vec
			if include_deck:
				position = _deck_base_pos + delta_vec
		)
		_shake_tween.tween_interval(step_sec)
	_shake_tween.tween_callback(_reset_shake_positions)


func _reset_shake_positions() -> void:
	oscilloscope.position = _osc_base_pos
	position = _deck_base_pos


func _kill_shake_tween() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_reset_shake_positions()


func _refund_uncommitted_patches() -> void:
	for f in runtime_frames:
		var pid := String(f.get("patch_id", ""))
		if not pid.is_empty():
			GameState.refund_patch(pid)
			f["patch_id"] = ""


func _remove_case_from_black_tape(cid: String) -> void:
	var kept: Array[Dictionary] = []
	var changed := false
	for item in GameState.black_tape_archive:
		if String(item.get("case_id", "")) == cid and int(item.get("night", 1)) == GameState.current_night:
			changed = true
		else:
			kept.append(item)
	if changed:
		GameState.black_tape_archive = kept
		GameState.black_tape_updated.emit(GameState.black_tape_archive.size())


func _transition_to(next_state: State) -> void:
	current_state = next_state
	var can_edit := (current_state == State.SCRUBBING)
	var is_busy := (
		current_state == State.PLAYING
		or current_state == State.APPLYING_ACTION
		or current_state == State.MINIGAME
		or current_state == State.RESULT
	)

	tape_strip.set("interaction_locked", is_busy)
	cut_button.disabled = not can_edit
	patch_button.disabled = not can_edit
	copy_button.disabled = not can_edit
	play_button.disabled = not can_edit
	freq_button.disabled = is_busy
	rewind_button.disabled = not can_edit
	_refresh_coolant_button()


func _get_current_freq() -> float:
	return base_freq + float(freq_step - target_freq_step) * FREQ_STEP_DELTA


func _is_freq_tuned() -> bool:
	return freq_step == target_freq_step


func _update_freq_button_caption() -> void:
	if freq_button == null:
		return
	if _requires_head_clean:
		freq_button.text = tr("BTN_HEAD_DIRTY" if _head_dirty else "BTN_HEAD_CLEAN")
		freq_button.add_theme_color_override("font_color", Color("#F4C95D") if _head_dirty else Color("#39D98A"))
		return
	var step_short := tr(FREQ_STEP_SHORT_KEYS[clampi(freq_step, 0, 2)])
	freq_button.text = GameState.tr_fmt("BTN_FREQ_STEP", {"step": step_short})
	if not _is_freq_tuned():
		freq_button.add_theme_color_override("font_color", Color("#E09F3E"))
	elif initial_freq_step != target_freq_step:
		freq_button.add_theme_color_override("font_color", Color("#39D98A"))
	else:
		freq_button.add_theme_color_override("font_color", Color("#E8ECF2"))


func _on_freq_pressed() -> void:
	if deck_paused or current_state != State.SCRUBBING:
		return
	AudioManager.play_btn_click()
	_hide_patch_selector()
	if _requires_head_clean:
		if not _head_dirty:
			_set_status_text("STATUS_HEAD_ALREADY_CLEAN", Color("#39D98A"))
			AudioManager.haptic_light()
			return
		_try_launch_minigame("FREQ", {"is_head_clean": true})
		return
	if minigame_registry != null and not runtime_frames.is_empty():
		var freq_spec: Dictionary = minigame_registry.resolve_for_action(
			"FREQ",
			case_data,
			runtime_frames[selected_frame_idx]
		)
		if not freq_spec.is_empty():
			if _is_freq_tuned():
				_set_status_text("STATUS_FREQ_ALREADY_LOCKED", Color("#39D98A"))
				AudioManager.haptic_light()
				return
			if _try_launch_minigame("FREQ", {}):
				return
	freq_step = (freq_step + 1) % 3
	_update_freq_button_caption()
	tape_strip.call("set_freq_tuned", _is_freq_tuned())
	cassette_bay.call("advance_reels", 1)
	_sync_oscilloscope_and_time()

	if not runtime_frames.is_empty() and _is_frame_unresolved_glitch(runtime_frames[selected_frame_idx]):
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_anomaly()
		_trigger_panel_shake(1, 0.048, false)
		visitor_glitch_requested.emit(0.32, 1)
	else:
		AudioManager.haptic_light()

	var full_step := tr(FREQ_STEP_FULL_KEYS[freq_step])
	if _is_freq_tuned():
		_set_status_raw(GameState.tr_fmt("STATUS_FREQ_TUNED", {"step": full_step}), Color("#39D98A"))
	else:
		_set_status_raw(GameState.tr_fmt("STATUS_DETUNED", {"step": full_step}), Color("#E09F3E"))
	_update_rem_state()


func _on_rewind_pressed() -> void:
	if deck_paused or current_state != State.SCRUBBING or case_data.is_empty():
		return
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	_refund_uncommitted_patches()
	load_case(case_data, true, _overheat_limit > 0.0)
	var reset_info := {
		"is_reset": true,
		"dialogue_key": String(case_data.get("intro_dialogue_key", "")),
		"aura": String(case_data.get("aura", "midnight_blue")),
		"mood": "anxious"
	}
	case_evaluated.emit(reset_info)


func _on_strip_frame_selected(index: int) -> void:
	_hide_patch_selector()
	selected_frame_idx = clampi(index, 0, max(0, runtime_frames.size() - 1))
	AudioManager.play_tape_tick()

	if not runtime_frames.is_empty() and _is_frame_unresolved_glitch(runtime_frames[selected_frame_idx]):
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_anomaly()
		_trigger_panel_shake(1, 0.048, false)
		visitor_glitch_requested.emit(0.32, 1)
	else:
		AudioManager.haptic_light()

	_refresh_all_views()
	_update_rem_state()


func _on_strip_scrubbed(step_dir: int) -> void:
	_hide_patch_selector()
	cassette_bay.call("advance_reels", step_dir)


func _hide_patch_selector() -> void:
	if patch_selector != null:
		patch_selector.visible = false


func _on_patch_button_pressed() -> void:
	if deck_paused or current_state != State.SCRUBBING or runtime_frames.is_empty():
		return
	AudioManager.play_btn_click()
	if patch_selector.visible:
		AudioManager.haptic_light()
		_hide_patch_selector()
		return
	if GameState.get_total_patch_stock() <= 0:
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		_trigger_panel_shake(2, 0.056, true)
		oscilloscope.call("trigger_flash", "DENY")
		juice_fx_requested.emit("shake_error", {"duration": 0.20, "amp_px": 2, "red_vignette": true})
		_set_status_text("STATUS_PATCH_EMPTY", Color("#FF3B4E"))
		_register_rem_disturbance(0.38, 0.4, 0.32, 1)
		return
	AudioManager.haptic_light()
	patch_selector.call("refresh_stock")
	patch_selector.visible = true


func _on_patch_symbol_selected(patch_id: String) -> void:
	if deck_paused or current_state != State.SCRUBBING or runtime_frames.is_empty():
		return
	if GameState.get_patch_stock(patch_id) <= 0:
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		_trigger_panel_shake(2, 0.056, true)
		oscilloscope.call("trigger_flash", "DENY")
		juice_fx_requested.emit("shake_error", {"duration": 0.20, "amp_px": 2, "red_vignette": true})
		_set_status_text("STATUS_PATCH_EMPTY", Color("#FF3B4E"))
		_register_rem_disturbance(0.38, 0.4, 0.32, 1)
		return
	if not _try_launch_minigame("PATCH", {"patch_id": patch_id}):
		_apply_patch_to_frame(patch_id)


func _apply_patch_to_frame(patch_id: String) -> void:
	if runtime_frames.is_empty():
		return
	var frame := runtime_frames[selected_frame_idx]
	var prev_patch := String(frame.get("patch_id", ""))
	if not prev_patch.is_empty():
		GameState.refund_patch(prev_patch)
		frame["patch_id"] = ""

	if not GameState.consume_patch(patch_id):
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		_trigger_panel_shake(2, 0.056, true)
		oscilloscope.call("trigger_flash", "DENY")
		juice_fx_requested.emit("shake_error", {"duration": 0.20, "amp_px": 2, "red_vignette": true})
		_set_status_text("STATUS_PATCH_EMPTY", Color("#FF3B4E"))
		return

	var is_real_anom := bool(frame.get("is_anomaly", false))
	if not is_real_anom:
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		_trigger_panel_shake(2, 0.056, true)
		_register_rem_disturbance(1.0, 2.5, 0.65, 2)
		juice_fx_requested.emit("shake_error", {"duration": 0.20, "amp_px": 2, "red_vignette": true})
	else:
		AudioManager.haptic_light()
		juice_fx_requested.emit("sparks", {"origin": Vector2(135, 355), "count": 16})
		juice_fx_requested.emit("action_flash", {"rect": Rect2i(111, 352, 48, 46), "color": Color("#78E8FF"), "duration": 0.16})

	_transition_to(State.APPLYING_ACTION)
	frame["intervention"] = "PATCH"
	frame["patch_id"] = patch_id
	runtime_frames[selected_frame_idx] = frame
	cassette_bay.call("advance_reels", 1)
	oscilloscope.call("trigger_flash", "PATCH")
	tape_strip.queue_redraw()
	_sync_oscilloscope_and_time()

	var p_name := tr(GameState.get_patch_name_key(patch_id))
	_set_status_raw(GameState.tr_fmt("STATUS_ACTION_PATCH", {"patch": p_name}), Color("#39D98A"))
	_return_to_scrubbing_after_delay()


func _on_action_requested(action_id: String) -> void:
	if deck_paused or current_state != State.SCRUBBING or runtime_frames.is_empty():
		return
	AudioManager.play_btn_click()
	_hide_patch_selector()

	var frame := runtime_frames[selected_frame_idx]
	var cid := String(case_data.get("case_id", "test_case_01"))

	if action_id == "COPY":
		if _head_dirty:
			AudioManager.play_anomaly_buzz()
			AudioManager.haptic_error()
			_trigger_panel_shake(2, 0.056, true)
			oscilloscope.call("trigger_flash", "DENY")
			_set_status_text("STATUS_CLEAN_HEAD_FIRST", Color("#F4C95D"))
			_register_rem_disturbance(0.38, 0.4, 0.32, 1)
			return
		var is_anom := bool(frame.get("is_anomaly", false))
		var false_anom := bool(frame.get("false_anomaly", false))
		if not _is_freq_tuned() and (is_anom or false_anom):
			AudioManager.play_anomaly_buzz()
			AudioManager.haptic_error()
			_trigger_panel_shake(2, 0.056, true)
			oscilloscope.call("trigger_flash", "DENY")
			_set_status_text("STATUS_TUNE_FIRST", Color("#E09F3E"))
			_register_rem_disturbance(0.38, 0.4, 0.32, 1)
			return
		if not is_anom:
			AudioManager.play_anomaly_buzz()
			AudioManager.haptic_error()
			_trigger_panel_shake(2, 0.056, true)
			oscilloscope.call("trigger_flash", "DENY")
			_set_status_text("STATUS_NO_ANOMALY_COPY", Color("#FF3B4E"))
			_register_rem_disturbance(0.38, 0.4, 0.32, 1)
			return
		if bool(frame.get("archived", false)) or GameState.has_archived_signal(cid, String(frame.get("id", "")), GameState.current_night):
			AudioManager.haptic_light()
			_set_status_text("STATUS_ALREADY_COPIED", Color("#D4A5FF"))
			return

		if not _try_launch_minigame("COPY", {}):
			_apply_copy_to_frame()
		return

	# CUT intervention
	if not _try_launch_minigame("CUT", {}):
		_apply_cut_to_frame()


func _apply_copy_to_frame() -> void:
	if runtime_frames.is_empty():
		return
	var frame := runtime_frames[selected_frame_idx]
	var cid := String(case_data.get("case_id", "test_case_01"))
	AudioManager.haptic_light()
	_transition_to(State.APPLYING_ACTION)
	var newly_added := GameState.archive_anomaly_signal(cid, frame)
	frame["archived"] = true
	runtime_frames[selected_frame_idx] = frame
	cassette_bay.call("trigger_archive_flash")
	cassette_bay.call("advance_reels", 1)
	oscilloscope.call("trigger_flash", "COPY")
	juice_fx_requested.emit("action_flash", {"rect": Rect2i(111, 352, 48, 46), "color": Color("#D4A5FF"), "duration": 0.15})
	tape_strip.queue_redraw()
	_sync_oscilloscope_and_time()
	var copy_key := "STATUS_ACTION_COPY" if newly_added else "STATUS_ALREADY_COPIED"
	_set_status_text(copy_key, Color("#D4A5FF"))
	_return_to_scrubbing_after_delay()


func _apply_cut_to_frame() -> void:
	if runtime_frames.is_empty():
		return
	var frame := runtime_frames[selected_frame_idx]
	var prev_patch := String(frame.get("patch_id", ""))
	if not prev_patch.is_empty():
		GameState.refund_patch(prev_patch)
		frame["patch_id"] = ""

	if not bool(frame.get("is_anomaly", false)):
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		_trigger_panel_shake(2, 0.056, true)
		_register_rem_disturbance(1.0, 2.5, 0.65, 2)
		juice_fx_requested.emit("shake_error", {"duration": 0.20, "amp_px": 2, "red_vignette": true})
	else:
		AudioManager.haptic_light()
		juice_fx_requested.emit("action_flash", {"rect": Rect2i(111, 352, 48, 46), "color": Color("#FFB347"), "duration": 0.15})

	_transition_to(State.APPLYING_ACTION)
	frame["intervention"] = "CUT"
	runtime_frames[selected_frame_idx] = frame
	cassette_bay.call("advance_reels", 1)
	oscilloscope.call("trigger_flash", "CUT")
	tape_strip.queue_redraw()
	_sync_oscilloscope_and_time()
	_set_status_text("STATUS_ACTION_CUT", Color("#E09F3E"))
	_return_to_scrubbing_after_delay()


func _try_launch_minigame(action_id: String, ctx: Dictionary) -> bool:
	if minigame_registry == null or minigame_overlay == null or runtime_frames.is_empty():
		return false
	var stages: Array = minigame_registry.call(
		"resolve_chain_for_action",
		action_id,
		case_data,
		runtime_frames[selected_frame_idx]
	)
	if stages.is_empty():
		return false
	_hide_patch_selector()
	_pending_mg_ctx = ctx.duplicate(true)
	_pending_mg_ctx["action"] = action_id
	_pending_mg_ctx["frame_idx"] = selected_frame_idx
	_transition_to(State.MINIGAME)
	var ok: bool = bool(minigame_overlay.call(
		"open_minigame_chain",
		minigame_registry,
		stages,
		_pending_mg_ctx
	))
	minigame_overlay.call(
		"set_overheat_state",
		_overheat_active,
		_heat_elapsed,
		_overheat_limit,
		_is_burned,
		_heat_blink_accum
	)
	if not ok:
		_pending_mg_ctx.clear()
		_transition_to(State.SCRUBBING)
		return false
	AudioManager.haptic_light()
	return true


func _close_minigame_silently() -> void:
	if minigame_overlay != null and bool(minigame_overlay.call("is_open")):
		minigame_overlay.call("force_close")
	_pending_mg_ctx.clear()
	if current_state == State.MINIGAME:
		_transition_to(State.SCRUBBING)


func _on_minigame_completed(success: bool, score: float) -> void:
	var ctx := _pending_mg_ctx.duplicate(true)
	_pending_mg_ctx.clear()
	if _is_burned or current_state != State.MINIGAME:
		return
	selected_frame_idx = clampi(int(ctx.get("frame_idx", selected_frame_idx)), 0, max(0, runtime_frames.size() - 1))
	_transition_to(State.SCRUBBING)
	var action_id := String(ctx.get("action", ""))
	if score < 0.0:
		AudioManager.haptic_light()
		_set_status_text("STATUS_MG_CANCELLED", Color("#8A95A6"))
		return
	if success:
		if score >= 0.0:
			_case_mg_scores.append(clampf(score, 0.0, 1.0))
		juice_fx_requested.emit("sparks", {"origin": Vector2(135, 340), "count": 18})
		if action_id == "CUT":
			_apply_cut_to_frame()
		elif action_id == "PATCH":
			_apply_patch_to_frame(String(ctx.get("patch_id", "")))
		elif action_id == "COPY":
			_apply_copy_to_frame()
		elif action_id == "FREQ":
			if bool(ctx.get("is_head_clean", false)) or _requires_head_clean:
				_head_dirty = false
				freq_step = target_freq_step
				_update_freq_button_caption()
				tape_strip.call("set_head_foggy", false)
				tape_strip.call("set_freq_tuned", true)
				oscilloscope.call("set_head_foggy", false)
				cassette_bay.call("advance_reels", 1)
				_sync_oscilloscope_and_time()
				oscilloscope.call("trigger_flash", "PATCH")
				AudioManager.haptic_light()
				_set_status_text("STATUS_HEAD_CLEANED", Color("#39D98A"))
				if not runtime_frames.is_empty() and _is_frame_unresolved_glitch(runtime_frames[selected_frame_idx]):
					AudioManager.play_anomaly_buzz()
					AudioManager.haptic_anomaly()
			else:
				freq_step = target_freq_step
				_update_freq_button_caption()
				tape_strip.call("set_freq_tuned", true)
				cassette_bay.call("advance_reels", 1)
				_sync_oscilloscope_and_time()
				oscilloscope.call("trigger_flash", "PATCH")
				AudioManager.haptic_light()
				_set_status_text("STATUS_FREQ_LOCKED", Color("#39D98A"))
	else:
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		_trigger_panel_shake(2, 0.056, true)
		oscilloscope.call("trigger_flash", "DENY")
		juice_fx_requested.emit("shake_error", {"duration": 0.20, "amp_px": 2, "red_vignette": true})
		var has_ant := GameState.has_upgrade("rem_stabilizer")
		_register_rem_disturbance(0.40 if has_ant else 0.75, 0.75 if has_ant else 1.5, 0.55, 2)
		if action_id == "CUT":
			_set_status_text("STATUS_MG_CUT_FAILED", Color("#FF3B4E"))
		elif action_id == "PATCH":
			_set_status_text("STATUS_MG_PATCH_FAILED", Color("#FF3B4E"))
		elif action_id == "COPY":
			_set_status_text("STATUS_MG_COPY_FAILED", Color("#FF3B4E"))
		elif action_id == "FREQ":
			if bool(ctx.get("is_head_clean", false)) or _requires_head_clean:
				_set_status_text("STATUS_MG_CLEAN_FAILED", Color("#FF3B4E"))
			else:
				_set_status_text("STATUS_MG_WAVE_FAILED", Color("#FF3B4E"))


func _on_minigame_mistake() -> void:
	if _is_burned or deck_paused:
		return
	var has_ant := GameState.has_upgrade("rem_stabilizer")
	_register_rem_disturbance(
		0.24 if has_ant else 0.48,
		0.45 if has_ant else 1.0,
		0.24 if has_ant else 0.42,
		1 if has_ant else 2
	)
	juice_fx_requested.emit("shake_error", {"duration": 0.15, "amp_px": 1, "red_vignette": true})


func _on_minigame_stage_cleared() -> void:
	if _is_burned or deck_paused:
		return
	juice_fx_requested.emit("sparks", {"origin": Vector2(135, 340), "count": 12})


func _register_rem_disturbance(shock_add: float, penalty_add: float, glitch_dur: float, glitch_amp: int) -> void:
	_rem_shock = minf(1.0, _rem_shock + shock_add)
	_rem_penalty_points += penalty_add
	visitor_glitch_requested.emit(glitch_dur, glitch_amp)
	_update_rem_state()


func _update_rem_state(force_emit: bool = false) -> void:
	var prev_state: String = _current_rem_state
	var next_state := _compute_rem_state()
	if force_emit or next_state != _current_rem_state:
		_current_rem_state = next_state
		rem_state_changed.emit(_current_rem_state)
		if not force_emit and _current_rem_state == "critical" and prev_state != "critical" and not _is_burned:
			juice_fx_requested.emit("shake_error", {"duration": 0.16, "amp_px": 1, "red_vignette": true})


func _compute_rem_state() -> String:
	if _is_burned:
		return "critical"
	if _overheat_active and _overheat_limit > 0.0:
		var rem_sec := ceili(_overheat_limit - _heat_elapsed)
		if rem_sec <= OVERHEAT_WARN_SEC:
			return "critical"
	if _rem_shock >= 0.78:
		return "critical"
	for f in runtime_frames:
		if not bool(f.get("is_anomaly", false)) and String(f.get("intervention", "NONE")) != "NONE":
			return "critical"

	if _rem_shock >= 0.20:
		return "restless"
	if _overheat_active and _overheat_limit > 0.0 and (_heat_elapsed / _overheat_limit) >= 0.50:
		return "restless"
	if not runtime_frames.is_empty() and _is_frame_unresolved_glitch(runtime_frames[selected_frame_idx]):
		return "restless"
	return "deep"


func _return_to_scrubbing_after_delay() -> void:
	_kill_state_tween()
	_state_tween = create_tween()
	_state_tween.tween_interval(ACTION_SETTLE_SEC)
	_state_tween.tween_callback(func() -> void:
		if not _is_burned:
			_transition_to(State.SCRUBBING)
	)


func _on_play_pressed() -> void:
	if deck_paused or current_state != State.SCRUBBING or runtime_frames.is_empty():
		return
	AudioManager.play_btn_click()
	AudioManager.haptic_light()
	_hide_patch_selector()
	_overheat_active = false
	queue_redraw()

	_kill_state_tween()
	_transition_to(State.PLAYING)
	_set_status_text("STATUS_PLAYING", Color("#E09F3E"))

	_state_tween = create_tween()
	for i in range(runtime_frames.size()):
		var idx := i
		_state_tween.tween_callback(func() -> void:
			selected_frame_idx = idx
			tape_strip.call("select_frame_animated", idx, 0.16)
			cassette_bay.call("advance_reels", 1)
			AudioManager.play_tape_tick()
			if idx < runtime_frames.size() and _is_frame_unresolved_glitch(runtime_frames[idx]):
				AudioManager.play_anomaly_buzz()
				_trigger_panel_shake(1, 0.048, false)
			_sync_oscilloscope_and_time()
		)
		_state_tween.tween_interval(PLAY_STEP_SEC)

	_state_tween.tween_callback(_finish_playback_and_evaluate)


func _finish_playback_and_evaluate() -> void:
	_transition_to(State.RESULT)
	var outcome := _evaluate_case_outcome()
	var res_id := String(outcome.get("result_id", "UNTOUCHED"))
	var is_fail := (res_id == "WRONG_FRAME" or res_id == "UNTOUCHED" or res_id == "OVERHEAT")

	AudioManager.play_result_tone(not is_fail)
	if is_fail:
		AudioManager.haptic_error()
		_trigger_panel_shake(2, 0.056, true)
	else:
		AudioManager.haptic_light()

	var status_key := String(outcome.get("status_key", "STATUS_DONE_FAIL"))
	var status_col := Color(String(outcome.get("status_color", "#FF3B4E")))
	_set_status_text(status_key, status_col)
	_sync_oscilloscope_and_time()
	case_evaluated.emit(outcome)


func _on_coolant_pressed() -> void:
	if deck_paused or current_state != State.SCRUBBING or not _overheat_active or _is_burned:
		return
	if not GameState.consume_coolant():
		AudioManager.play_anomaly_buzz()
		AudioManager.haptic_error()
		_set_status_text("STATUS_COOLANT_EMPTY", Color("#FF3B4E"))
		return
	_heat_elapsed = maxf(0.0, _heat_elapsed - _overheat_limit * 0.40)
	AudioManager.play_btn_click()
	AudioManager.play_sfx("play_ok", 0.0, -4.0, 1.25)
	AudioManager.haptic_light()
	oscilloscope.call("trigger_flash", "PATCH")
	_set_status_text("STATUS_COOLANT_USED", Color("#5AD2F4"))
	SaveManager.save_game()
	_refresh_coolant_button()
	queue_redraw()


func _evaluate_case_outcome() -> Dictionary:
	var outcomes: Dictionary = case_data.get("outcomes", {})
	var avg_score := 0.0
	if not _case_mg_scores.is_empty():
		var total_mg := 0.0
		for s in _case_mg_scores:
			total_mg += s
		avg_score = total_mg / float(_case_mg_scores.size())
	var anomaly_idx := -1
	var wrong_frame_edited := false

	for i in range(runtime_frames.size()):
		var f := runtime_frames[i]
		var is_anom := bool(f.get("is_anomaly", false))
		var interv := String(f.get("intervention", "NONE"))
		if is_anom:
			anomaly_idx = i
		elif interv != "NONE":
			wrong_frame_edited = true

	if wrong_frame_edited:
		var wf: Dictionary = outcomes.get("WRONG_FRAME", {}).duplicate(true)
		wf["result_id"] = "WRONG_FRAME"
		wf["applied_patch_id"] = ""
		wf["minigame_score"] = avg_score
		wf["rem_penalty"] = _rem_penalty_points
		return wf

	if anomaly_idx == -1:
		var ut: Dictionary = outcomes.get("UNTOUCHED", {}).duplicate(true)
		ut["result_id"] = "UNTOUCHED"
		ut["applied_patch_id"] = ""
		ut["minigame_score"] = avg_score
		ut["rem_penalty"] = _rem_penalty_points
		return ut

	var target_frame := runtime_frames[anomaly_idx]
	var action := String(target_frame.get("intervention", "NONE"))
	var patch_id := String(target_frame.get("patch_id", ""))
	var archived := bool(target_frame.get("archived", false))

	var chosen_key := "UNTOUCHED"
	if archived and action == "PATCH" and outcomes.has("COPY_PATCH"):
		chosen_key = "COPY_PATCH"
	elif archived and action == "CUT" and outcomes.has("COPY_CUT"):
		chosen_key = "COPY_CUT"
	elif action == "PATCH" and outcomes.has("PATCH"):
		chosen_key = "PATCH"
	elif action == "CUT" and outcomes.has("CUT"):
		chosen_key = "CUT"
	elif archived and action == "NONE" and outcomes.has("COPY"):
		chosen_key = "COPY"

	var res: Dictionary = outcomes.get(chosen_key, {}).duplicate(true)
	res["result_id"] = chosen_key
	res["applied_patch_id"] = patch_id
	res["minigame_score"] = avg_score
	res["rem_penalty"] = _rem_penalty_points
	return res


func _refresh_all_views() -> void:
	_sync_oscilloscope_and_time()
	if runtime_frames.is_empty():
		return
	var frame := runtime_frames[selected_frame_idx]
	var interv := String(frame.get("intervention", "NONE"))
	var patch_id := String(frame.get("patch_id", ""))
	var is_anom := bool(frame.get("is_anomaly", false))
	var false_anom := bool(frame.get("false_anomaly", false))
	var archived := bool(frame.get("archived", false))

	if _is_burned:
		_set_status_text("STATUS_TAPE_BURNED", Color("#FF3B4E"))
	elif _head_dirty:
		_set_status_text("STATUS_HEAD_DIRTY", Color("#F4C95D"))
	elif not _is_freq_tuned():
		var full_step := tr(FREQ_STEP_FULL_KEYS[freq_step])
		var col := Color("#FF3B4E") if (is_anom or false_anom) else Color("#E09F3E")
		_set_status_raw(GameState.tr_fmt("STATUS_DETUNED", {"step": full_step}), col)
	elif interv == "PATCH":
		var p_name := tr(GameState.get_patch_name_key(patch_id))
		_set_status_raw(GameState.tr_fmt("STATUS_ACTION_PATCH", {"patch": p_name}), Color("#39D98A"))
	elif interv == "CUT":
		_set_status_text("STATUS_ACTION_CUT", Color("#E09F3E"))
	elif is_anom and archived:
		_set_status_text("STATUS_ACTION_COPY", Color("#D4A5FF"))
	elif is_anom:
		_set_status_text("STATUS_ANOMALY_LOOP", Color("#FF3B4E"))
	else:
		_set_status_text("STATUS_STABLE", Color("#39D98A"))


func _sync_oscilloscope_and_time() -> void:
	var freq_str := "%.2f" % _get_current_freq()
	freq_label.text = GameState.tr_fmt("HUD_REM_FREQ", {"freq": freq_str})

	if runtime_frames.is_empty():
		return
	var frame := runtime_frames[selected_frame_idx]
	time_label.text = GameState.tr_fmt("HUD_TIME_POS", {
		"cur": String(frame.get("timecode", "00:00")),
		"total": total_duration_str
	})
	oscilloscope.call(
		"set_signal_state",
		frame,
		_is_freq_tuned(),
		current_state == State.PLAYING
	)


func _set_status_text(key: String, col: Color) -> void:
	_set_status_raw(tr(key), col)


func _set_status_raw(txt: String, col: Color) -> void:
	status_label.text = txt
	status_label.add_theme_color_override("font_color", col)


func _kill_state_tween() -> void:
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	draw_rect(Rect2(0, 0, w, h), Color("#181C24"))
	draw_rect(Rect2(0, 0, w, 2), Color("#475263"))
	draw_rect(Rect2(0, 2, w, 1), Color("#0B1020"))
	for pt in [Vector2i(3, 5), Vector2i(w - 6, 5), Vector2i(3, 83), Vector2i(w - 6, 83)]:
		draw_rect(Rect2(pt.x, pt.y, 3, 3), Color("#475263"))
		draw_rect(Rect2(pt.x + 1, pt.y + 1, 1, 1), Color("#0B1020"))

	if _overheat_limit > 0.0:
		_draw_overheat_bar()


func _draw_overheat_bar() -> void:
	var rx := HEAT_BAR_RECT.position.x
	var ry := HEAT_BAR_RECT.position.y
	var rw := 202 if _overheat_limit > 0.0 else HEAT_BAR_RECT.size.x
	var rh := HEAT_BAR_RECT.size.y

	var ratio := clampf(_heat_elapsed / _overheat_limit, 0.0, 1.0)
	var remaining := maxi(0, ceili(_overheat_limit - _heat_elapsed))
	var urgent := (remaining <= OVERHEAT_WARN_SEC and _overheat_active)
	var blink_on := (fmod(_heat_blink_accum, 0.4) < 0.2)

	var border_col := Color("#475263")
	if _is_burned or (urgent and blink_on):
		border_col = Color("#FF3B4E")
	elif ratio >= 0.60:
		border_col = Color("#E09F3E")

	draw_rect(Rect2(rx, ry, rw, rh), border_col)
	draw_rect(Rect2(rx + 1, ry + 1, rw - 2, rh - 2), Color("#12080B"))

	var inner_w := rw - 2
	var fill_w := roundi(float(inner_w) * ratio)
	if fill_w > 0:
		var fill_col := Color("#E09F3E")
		if _is_burned or ratio >= 0.75:
			fill_col = Color("#FF3B4E")
		elif ratio >= 0.45:
			fill_col = Color("#FF4D4D")
		draw_rect(Rect2(rx + 1, ry + 1, fill_w, rh - 2), fill_col)
		for sx in range(rx + 5, rx + 1 + fill_w, 6):
			draw_rect(Rect2(sx, ry + 1, 1, rh - 2), Color("#1A090D"))

	var font := ThemeDB.get_default_theme().default_font
	var fsize := ThemeDB.get_default_theme().default_font_size
	if font != null:
		var txt := tr("HUD_OVERHEAT_BURNED") if _is_burned else GameState.tr_fmt("HUD_OVERHEAT_BAR", {"sec": str(remaining)})
		var tw := int(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		var tx := rx + int((rw - tw) / 2)
		draw_rect(Rect2(tx - 3, ry + 1, tw + 6, rh - 2), Color(0.06, 0.03, 0.05, 0.78))
		var tcol := Color("#FF3B4E") if _is_burned else Color("#E8ECF2")
		draw_string(font, Vector2(tx, ry + 9), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)
