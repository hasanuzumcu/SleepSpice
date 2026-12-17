class_name MinigameRegistry
extends RefCounted

const SpliceWiresMinigameScript := preload("res://scripts/minigames/splice_wires_minigame.gd")
const PrecisionCutMinigameScript := preload("res://scripts/minigames/precision_cut_minigame.gd")
const WaveSyncMinigameScript := preload("res://scripts/minigames/wave_sync_minigame.gd")

var _entries: Dictionary = {}


func _init() -> void:
	_register_builtin_minigames()


func _register_builtin_minigames() -> void:
	register_minigame(
		"splice_wires",
		SpliceWiresMinigameScript,
		"MG_SPLICE_TITLE",
		"MG_SPLICE_HINT",
		"#39D98A"
	)
	register_minigame(
		"precision_cut",
		PrecisionCutMinigameScript,
		"MG_CUT_TITLE",
		"MG_CUT_HINT",
		"#FF3B4E",
		{
			"required_cuts": 2,
			"max_errors": 2,
			"cursor_speed": 124.0
		}
	)
	register_minigame(
		"wave_sync",
		WaveSyncMinigameScript,
		"MG_WAVE_TITLE",
		"MG_WAVE_HINT",
		"#D4A5FF",
		{
			"hold_seconds": 0.8
		}
	)
	register_minigame(
		"pencil_rewind",
		"res://scripts/minigames/pencil_rewind_minigame.gd",
		"MG_REWIND_TITLE",
		"MG_REWIND_HINT",
		"#E09F3E",
		{
			"target_turns": 3.0
		}
	)
	register_minigame(
		"head_clean",
		"res://scripts/minigames/head_clean_minigame.gd",
		"MG_CLEAN_TITLE",
		"MG_CLEAN_HINT",
		"#F4C95D",
		{
			"scrub_radius": 20.0
		}
	)
	register_minigame(
		"memory_tones",
		"res://scripts/minigames/memory_tones_minigame.gd",
		"MG_TONES_TITLE",
		"MG_TONES_HINT",
		"#D4A5FF",
		{
			"sequence_length": 4,
			"max_mistakes": 2
		}
	)
	register_minigame(
		"pressure_seal",
		"res://scripts/minigames/pressure_seal_minigame.gd",
		"MG_SEAL_TITLE",
		"MG_SEAL_HINT",
		"#39D98A",
		{
			"seal_seconds": 2.5
		}
	)


func register_minigame(
	minigame_id: String,
	script_or_path: Variant,
	title_key: String,
	hint_key: String = "",
	accent_hex: String = "#E09F3E",
	default_config: Dictionary = {}
) -> void:
	var clean_id := minigame_id.strip_edges()
	if clean_id.is_empty():
		push_warning("MinigameRegistry: Empty minigame_id ignored.")
		return
	_entries[clean_id] = {
		"id": clean_id,
		"script": script_or_path,
		"title_key": title_key,
		"hint_key": hint_key,
		"accent_color": accent_hex,
		"defaults": default_config.duplicate(true)
	}


func unregister_minigame(minigame_id: String) -> void:
	_entries.erase(minigame_id)


func has_minigame(minigame_id: String) -> bool:
	return _entries.has(minigame_id)


func get_registered_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in _entries.keys():
		ids.append(String(k))
	return ids


func get_metadata(minigame_id: String) -> Dictionary:
	if not _entries.has(minigame_id):
		return {}
	return (_entries[minigame_id] as Dictionary).duplicate(true)


func create_minigame(minigame_id: String, runtime_config: Dictionary = {}) -> Control:
	if not _entries.has(minigame_id):
		push_error("MinigameRegistry: Unregistered minigame_id: " + minigame_id)
		return null

	var entry: Dictionary = _entries[minigame_id]
	var script_ref: Variant = entry.get("script", null)
	var script_res: Script = null
	if script_ref is Script:
		script_res = script_ref
	elif script_ref is String and ResourceLoader.exists(String(script_ref)):
		var loaded := ResourceLoader.load(String(script_ref))
		if loaded is Script:
			script_res = loaded

	if script_res == null:
		push_error("MinigameRegistry: Invalid script for minigame_id: " + minigame_id)
		return null

	var instance: Variant = script_res.new()
	if not (instance is Control):
		push_error("MinigameRegistry: Minigame must extend Control/BaseMinigame: " + minigame_id)
		return null

	var merged: Dictionary = (entry.get("defaults", {}) as Dictionary).duplicate(true)
	for k in runtime_config.keys():
		merged[k] = runtime_config[k]
	_apply_progression_modifiers(minigame_id, merged)

	var ctrl := instance as Control
	if ctrl.has_method("setup_minigame"):
		ctrl.call("setup_minigame", minigame_id, merged)
	return ctrl


