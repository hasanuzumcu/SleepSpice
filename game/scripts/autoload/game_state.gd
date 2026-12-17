extends Node

signal player_name_changed(new_name: String)
signal black_tape_updated(total_entries: int)
signal patch_inventory_changed()
signal credits_changed(new_credits: int)
signal xp_changed(new_xp: int, rank_level: int)
signal rank_changed(new_rank_level: int)
signal coolant_stock_changed(new_stock: int)
signal upgrades_changed()
signal night_changed(new_night: int)

const DEFAULT_NAME_KEY := "DEFAULT_PLAYER_NAME"
const INITIAL_PATCH_STOCK := 2
const MAX_CONSUMABLE_STOCK := 99

const PATCH_DEFS := [
	{"id": "open_door", "name_key": "PATCH_OPEN_DOOR"},
	{"id": "warm_light", "name_key": "PATCH_WARM_LIGHT"},
	{"id": "silence", "name_key": "PATCH_SILENCE"}
]

const RANK_DEFS := {
	1: {"level": 1, "title_key": "RANK_1_TITLE", "min_xp": 0,   "bonus_pct": 0,  "income_mult": 1.00},
	2: {"level": 2, "title_key": "RANK_2_TITLE", "min_xp": 120, "bonus_pct": 15, "income_mult": 1.15},
	3: {"level": 3, "title_key": "RANK_3_TITLE", "min_xp": 280, "bonus_pct": 30, "income_mult": 1.30},
	4: {"level": 4, "title_key": "RANK_4_TITLE", "min_xp": 500, "bonus_pct": 45, "income_mult": 1.45},
	5: {"level": 5, "title_key": "RANK_5_TITLE", "min_xp": 800, "bonus_pct": 60, "income_mult": 1.60}
}

const SHOP_CONSUMABLES := [
	{"id": "patch_open_door", "kind": "patch", "target": "open_door", "price": 30, "name_key": "PATCH_OPEN_DOOR", "desc_key": "SHOP_DESC_PATCH_OPEN_DOOR"},
	{"id": "patch_warm_light", "kind": "patch", "target": "warm_light", "price": 30, "name_key": "PATCH_WARM_LIGHT", "desc_key": "SHOP_DESC_PATCH_WARM_LIGHT"},
	{"id": "patch_silence", "kind": "patch", "target": "silence", "price": 30, "name_key": "PATCH_SILENCE", "desc_key": "SHOP_DESC_PATCH_SILENCE"},
	{"id": "coolant_spray", "kind": "coolant", "target": "coolant_spray", "price": 45, "name_key": "SHOP_ITEM_COOLANT", "desc_key": "SHOP_DESC_COOLANT"}
]

const SHOP_UPGRADES := [
	{"id": "copper_fan", "price": 110, "name_key": "SHOP_UPG_FAN", "desc_key": "SHOP_DESC_FAN"},
	{"id": "precision_scope", "price": 130, "name_key": "SHOP_UPG_SCOPE", "desc_key": "SHOP_DESC_SCOPE"},
	{"id": "dual_reel_motor", "price": 140, "name_key": "SHOP_UPG_MOTOR", "desc_key": "SHOP_DESC_MOTOR"}
]

const CASE_REWARD_TABLE := {
	"PATCH": {"cr": 30, "xp": 35, "repair": true},
	"COPY_PATCH": {"cr": 35, "xp": 40, "repair": true},
	"CUT": {"cr": 20, "xp": 22, "repair": true},
	"COPY_CUT": {"cr": 24, "xp": 26, "repair": true},
	"COPY": {"cr": 0, "xp": 10, "repair": false},
	"WRONG_FRAME": {"cr": 0, "xp": 5, "repair": false},
	"OVERHEAT": {"cr": 0, "xp": 5, "repair": false},
	"UNTOUCHED": {"cr": 0, "xp": 5, "repair": false}
}

var player_name: String = "":
	set(value):
		player_name = value.strip_edges()
		if player_name.is_empty():
			player_name = tr(DEFAULT_NAME_KEY)
		player_name_changed.emit(player_name)

