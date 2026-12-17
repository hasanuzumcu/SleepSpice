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
signal trust_changed(new_trust: int, delta: int)
signal shop_tier_changed(new_tier: int)
signal street_upgrades_changed()

const DEFAULT_NAME_KEY := "DEFAULT_PLAYER_NAME"
const INITIAL_PATCH_STOCK := 2
const MAX_CONSUMABLE_STOCK := 99
const INITIAL_TRUST := 50
const MIN_TRUST := 0
const MAX_TRUST := 100
const MIN_SHOP_TIER := 1
const MAX_SHOP_TIER := 3

const TRUST_TIERS := [
	{"id": "suspicious", "min": 0, "max": 34, "title_key": "TRUST_TIER_SUSPICIOUS", "bonus_pct": -15, "income_mult": 0.85, "color": "#FF3B4E"},
	{"id": "familiar", "min": 35, "max": 69, "title_key": "TRUST_TIER_FAMILIAR", "bonus_pct": 0, "income_mult": 1.00, "color": "#E09F3E"},
	{"id": "trusted", "min": 70, "max": 89, "title_key": "TRUST_TIER_TRUSTED", "bonus_pct": 15, "income_mult": 1.15, "color": "#39D98A"},
	{"id": "sanctuary", "min": 90, "max": 100, "title_key": "TRUST_TIER_SANCTUARY", "bonus_pct": 30, "income_mult": 1.30, "color": "#F4C95D"}
]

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
	{"id": "copper_fan", "price": 110, "req_trust": 0, "name_key": "SHOP_UPG_FAN", "desc_key": "SHOP_DESC_FAN"},
	{"id": "precision_scope", "price": 130, "req_trust": 0, "name_key": "SHOP_UPG_SCOPE", "desc_key": "SHOP_DESC_SCOPE"},
	{"id": "dual_reel_motor", "price": 140, "req_trust": 0, "name_key": "SHOP_UPG_MOTOR", "desc_key": "SHOP_DESC_MOTOR"},
	{"id": "rem_stabilizer", "price": 160, "req_trust": 60, "name_key": "SHOP_UPG_ANTENNA", "desc_key": "SHOP_DESC_ANTENNA"},
	{"id": "dream_catcher_lamp", "price": 210, "req_trust": 75, "name_key": "SHOP_UPG_LAMP", "desc_key": "SHOP_DESC_LAMP"}
]

const SHOP_TIER_DEFS := {
	1: {"tier": 1, "price": 0, "req_trust": 0, "cases_per_night": 4, "bonus_pct": 0, "income_mult": 1.00, "name_key": "SHOP_TIER_1_NAME", "card_key": "SHOP_TIER_1_NAME", "desc_key": "SHOP_TIER_1_DESC"},
	2: {"tier": 2, "price": 220, "req_trust": 55, "cases_per_night": 5, "bonus_pct": 15, "income_mult": 1.15, "name_key": "SHOP_TIER_2_NAME", "card_key": "SHOP_TIER_2_CARD", "desc_key": "SHOP_TIER_2_DESC"},
	3: {"tier": 3, "price": 380, "req_trust": 75, "cases_per_night": 6, "bonus_pct": 30, "income_mult": 1.30, "name_key": "SHOP_TIER_3_NAME", "card_key": "SHOP_TIER_3_CARD", "desc_key": "SHOP_TIER_3_DESC"}
}

