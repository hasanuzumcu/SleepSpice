extends Control

signal case_evaluated(result: Dictionary)

enum State {
	LOADING_CASE,
	SCRUBBING,
	APPLYING_ACTION,
	PLAYING,
	RESULT
}

const FREQ_PRESETS: Array[float] = [2.40, 3.17, 4.05]
const ACTION_SETTLE_SEC := 0.22
const PLAY_STEP_SEC := 0.44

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

var current_state: State = State.LOADING_CASE
var case_data: Dictionary = {}
var runtime_frames: Array[Dictionary] = []
var selected_frame_idx: int = 0
var freq_index: int = 1
var target_freq: float = 3.17
var total_duration_str: String = "03:00"

var _state_tween: Tween = null


func _ready() -> void:
	_apply_localized_button_captions()
	freq_button.pressed.connect(_on_freq_pressed)
	rewind_button.pressed.connect(_on_rewind_pressed)
	cut_button.pressed.connect(func() -> void: _on_action_requested("CUT"))
	patch_button.pressed.connect(func() -> void: _on_action_requested("PATCH"))
	copy_button.pressed.connect(func() -> void: _on_action_requested("COPY"))
	play_button.pressed.connect(_on_play_pressed)

	tape_strip.connect("frame_selected", _on_strip_frame_selected)
	tape_strip.connect("strip_scrubbed", _on_strip_scrubbed)


func _apply_localized_button_captions() -> void:
	freq_button.text = tr("BTN_FREQ")
	rewind_button.text = tr("BTN_REWIND")
	cut_button.text = tr("ACT_CUT")
	patch_button.text = tr("ACT_PATCH")
	copy_button.text = tr("ACT_COPY")
	play_button.text = tr("ACT_PLAY")


func load_case(data: Dictionary, clear_case_archive: bool = false) -> void:
	_kill_state_tween()
	current_state = State.LOADING_CASE
	case_data = data.duplicate(true)

	var cid := String(case_data.get("case_id", "test_case_01"))
	if clear_case_archive:
		_remove_case_from_black_tape(cid)

	target_freq = float(case_data.get("target_rem_freq", 3.17))
	total_duration_str = String(case_data.get("total_duration", "03:00"))
	freq_index = 1
	for i in range(FREQ_PRESETS.size()):
		if absf(FREQ_PRESETS[i] - target_freq) < 0.05:
			freq_index = i
			break

	runtime_frames.clear()
	var raw_frames: Array = case_data.get("frames", [])
	for i in range(raw_frames.size()):
		var f: Dictionary = (raw_frames[i] as Dictionary).duplicate(true)
		var fid := String(f.get("id", "f_" + str(i)))
		f["intervention"] = "NONE"
		f["archived"] = GameState.has_archived_signal(cid, fid)
		f["seed"] = i + 1
		runtime_frames.append(f)

	selected_frame_idx = clampi(int(case_data.get("initial_frame_index", 0)), 0, max(0, runtime_frames.size() - 1))
	cassette_bay.call("set_tape_label_key", String(case_data.get("tape_label_key", "")))
	tape_strip.call("setup_frames", runtime_frames, selected_frame_idx)

	_transition_to(State.SCRUBBING)
	_refresh_all_views()


func _remove_case_from_black_tape(cid: String) -> void:
	var kept: Array[Dictionary] = []
	var changed := false
	for item in GameState.black_tape_archive:
		if String(item.get("case_id", "")) == cid:
			changed = true
		else:
			kept.append(item)
	if changed:
		GameState.black_tape_archive = kept
		GameState.black_tape_updated.emit(GameState.black_tape_archive.size())


func _transition_to(next_state: State) -> void:
	current_state = next_state
	var can_edit := (current_state == State.SCRUBBING)
	var is_playing := (current_state == State.PLAYING)

	tape_strip.set("interaction_locked", is_playing or current_state == State.APPLYING_ACTION)
	cut_button.disabled = not can_edit
	patch_button.disabled = not can_edit
	copy_button.disabled = not can_edit
	play_button.disabled = not can_edit
	freq_button.disabled = is_playing or current_state == State.APPLYING_ACTION
	rewind_button.disabled = is_playing or current_state == State.APPLYING_ACTION

	if current_state == State.RESULT:
		rewind_button.add_theme_color_override("font_color", Color("#E09F3E"))
	else:
		rewind_button.add_theme_color_override("font_color", Color("#E8ECF2"))


func _is_freq_tuned() -> bool:
	return absf(FREQ_PRESETS[freq_index] - target_freq) < 0.05


func _on_freq_pressed() -> void:
	if current_state != State.SCRUBBING and current_state != State.RESULT:
		return
	freq_index = (freq_index + 1) % FREQ_PRESETS.size()
	cassette_bay.call("advance_reels", 1)
	_refresh_all_views()


func _on_rewind_pressed() -> void:
	if case_data.is_empty():
		return
	load_case(case_data, true)
	var reset_info := {
		"is_reset": true,
		"dialogue_key": String(case_data.get("intro_dialogue_key", "")),
		"aura": String(case_data.get("aura", "midnight_blue")),
		"mood": "anxious"
	}
	case_evaluated.emit(reset_info)


func _on_strip_frame_selected(index: int) -> void:
	selected_frame_idx = clampi(index, 0, max(0, runtime_frames.size() - 1))
	_refresh_all_views()


func _on_strip_scrubbed(step_dir: int) -> void:
	cassette_bay.call("advance_reels", step_dir)