var black_tape_archive: Array[Dictionary] = []
var patch_inventory: Dictionary = {}
var night_results: Array[Dictionary] = []

var current_night: int = 1
var credits: int = 0
var xp: int = 0
var rank_level: int = 1
var coolant_stock: int = 0
var purchased_upgrades: Array[String] = []
var night_credits_earned: int = 0
var night_xp_earned: int = 0
var night_start_rank_level: int = 1
var night_rank_leveled_up: bool = false


func _ready() -> void:
	if player_name.is_empty():
		player_name = tr(DEFAULT_NAME_KEY)
	reset_patch_inventory()
	begin_night_shift()


func tr_fmt(key: String, params: Dictionary = {}) -> String:
	var text := tr(key)
	var merged := {"player_name": player_name}
	for k in params.keys():
		merged[k] = params[k]
	return text.format(merged)


func reset_patch_inventory() -> void:
	patch_inventory.clear()
	for def in PATCH_DEFS:
		patch_inventory[String(def["id"])] = INITIAL_PATCH_STOCK
	patch_inventory_changed.emit()


func get_patch_stock(patch_id: String) -> int:
	return int(patch_inventory.get(patch_id, 0))


func get_total_patch_stock() -> int:
	var total := 0
	for def in PATCH_DEFS:
		total += get_patch_stock(String(def["id"]))
	return total


func add_patch(patch_id: String, amount: int = 1) -> void:
	if amount <= 0 or not _is_valid_patch_id(patch_id):
		return
	var cur := get_patch_stock(patch_id)
	patch_inventory[patch_id] = mini(MAX_CONSUMABLE_STOCK, cur + amount)
	patch_inventory_changed.emit()


func consume_patch(patch_id: String) -> bool:
	var cur := get_patch_stock(patch_id)
	if cur <= 0:
		return false
	patch_inventory[patch_id] = cur - 1
	patch_inventory_changed.emit()
	return true


func refund_patch(patch_id: String) -> void:
	if patch_id.is_empty() or not patch_inventory.has(patch_id):
		return
	patch_inventory[patch_id] = mini(MAX_CONSUMABLE_STOCK, int(patch_inventory[patch_id]) + 1)
	patch_inventory_changed.emit()


func get_patch_name_key(patch_id: String) -> String:
	for def in PATCH_DEFS:
		if String(def["id"]) == patch_id:
			return String(def["name_key"])
	return "PATCH_OPEN_DOOR"


func get_coolant_stock() -> int:
	return coolant_stock


func add_coolant(amount: int = 1) -> void:
	if amount <= 0:
		return
	coolant_stock = mini(MAX_CONSUMABLE_STOCK, coolant_stock + amount)
	coolant_stock_changed.emit(coolant_stock)


func consume_coolant() -> bool:
	if coolant_stock <= 0:
		return false
	coolant_stock -= 1
	coolant_stock_changed.emit(coolant_stock)
	return true


func has_upgrade(upgrade_id: String) -> bool:
	return purchased_upgrades.has(upgrade_id)


func can_afford(cost: int) -> bool:
	return credits >= cost


func purchase_shop_item(item_id: String) -> bool:
	for item in SHOP_CONSUMABLES:
		if String(item["id"]) == item_id:
			var price := int(item["price"])
			if not can_afford(price):
				return false
			var kind := String(item["kind"])
			var target := String(item["target"])
			if kind == "patch":
				if get_patch_stock(target) >= MAX_CONSUMABLE_STOCK:
					return false
				credits -= price
				credits_changed.emit(credits)
				add_patch(target, 1)
				return true
			if kind == "coolant":
				if coolant_stock >= MAX_CONSUMABLE_STOCK:
					return false
				credits -= price
				credits_changed.emit(credits)
				add_coolant(1)
				return true
			return false

	for upg in SHOP_UPGRADES:
		if String(upg["id"]) == item_id:
			if has_upgrade(item_id):
				return false
			var price := int(upg["price"])
			if not can_afford(price):
				return false
			credits -= price
			purchased_upgrades.append(item_id)
			credits_changed.emit(credits)
			upgrades_changed.emit()
			return true

	return false