const STREET_UPGRADES := [
	{"id": "neon_sign", "price": 120, "req_trust": 0, "name_key": "STREET_UPG_NEON_NAME", "desc_key": "STREET_UPG_NEON_DESC"},
	{"id": "warm_awning", "price": 150, "req_trust": 0, "name_key": "STREET_UPG_AWNING_NAME", "desc_key": "STREET_UPG_AWNING_DESC"},
	{"id": "roof_rem_antenna", "price": 190, "req_trust": 60, "name_key": "STREET_UPG_REM_NAME", "desc_key": "STREET_UPG_REM_DESC"}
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
var trust: int = INITIAL_TRUST
var night_trust_delta: int = 0
var night_start_trust: int = INITIAL_TRUST
var shop_tier: int = 1
var street_upgrades: Array[String] = []
var night_neon_bonus_earned: int = 0
var _night_bonuses_finalized: bool = false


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
			var req_trust := int(upg.get("req_trust", 0))
			if not meets_trust_requirement(req_trust):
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


func get_trust_tier_info(target_trust: int = -1) -> Dictionary:
	var val := trust if target_trust < 0 else clampi(target_trust, MIN_TRUST, MAX_TRUST)
	for tier in TRUST_TIERS:
		if val >= int(tier["min"]) and val <= int(tier["max"]):
			return tier
	return TRUST_TIERS[1]


func get_trust_income_multiplier(target_trust: int = -1) -> float:
	return float(get_trust_tier_info(target_trust).get("income_mult", 1.0))


func meets_trust_requirement(req_trust: int) -> bool:
	return trust >= req_trust


func is_upgrade_unlocked(upgrade_id: String) -> bool:
	for upg in SHOP_UPGRADES:
		if String(upg["id"]) == upgrade_id:
			return meets_trust_requirement(int(upg.get("req_trust", 0)))
	return false


func get_shop_tier_info(target_tier: int = -1) -> Dictionary:
	var val: int = shop_tier if target_tier < 0 else clampi(target_tier, MIN_SHOP_TIER, MAX_SHOP_TIER)
	var info_var: Variant = SHOP_TIER_DEFS.get(val, SHOP_TIER_DEFS[1])
	return info_var as Dictionary if info_var is Dictionary else SHOP_TIER_DEFS[1]


func get_next_shop_tier_info() -> Dictionary:
	if shop_tier >= MAX_SHOP_TIER:
		return {}
	var next_tier: int = shop_tier + 1
	if SHOP_TIER_DEFS.has(next_tier):
		var info_var: Variant = SHOP_TIER_DEFS[next_tier]
		return info_var as Dictionary if info_var is Dictionary else {}
	return {}


func get_cases_per_night(target_tier: int = -1) -> int:
	var info: Dictionary = get_shop_tier_info(target_tier)
	return int(info.get("cases_per_night", 4))


func get_shop_tier_bonus_pct(target_tier: int = -1) -> int:
	var info: Dictionary = get_shop_tier_info(target_tier)
	return int(info.get("bonus_pct", 0))


func get_shop_tier_income_multiplier(target_tier: int = -1) -> float:
	var info: Dictionary = get_shop_tier_info(target_tier)
	return float(info.get("income_mult", 1.0))


func has_street_upgrade(upgrade_id: String) -> bool:
	return street_upgrades.has(upgrade_id)


func purchase_next_shop_tier() -> bool:
	if shop_tier >= MAX_SHOP_TIER:
		return false
	var next_info: Dictionary = get_next_shop_tier_info()
	if next_info.is_empty():
		return false
	var req_trust: int = int(next_info.get("req_trust", 0))
	if not meets_trust_requirement(req_trust):
		return false
	var price: int = int(next_info.get("price", 0))
	if not can_afford(price):
		return false
	credits -= price
	shop_tier = clampi(shop_tier + 1, MIN_SHOP_TIER, MAX_SHOP_TIER)
	credits_changed.emit(credits)
	shop_tier_changed.emit(shop_tier)
	upgrades_changed.emit()
	return true


func purchase_street_upgrade(upgrade_id: String) -> bool:
	for upg_var in STREET_UPGRADES:
		var upg: Dictionary = upg_var as Dictionary
		if String(upg.get("id", "")) == upgrade_id:
			if has_street_upgrade(upgrade_id):
				return false
			var req_trust: int = int(upg.get("req_trust", 0))
			if not meets_trust_requirement(req_trust):
				return false
			var price: int = int(upg.get("price", 0))
			if not can_afford(price):
				return false
			credits -= price
			street_upgrades.append(upgrade_id)
			credits_changed.emit(credits)
			street_upgrades_changed.emit()
			upgrades_changed.emit()
			return true
	return false


func debug_grant_street_test_boost(add_cr: int = 250, add_trust: int = 20) -> void:
	if add_cr > 0:
		credits += add_cr
		credits_changed.emit(credits)
	if add_trust != 0:
		var prev_trust: int = trust
		trust = clampi(trust + add_trust, MIN_TRUST, MAX_TRUST)
		var delta: int = trust - prev_trust
		night_trust_delta = trust - night_start_trust
		trust_changed.emit(trust, delta)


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


func award_case_reward(result_id: String, minigame_score: float = 0.0, rem_penalty: float = 0.0, is_deep_dream: bool = false) -> Dictionary:
	var row: Dictionary = CASE_REWARD_TABLE.get(result_id, CASE_REWARD_TABLE["UNTOUCHED"])
	var base_cr := int(row["cr"])
	var base_xp := int(row["xp"])
	var is_repair := bool(row["repair"])

	var clamped_score := clampf(minigame_score, 0.0, 1.0)
	var earned_cr := 0
	var earned_xp := base_xp
	if is_repair:
		var perf_cr := roundi(clamped_score * 10.0)
		var perf_xp := roundi(clamped_score * 10.0)
		var income_mult := get_rank_income_multiplier() * get_trust_income_multiplier() * get_shop_tier_income_multiplier()
		if has_upgrade("dream_catcher_lamp") and (result_id == "PATCH" or result_id == "COPY_PATCH"):
			income_mult *= 1.15
		if is_deep_dream:
			income_mult *= 1.25
		earned_cr = maxi(1, roundi(float(base_cr + perf_cr) * income_mult))
		earned_xp = base_xp + perf_xp

	var raw_trust_delta := _compute_trust_delta(result_id, clamped_score, rem_penalty)
	var prev_trust := trust
	trust = clampi(trust + raw_trust_delta, MIN_TRUST, MAX_TRUST)
	var applied_trust_delta := trust - prev_trust
	night_trust_delta = trust - night_start_trust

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
	trust_changed.emit(trust, applied_trust_delta)

	return {
		"cr": earned_cr,
		"xp": earned_xp,
		"trust_delta": applied_trust_delta,
		"trust": trust,
		"leveled_up": leveled_up,
		"new_rank": rank_level
	}


func _compute_trust_delta(result_id: String, clamped_score: float, rem_penalty: float) -> int:
	var lamp_bonus := 2 if has_upgrade("dream_catcher_lamp") else 0
	var rem_ant_bonus: int = 1 if has_street_upgrade("roof_rem_antenna") else 0
	match result_id:
		"PATCH", "COPY_PATCH":
			var base := 6
			if rem_penalty <= 0.01 and clamped_score >= 0.85:
				base = 8
			elif rem_penalty <= 0.50 and clamped_score >= 0.65:
				base = 7
			elif rem_penalty >= 2.0:
				base = maxi(4, 6 - floori(rem_penalty * 0.5))
			return base + lamp_bonus + rem_ant_bonus
		"CUT", "COPY_CUT":
			return (1 if rem_penalty >= 2.5 else 2) + rem_ant_bonus
		"COPY":
			return -5
		"UNTOUCHED":
			var pen := (1 if rem_penalty >= 1.0 else 0) + (1 if rem_penalty >= 2.5 else 0)
			return clampi(-8 - pen, -12, -8)
		"WRONG_FRAME":
			var pen_wf := (1 if rem_penalty >= 1.5 else 0) + (1 if rem_penalty >= 3.0 else 0)
			return clampi(-10 - pen_wf, -12, -8)
		"OVERHEAT":
			return -12
		_:
			return -8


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


func finalize_night_bonuses() -> int:
	if _night_bonuses_finalized:
		return 0
	_night_bonuses_finalized = true
	if not has_street_upgrade("neon_sign"):
		return 0
	var clean_sum: int = 0
	for entry in night_results:
		var res_id: String = String(entry.get("result_id", ""))
		if res_id == "PATCH" or res_id == "COPY_PATCH":
			clean_sum += int(entry.get("earned_cr", 0))
	if clean_sum <= 0:
		return 0
	var bonus: int = maxi(1, roundi(float(clean_sum) * 0.10))
	credits += bonus
	night_credits_earned += bonus
	night_neon_bonus_earned = bonus
	credits_changed.emit(credits)
	return bonus


func begin_night_shift() -> void:
	night_results.clear()
	night_credits_earned = 0
	night_xp_earned = 0
	night_neon_bonus_earned = 0
	_night_bonuses_finalized = false
	night_start_rank_level = rank_level
	night_rank_leveled_up = false
	night_start_trust = trust
	night_trust_delta = 0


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
	trust = INITIAL_TRUST
	shop_tier = 1
	coolant_stock = 0
	purchased_upgrades.clear()
	street_upgrades.clear()
	black_tape_archive.clear()
	reset_patch_inventory()
	begin_night_shift()

	if not keep_player_name:
		player_name = tr(DEFAULT_NAME_KEY)

	night_changed.emit(current_night)
	credits_changed.emit(credits)
	xp_changed.emit(xp, rank_level)
	rank_changed.emit(rank_level)
	trust_changed.emit(trust, 0)
	shop_tier_changed.emit(shop_tier)
	coolant_stock_changed.emit(coolant_stock)
	street_upgrades_changed.emit()
	upgrades_changed.emit()
	black_tape_updated.emit(0)


func get_save_dict() -> Dictionary:
	return {
		"player_name": player_name,
		"current_night": current_night,
		"credits": credits,
		"xp": xp,
		"rank_level": rank_level,
		"trust": trust,
		"shop_tier": shop_tier,
		"coolant_stock": coolant_stock,
		"patch_inventory": patch_inventory.duplicate(true),
		"purchased_upgrades": purchased_upgrades.duplicate(),
		"street_upgrades": street_upgrades.duplicate(),
		"black_tape_archive": black_tape_archive.duplicate(true)
	}


func apply_save_dict(data: Dictionary) -> void:
	var loaded_name := String(data.get("player_name", "")).strip_edges()
	player_name = loaded_name if not loaded_name.is_empty() else tr(DEFAULT_NAME_KEY)

	current_night = maxi(1, int(data.get("current_night", 1)))
	credits = maxi(0, int(data.get("credits", 0)))
	xp = maxi(0, int(data.get("xp", 0)))
	rank_level = get_rank_level_for_xp(xp)
	trust = clampi(int(data.get("trust", INITIAL_TRUST)), MIN_TRUST, MAX_TRUST)
	shop_tier = clampi(int(data.get("shop_tier", 1)), MIN_SHOP_TIER, MAX_SHOP_TIER)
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

	street_upgrades.clear()
	var raw_street_upgrades: Variant = data.get("street_upgrades", [])
	if raw_street_upgrades is Array:
		for item_var in raw_street_upgrades:
			var suid: String = String(item_var)
			if _is_valid_street_upgrade_id(suid) and not street_upgrades.has(suid):
				street_upgrades.append(suid)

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
	trust_changed.emit(trust, 0)
	shop_tier_changed.emit(shop_tier)
	coolant_stock_changed.emit(coolant_stock)
	patch_inventory_changed.emit()
	street_upgrades_changed.emit()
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


func _is_valid_street_upgrade_id(upgrade_id: String) -> bool:
	for upg_var in STREET_UPGRADES:
		var upg: Dictionary = upg_var as Dictionary
		if String(upg.get("id", "")) == upgrade_id:
			return true
	return false