func _on_action_requested(action_id: String) -> void:
	if current_state != State.SCRUBBING or runtime_frames.is_empty():
		return

	var frame := runtime_frames[selected_frame_idx]
	var cid := String(case_data.get("case_id", "test_case_01"))

	if action_id == "COPY":
		# Direct single-tap archive of selected frame's anomaly signal into player's black cassette
		if not bool(frame.get("is_anomaly", false)):
			oscilloscope.call("trigger_flash", "DENY")
			_set_status_text("STATUS_NO_ANOMALY_COPY", Color("#FF3B4E"))
			return

		_transition_to(State.APPLYING_ACTION)
		var newly_added := GameState.archive_anomaly_signal(cid, frame)
		frame["archived"] = true
		runtime_frames[selected_frame_idx] = frame
		cassette_bay.call("trigger_archive_flash")
		cassette_bay.call("advance_reels", 1)
		oscilloscope.call("trigger_flash", "COPY")
		tape_strip.queue_redraw()
		_sync_oscilloscope_and_time()
		var copy_key := "STATUS_ACTION_COPY" if newly_added else "STATUS_ALREADY_COPIED"
		_set_status_text(copy_key, Color("#D4A5FF"))
		_return_to_scrubbing_after_delay()
		return

	# CUT or PATCH intervention
	_transition_to(State.APPLYING_ACTION)
	frame["intervention"] = action_id
	runtime_frames[selected_frame_idx] = frame
	cassette_bay.call("advance_reels", 1)
	oscilloscope.call("trigger_flash", action_id)
	tape_strip.queue_redraw()
	_sync_oscilloscope_and_time()

	if action_id == "CUT":
		_set_status_text("STATUS_ACTION_CUT", Color("#E09F3E"))
	else:
		_set_status_text("STATUS_ACTION_PATCH", Color("#39D98A"))

	_return_to_scrubbing_after_delay()


func _return_to_scrubbing_after_delay() -> void:
	_kill_state_tween()
	_state_tween = create_tween()
	_state_tween.tween_interval(ACTION_SETTLE_SEC)
	_state_tween.tween_callback(func() -> void:
		_transition_to(State.SCRUBBING)
	)


func _on_play_pressed() -> void:
	if current_state != State.SCRUBBING or runtime_frames.is_empty():
		return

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
			_sync_oscilloscope_and_time()
		)
		_state_tween.tween_interval(PLAY_STEP_SEC)

	_state_tween.tween_callback(_finish_playback_and_evaluate)


func _finish_playback_and_evaluate() -> void:
	_transition_to(State.RESULT)
	var outcome := _evaluate_case_outcome()
	var status_key := String(outcome.get("status_key", "STATUS_DONE_FAIL"))
	var status_col := Color(String(outcome.get("status_color", "#FF3B4E")))
	_set_status_text(status_key, status_col)
	_sync_oscilloscope_and_time()
	case_evaluated.emit(outcome)


func _evaluate_case_outcome() -> Dictionary:
	var outcomes: Dictionary = case_data.get("outcomes", {})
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
		return outcomes.get("WRONG_FRAME", {}).duplicate(true)

	if anomaly_idx == -1:
		return outcomes.get("UNTOUCHED", {}).duplicate(true)

	var target_frame := runtime_frames[anomaly_idx]
	var action := String(target_frame.get("intervention", "NONE"))
	var archived := bool(target_frame.get("archived", false))

	if archived and action == "PATCH" and outcomes.has("COPY_PATCH"):
		return outcomes["COPY_PATCH"].duplicate(true)
	if archived and action == "CUT" and outcomes.has("COPY_CUT"):
		return outcomes["COPY_CUT"].duplicate(true)
	if action == "PATCH" and outcomes.has("PATCH"):
		return outcomes["PATCH"].duplicate(true)
	if action == "CUT" and outcomes.has("CUT"):
		return outcomes["CUT"].duplicate(true)
	if archived and action == "NONE" and outcomes.has("COPY"):
		return outcomes["COPY"].duplicate(true)

	return outcomes.get("UNTOUCHED", {}).duplicate(true)


func _refresh_all_views() -> void:
	_sync_oscilloscope_and_time()
	if runtime_frames.is_empty():
		return
	var frame := runtime_frames[selected_frame_idx]
	var interv := String(frame.get("intervention", "NONE"))
	var is_anom := bool(frame.get("is_anomaly", false))
	var archived := bool(frame.get("archived", false))

	if not _is_freq_tuned():
		_set_status_text("STATUS_DETUNED", Color("#E09F3E"))
	elif interv == "PATCH":
		_set_status_text("STATUS_ACTION_PATCH", Color("#39D98A"))
	elif interv == "CUT":
		_set_status_text("STATUS_ACTION_CUT", Color("#E09F3E"))
	elif is_anom and archived:
		_set_status_text("STATUS_ACTION_COPY", Color("#D4A5FF"))
	elif is_anom:
		_set_status_text("STATUS_ANOMALY_LOOP", Color("#FF3B4E"))
	else:
		_set_status_text("STATUS_STABLE", Color("#39D98A"))


func _sync_oscilloscope_and_time() -> void:
	var freq_str := "%.2f" % FREQ_PRESETS[freq_index]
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
	status_label.text = tr(key)
	status_label.add_theme_color_override("font_color", col)


func _kill_state_tween() -> void:
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	# Metallic lower deck chassis background (270x240)
	draw_rect(Rect2(0, 0, w, h), Color("#181C24"))
	draw_rect(Rect2(0, 0, w, 2), Color("#475263"))
	draw_rect(Rect2(0, 2, w, 1), Color("#0B1020"))
	# Corner rivets
	for pt in [Vector2i(3, 5), Vector2i(w - 6, 5), Vector2i(3, 90), Vector2i(w - 6, 90)]:
		draw_rect(Rect2(pt.x, pt.y, 3, 3), Color("#475263"))
		draw_rect(Rect2(pt.x + 1, pt.y + 1, 1, 1), Color("#0B1020"))
