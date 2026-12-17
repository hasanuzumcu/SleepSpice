extends Node

const SAVE_PATH := "user://sleepsplice_save.json"
const SAVE_VERSION := 1


func has_valid_save() -> bool:
	return not _read_valid_save_dict().is_empty()


func get_save_preview() -> Dictionary:
	var data := _read_valid_save_dict()
	if data.is_empty():
		return {}

	var raw_name := String(data.get("player_name", "")).strip_edges()
	var p_name := raw_name if not raw_name.is_empty() else tr(GameState.DEFAULT_NAME_KEY)
	var night_val := maxi(1, int(data.get("current_night", 1)))
	var cr_val := maxi(0, int(data.get("credits", 0)))
	var xp_val := maxi(0, int(data.get("xp", 0)))
	var rank_val := GameState.get_rank_level_for_xp(xp_val)
	var trust_val := clampi(int(data.get("trust", GameState.INITIAL_TRUST)), 0, 100)
	var tier_val: int = clampi(int(data.get("shop_tier", 1)), GameState.MIN_SHOP_TIER, GameState.MAX_SHOP_TIER)

	var archive_cnt := 0
	var raw_archive: Variant = data.get("black_tape_archive", [])
	if raw_archive is Array:
		archive_cnt = raw_archive.size()

	var upgrade_cnt := 0
	var raw_upgrades: Variant = data.get("purchased_upgrades", [])
	if raw_upgrades is Array:
		upgrade_cnt = raw_upgrades.size()
	var raw_street_upgrades: Variant = data.get("street_upgrades", [])
	if raw_street_upgrades is Array:
		upgrade_cnt += (raw_street_upgrades as Array).size()

	return {
		"player_name": p_name,
		"current_night": night_val,
		"credits": cr_val,
		"xp": xp_val,
		"rank_level": rank_val,
		"trust": trust_val,
		"shop_tier": tier_val,
		"archive_count": archive_cnt,
		"upgrade_count": upgrade_cnt
	}


func save_game() -> bool:
	var payload: Dictionary = GameState.get_save_dict()
	payload["version"] = SAVE_VERSION

	var json_text := JSON.stringify(payload, "\t")
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(json_text)
	file.close()
	return true


func load_game() -> bool:
	var data := _read_valid_save_dict()
	if data.is_empty():
		return false
	GameState.apply_save_dict(data)
	return true


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _read_valid_save_dict() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var raw_text := file.get_as_text()
	file.close()

	if raw_text.strip_edges().is_empty():
		return {}

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return {}

	var data := parsed as Dictionary
	if not (data.has("current_night") and data.has("credits") and data.has("xp")):
		return {}

	var night_raw: Variant = data.get("current_night")
	var cr_raw: Variant = data.get("credits")
	var xp_raw: Variant = data.get("xp")
	if not (_is_number(night_raw) and _is_number(cr_raw) and _is_number(xp_raw)):
		return {}

	if data.has("trust") and not _is_number(data.get("trust")):
		return {}
	if data.has("shop_tier") and not _is_number(data.get("shop_tier")):
		return {}
	if data.has("street_upgrades") and not (data.get("street_upgrades") is Array):
		return {}

	if int(night_raw) < 1 or int(cr_raw) < 0 or int(xp_raw) < 0:
		return {}

	return data


func _is_number(val: Variant) -> bool:
	return val is int or val is float
