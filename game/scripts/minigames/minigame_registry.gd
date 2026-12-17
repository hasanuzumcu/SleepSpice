class_name MinigameRegistry
extends RefCounted

const SpliceWiresMinigameScript := preload("res://scripts/minigames/splice_wires_minigame.gd")
const PrecisionCutMinigameScript := preload("res://scripts/minigames/precision_cut_minigame.gd")
const WaveSyncMinigameScript := preload("res://scripts/minigames/wave_sync_minigame.gd")
const FREQ_LOCK_POOL: Array[String] = ["wave_sync", "rem_pulse", "voltage_balance", "gear_align"]

var _entries: Dictionary = {}
var _last_bag_id: String = ""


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
	register_minigame(
		"voltage_balance",
		"res://scripts/minigames/voltage_balance_minigame.gd",
		"MG_VOLT_TITLE",
		"MG_VOLT_HINT",
		"#F4C95D",
		{
			"auto_lock_sec": 0.5
		}
	)
	register_minigame(
		"micro_solder",
		"res://scripts/minigames/micro_solder_minigame.gd",
		"MG_SOLDER_TITLE",
		"MG_SOLDER_HINT",
		"#E09F3E",
		{
			"joint_count": 3,
			"max_burns": 2,
			"heat_speed": 0.78
		}
	)
	register_minigame(
		"gear_align",
		"res://scripts/minigames/gear_align_minigame.gd",
		"MG_GEAR_TITLE",
		"MG_GEAR_HINT",
		"#39D98A",
		{
			"scramble_steps": 3
		}
	)
	register_minigame(
		"rem_pulse",
		"res://scripts/minigames/rem_pulse_minigame.gd",
		"MG_REM_TITLE",
		"MG_REM_HINT",
		"#D4A5FF",
		{
			"required_hits": 4,
			"max_misses": 2,
			"scroll_speed": 88.0,
			"window_width": 32.0
		}
	)
	register_minigame(
		"static_patch",
		"res://scripts/minigames/static_patch_minigame.gd",
		"MG_STATIC_TITLE",
		"MG_STATIC_HINT",
		"#FF4D4D",
		{
			"leak_count": 6,
			"growth_rate": 0.34,
			"spawn_interval": 0.78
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
	var has_ant := GameState.has_upgrade("rem_stabilizer")
	match minigame_id:
		"wave_sync":
			var tol := float(merged.get("lock_tolerance", 0.055))
			tol = maxf(0.038, tol - float(mini(diff_lvl, 5)) * 0.0025)
			if GameState.has_upgrade("precision_scope"):
				tol *= 1.25
				merged["hold_seconds"] = 0.55
			if has_ant:
				tol *= 1.15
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
			spd *= (1.0 + float(mini(diff_lvl, 5)) * 0.07)
			var bonus_w := int(merged.get("zone_width_bonus", 0))
			if GameState.has_upgrade("dual_reel_motor"):
				bonus_w += 8
			if has_ant:
				bonus_w += 5
				spd *= 0.92
			merged["cursor_speed"] = spd
			merged["zone_width_bonus"] = bonus_w
		"pressure_seal":
			merged["seal_seconds"] = float(merged.get("seal_seconds", 2.5)) + float(mini(diff_lvl, 4)) * 0.15
			if has_ant:
				merged["zone_min"] = maxf(0.36, float(merged.get("zone_min", 0.46)) - 0.04)
				merged["zone_max"] = minf(0.82, float(merged.get("zone_max", 0.74)) + 0.04)
		"memory_tones":
			if diff_lvl >= 2:
				merged["sequence_length"] = mini(5, int(merged.get("sequence_length", 4)) + 1)
		"head_clean":
			merged["scrub_power"] = maxf(0.030, float(merged.get("scrub_power", 0.042)) - float(mini(diff_lvl, 4)) * 0.002)
		"voltage_balance":
			merged["difficulty_level"] = diff_lvl
		"micro_solder":
			var heat_speed := float(merged.get("heat_speed", 0.78))
			heat_speed *= (1.0 + float(mini(diff_lvl, 4)) * 0.06)
			var zone_max := float(merged.get("zone_max", 0.88))
			zone_max = maxf(0.80, zone_max - float(mini(diff_lvl, 4)) * 0.015)
			if has_ant:
				merged["zone_min"] = maxf(0.48, float(merged.get("zone_min", 0.60)) - 0.06)
				heat_speed *= 0.90
			merged["heat_speed"] = heat_speed
			merged["zone_max"] = zone_max
		"gear_align":
			var scramble := int(merged.get("scramble_steps", 3))
			merged["scramble_steps"] = clampi(scramble + mini(diff_lvl, 3), 3, 6)
		"rem_pulse":
			var scroll_spd := float(merged.get("scroll_speed", 88.0))
			scroll_spd *= (1.0 + float(mini(diff_lvl, 5)) * 0.07)
			var win_w := float(merged.get("window_width", 32.0))
			win_w = maxf(26.0, win_w - float(mini(diff_lvl, 4)) * 1.0)
			if GameState.has_upgrade("precision_scope"):
				win_w *= 1.25
				merged["scope_upgraded"] = true
			if has_ant:
				win_w *= 1.15
			merged["scroll_speed"] = scroll_spd
			merged["window_width"] = win_w
		"static_patch":
			var rate := float(merged.get("growth_rate", 0.34))
			rate *= (1.0 + float(mini(diff_lvl, 5)) * 0.07)
			if GameState.has_upgrade("dual_reel_motor"):
				rate *= 0.80
				merged["motor_upgraded"] = true
			if has_ant:
				rate *= 0.90
			merged["growth_rate"] = rate


func build_dynamic_night_actions(
	case_data: Dictionary,
	night_num: int,
	bag: Array[String],
	rng: RandomNumberGenerator
) -> Dictionary:
	var active_rng := rng
	if active_rng == null:
		active_rng = RandomNumberGenerator.new()
		active_rng.randomize()

	var actions: Dictionary = {}
	var is_overheat := float(case_data.get("overheat_seconds", 0.0)) > 0.0
	var is_head_dirty := bool(case_data.get("head_dirty", false))
	var init_step := int(case_data.get("initial_freq_step", 1))
	var target_step := int(case_data.get("target_freq_step", 1))
	var used_in_case: Array[String] = []

	if is_head_dirty:
		actions["FREQ"] = "head_clean"
		used_in_case.append("head_clean")
	elif init_step != target_step:
		var freq_id := _draw_from_bag(bag, active_rng, FREQ_LOCK_POOL, used_in_case)
		actions["FREQ"] = freq_id
		used_in_case.append(freq_id)

	var patch_two_stage := false
	if is_overheat:
		patch_two_stage = (active_rng.randf() < 0.35)
	else:
		var patch_chance := 0.75 if night_num <= 3 else 0.85
		patch_two_stage = (active_rng.randf() < patch_chance)

	if patch_two_stage:
		var p1 := _draw_from_bag(bag, active_rng, [], used_in_case)
		used_in_case.append(p1)
		var p2 := _draw_from_bag(bag, active_rng, [], used_in_case)
		used_in_case.append(p2)
		actions["PATCH"] = [p1, p2]
	else:
		var p1 := _draw_from_bag(bag, active_rng, [], used_in_case)
		used_in_case.append(p1)
		actions["PATCH"] = p1

	var cut_two_stage := false
	if not is_overheat and night_num >= 4:
		var cut_chance := minf(0.75, 0.45 + float(night_num - 4) * 0.12)
		cut_two_stage = (active_rng.randf() < cut_chance)

	if cut_two_stage:
		var c1 := _draw_from_bag(bag, active_rng, [], used_in_case)
		used_in_case.append(c1)
		var c2 := _draw_from_bag(bag, active_rng, [], used_in_case)
		used_in_case.append(c2)
		actions["CUT"] = [c1, c2]
	else:
		var c1 := _draw_from_bag(bag, active_rng, [], used_in_case)
		used_in_case.append(c1)
		actions["CUT"] = c1

	var copy_two_stage := false
	if not is_overheat and night_num >= 4:
		var copy_chance := minf(0.70, 0.40 + float(night_num - 4) * 0.12)
		copy_two_stage = (active_rng.randf() < copy_chance)

	if copy_two_stage:
		var k1 := _draw_from_bag(bag, active_rng, [], used_in_case)
		used_in_case.append(k1)
		var k2 := _draw_from_bag(bag, active_rng, [], used_in_case)
		used_in_case.append(k2)
		actions["COPY"] = [k1, k2]
	else:
		var k1 := _draw_from_bag(bag, active_rng, [], used_in_case)
		used_in_case.append(k1)
		actions["COPY"] = k1

	return actions


func _refill_and_shuffle_bag(bag: Array[String], rng: RandomNumberGenerator) -> void:
	bag.clear()
	for id_str in get_registered_ids():
		bag.append(id_str)
	for i in range(bag.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := bag[i]
		bag[i] = bag[j]
		bag[j] = tmp
	if bag.size() > 1 and bag[bag.size() - 1] == _last_bag_id:
		var swap_idx := rng.randi_range(0, bag.size() - 2)
		var tmp := bag[bag.size() - 1]
		bag[bag.size() - 1] = bag[swap_idx]
		bag[swap_idx] = tmp


func _draw_from_bag(
	bag: Array[String],
	rng: RandomNumberGenerator,
	allowed_pool: Array[String] = [],
	avoid_ids: Array[String] = []
) -> String:
	if bag.is_empty():
		_refill_and_shuffle_bag(bag, rng)

	for i in range(bag.size() - 1, -1, -1):
		var cand := bag[i]
		if not allowed_pool.is_empty() and not allowed_pool.has(cand):
			continue
		if avoid_ids.has(cand) or cand == _last_bag_id:
			continue
		bag.remove_at(i)
		_last_bag_id = cand
		return cand

	if not allowed_pool.is_empty():
		var pool_cands: Array[String] = []
		for cand in allowed_pool:
			if not avoid_ids.has(cand) and cand != _last_bag_id:
				pool_cands.append(cand)
		if pool_cands.is_empty():
			for cand in allowed_pool:
				if not avoid_ids.has(cand):
					pool_cands.append(cand)
		if pool_cands.is_empty():
			pool_cands = allowed_pool.duplicate()
		var picked := pool_cands[rng.randi_range(0, pool_cands.size() - 1)]
		_last_bag_id = picked
		return picked

	var old_items := bag.duplicate()
	var fresh: Array[String] = []
	_refill_and_shuffle_bag(fresh, rng)
	bag.clear()
	bag.append_array(fresh)
	for old_item in old_items:
		bag.append(old_item)

	for i in range(bag.size() - 1, -1, -1):
		var cand := bag[i]
		if not avoid_ids.has(cand) and cand != _last_bag_id:
			bag.remove_at(i)
			_last_bag_id = cand
			return cand

	var fallback := String(bag.pop_back()) if not bag.is_empty() else "splice_wires"
	_last_bag_id = fallback
	return fallback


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