func get_rank_level_for_xp(target_xp: int) -> int:
	var best_lvl := 1
	for lvl in range(1, RANK_DEFS.size() + 1):
		var info: Dictionary = RANK_DEFS.get(lvl, {})
		if target_xp >= int(info.get("min_xp", 0)):
			best_lvl = lvl
	return best_lvl


func get_rank_info(level: int = -1) -> Dictionary:
	var target_lvl := rank_level if level <= 0 else clampi(level, 1, RANK_DEFS.size())
	return RANK_DEFS.get(target_lvl, RANK_DEFS[1])


func get_next_rank_info(level: int = -1) -> Dictionary:
	var cur_lvl := rank_level if level <= 0 else clampi(level, 1, RANK_DEFS.size())
	var next_lvl := cur_lvl + 1
	if RANK_DEFS.has(next_lvl):
		return RANK_DEFS[next_lvl]
	return {}


func get_rank_income_multiplier() -> float:
	return float(get_rank_info().get("income_mult", 1.0))


func get_rank_progress_ratio() -> float:
	var cur_info := get_rank_info()
	var next_info := get_next_rank_info()
	if next_info.is_empty():
		return 1.0
	var cur_min := int(cur_info.get("min_xp", 0))
	var next_min := int(next_info.get("min_xp", cur_min + 1))
	var span := maxi(1, next_min - cur_min)
	return clampf(float(xp - cur_min) / float(span), 0.0, 1.0)


func get_xp_to_next_rank() -> int:
	var next_info := get_next_rank_info()
	if next_info.is_empty():
		return 0
	return maxi(0, int(next_info.get("min_xp", 0)) - xp)


func get_night_difficulty_level() -> int:
	return maxi(0, current_night - 1)


func award_case_reward(result_id: String, minigame_score: float = 0.0) -> Dictionary:
	var row: Dictionary = CASE_REWARD_TABLE.get(result_id, CASE_REWARD_TABLE["UNTOUCHED"])
	var base_cr := int(row["cr"])
	var base_xp := int(row["xp"])
	var is_repair := bool(row["repair"])

	var earned_cr := 0
	var earned_xp := base_xp
	if is_repair:
		var clamped_score := clampf(minigame_score, 0.0, 1.0)
		var perf_cr := roundi(clamped_score * 10.0)
		var perf_xp := roundi(clamped_score * 10.0)
		earned_cr = roundi(float(base_cr + perf_cr) * get_rank_income_multiplier())
		earned_xp = base_xp + perf_xp

	credits += earned_cr
	night_credits_earned += earned_cr
	xp += earned_xp
	night_xp_earned += earned_xp

	var prev_rank := rank_level
	rank_level = get_rank_level_for_xp(xp)
	var leveled_up := rank_level > prev_rank
	if leveled_up:
		night_rank_leveled_up = true
		rank_changed.emit(rank_level)

	credits_changed.emit(credits)
	xp_changed.emit(xp, rank_level)

	return {
		"cr": earned_cr,
		"xp": earned_xp,
		"leveled_up": leveled_up,
		"new_rank": rank_level
	}


func has_archived_signal(case_id: String, frame_id: String, night_filter: int = -1) -> bool:
	for entry in black_tape_archive:
		if String(entry.get("case_id", "")) == case_id and String(entry.get("frame_id", "")) == frame_id:
			if night_filter > 0 and int(entry.get("night", 1)) != night_filter:
				continue
			return true
	return false


func archive_anomaly_signal(case_id: String, frame_data: Dictionary) -> bool:
	var frame_id := String(frame_data.get("id", ""))
	if has_archived_signal(case_id, frame_id, current_night):
		return false
	black_tape_archive.append({
		"night": current_night,
		"case_id": case_id,
		"frame_id": frame_id,
		"timecode": String(frame_data.get("timecode", "")),
		"anomaly_type": String(frame_data.get("anomaly_type", ""))
	})
	black_tape_updated.emit(black_tape_archive.size())
	return true


func record_case_result(entry: Dictionary) -> void:
	var cid := String(entry.get("case_id", ""))
	for i in range(night_results.size()):
		if String(night_results[i].get("case_id", "")) == cid:
			night_results[i] = entry.duplicate(true)
			return
	night_results.append(entry.duplicate(true))