func _apply_progression_modifiers(minigame_id: String, merged: Dictionary) -> void:
	if GameState == null:
		return
	var diff_lvl: int = GameState.get_night_difficulty_level()
	match minigame_id:
		"wave_sync":
			var tol := float(merged.get("lock_tolerance", 0.055))
			tol = maxf(0.038, tol - float(mini(diff_lvl, 5)) * 0.0025)
			if GameState.has_upgrade("precision_scope"):
				tol *= 1.25
				merged["hold_seconds"] = 0.55
			merged["lock_tolerance"] = tol
		"pencil_rewind":
			var turns := float(merged.get("target_turns", 3.0))
			merged["target_turns"] = turns + float(mini(diff_lvl, 4)) * 0.25
			var speed_mult := float(merged.get("wind_speed_mult", 1.0))
			if GameState.has_upgrade("dual_reel_motor"):
				speed_mult *= 1.30
			merged["wind_speed_mult"] = speed_mult
		"precision_cut":
			var spd := float(merged.get("cursor_speed", 124.0))
			merged["cursor_speed"] = spd * (1.0 + float(mini(diff_lvl, 5)) * 0.07)
			var bonus_w := int(merged.get("zone_width_bonus", 0))
			if GameState.has_upgrade("dual_reel_motor"):
				bonus_w += 8
			merged["zone_width_bonus"] = bonus_w
		"pressure_seal":
			merged["seal_seconds"] = float(merged.get("seal_seconds", 2.5)) + float(mini(diff_lvl, 4)) * 0.15
		"memory_tones":
			if diff_lvl >= 2:
				merged["sequence_length"] = mini(5, int(merged.get("sequence_length", 4)) + 1)
		"head_clean":
			merged["scrub_power"] = maxf(0.030, float(merged.get("scrub_power", 0.042)) - float(mini(diff_lvl, 4)) * 0.002)


func resolve_for_action(action_id: String, case_data: Dictionary, frame_data: Dictionary = {}) -> Dictionary:
	var stages := resolve_chain_for_action(action_id, case_data, frame_data)
	if stages.is_empty():
		return {}
	return {
		"minigame_id": stages[0]["minigame_id"],
		"config": stages[0]["config"],
		"stages": stages
	}


func resolve_chain_for_action(action_id: String, case_data: Dictionary, frame_data: Dictionary = {}) -> Array[Dictionary]:
	var raw_spec: Variant = _lookup_action_spec(action_id, frame_data)
	if raw_spec == null:
		raw_spec = _lookup_action_spec(action_id, case_data)
	if raw_spec == null:
		return []

	var stages: Array[Dictionary] = []
	if raw_spec is Array:
		for item in (raw_spec as Array):
			var parsed := _parse_single_spec(item)
			if parsed.is_empty():
				push_warning("MinigameRegistry: Invalid chain stage ignored for action: " + action_id)
			else:
				stages.append(parsed)
	else:
		var single := _parse_single_spec(raw_spec)
		if not single.is_empty():
			stages.append(single)
	return stages


func _parse_single_spec(raw_item: Variant) -> Dictionary:
	var mg_id := ""
	var extra_cfg: Dictionary = {}

	if raw_item is String:
		mg_id = String(raw_item).strip_edges()
	elif raw_item is Dictionary:
		var spec_dict := raw_item as Dictionary
		mg_id = String(spec_dict.get("minigame_id", "")).strip_edges()
		for k in spec_dict.keys():
			if String(k) != "minigame_id":
				extra_cfg[k] = spec_dict[k]
	else:
		return {}

	if mg_id.is_empty() or mg_id == "none":
		return {}
	if not has_minigame(mg_id):
		push_warning("MinigameRegistry: Unknown minigame_id in JSON: " + mg_id)
		return {}

	return {
		"minigame_id": mg_id,
		"config": extra_cfg
	}


func _lookup_action_spec(action_id: String, source: Dictionary) -> Variant:
	if source.is_empty():
		return null
	if source.has("action_minigames") and source["action_minigames"] is Dictionary:
		var table: Dictionary = source["action_minigames"]
		if table.has(action_id):
			return table[action_id]
	if source.has("minigames") and source["minigames"] is Dictionary:
		var alt_table: Dictionary = source["minigames"]
		if alt_table.has(action_id):
			return alt_table[action_id]
	var flat_key := action_id.to_lower() + "_minigame_id"
	if source.has(flat_key):
		return source[flat_key]
	return null