func begin_night_shift() -> void:
	night_results.clear()
	night_credits_earned = 0
	night_xp_earned = 0
	night_start_rank_level = rank_level
	night_rank_leveled_up = false


func reset_night_state() -> void:
	begin_night_shift()


func advance_to_next_night() -> void:
	current_night += 1
	night_changed.emit(current_night)
	begin_night_shift()


func reset_full_campaign(keep_player_name: bool = false) -> void:
	current_night = 1
	credits = 0
	xp = 0
	rank_level = 1
	coolant_stock = 0
	purchased_upgrades.clear()
	black_tape_archive.clear()
	reset_patch_inventory()
	begin_night_shift()

	if not keep_player_name:
		player_name = tr(DEFAULT_NAME_KEY)

	night_changed.emit(current_night)
	credits_changed.emit(credits)
	xp_changed.emit(xp, rank_level)
	rank_changed.emit(rank_level)
	coolant_stock_changed.emit(coolant_stock)
	upgrades_changed.emit()
	black_tape_updated.emit(0)


func get_save_dict() -> Dictionary:
	return {
		"player_name": player_name,
		"current_night": current_night,
		"credits": credits,
		"xp": xp,
		"rank_level": rank_level,
		"coolant_stock": coolant_stock,
		"patch_inventory": patch_inventory.duplicate(true),
		"purchased_upgrades": purchased_upgrades.duplicate(),
		"black_tape_archive": black_tape_archive.duplicate(true)
	}


func apply_save_dict(data: Dictionary) -> void:
	var loaded_name := String(data.get("player_name", "")).strip_edges()
	player_name = loaded_name if not loaded_name.is_empty() else tr(DEFAULT_NAME_KEY)

	current_night = maxi(1, int(data.get("current_night", 1)))
	credits = maxi(0, int(data.get("credits", 0)))
	xp = maxi(0, int(data.get("xp", 0)))
	rank_level = get_rank_level_for_xp(xp)
	coolant_stock = clampi(int(data.get("coolant_stock", 0)), 0, MAX_CONSUMABLE_STOCK)

	patch_inventory.clear()
	var raw_inv: Variant = data.get("patch_inventory", {})
	var inv_dict: Dictionary = raw_inv if raw_inv is Dictionary else {}
	for def in PATCH_DEFS:
		var pid := String(def["id"])
		patch_inventory[pid] = clampi(int(inv_dict.get(pid, INITIAL_PATCH_STOCK)), 0, MAX_CONSUMABLE_STOCK)

	purchased_upgrades.clear()
	var raw_upgrades: Variant = data.get("purchased_upgrades", [])
	if raw_upgrades is Array:
		for item in raw_upgrades:
			var uid := String(item)
			if _is_valid_upgrade_id(uid) and not purchased_upgrades.has(uid):
				purchased_upgrades.append(uid)

	black_tape_archive.clear()
	var raw_archive: Variant = data.get("black_tape_archive", [])
	if raw_archive is Array:
		for entry in raw_archive:
			if entry is Dictionary:
				black_tape_archive.append({
					"night": maxi(1, int(entry.get("night", 1))),
					"case_id": String(entry.get("case_id", "")),
					"frame_id": String(entry.get("frame_id", "")),
					"timecode": String(entry.get("timecode", "")),
					"anomaly_type": String(entry.get("anomaly_type", ""))
				})

	begin_night_shift()

	night_changed.emit(current_night)
	credits_changed.emit(credits)
	xp_changed.emit(xp, rank_level)
	rank_changed.emit(rank_level)
	coolant_stock_changed.emit(coolant_stock)
	patch_inventory_changed.emit()
	upgrades_changed.emit()
	black_tape_updated.emit(black_tape_archive.size())


func _is_valid_patch_id(patch_id: String) -> bool:
	for def in PATCH_DEFS:
		if String(def["id"]) == patch_id:
			return true
	return false


func _is_valid_upgrade_id(upgrade_id: String) -> bool:
	for upg in SHOP_UPGRADES:
		if String(upg["id"]) == upgrade_id:
			return true
	return false
