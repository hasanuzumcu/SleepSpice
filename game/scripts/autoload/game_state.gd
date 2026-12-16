extends Node

signal player_name_changed(new_name: String)
signal black_tape_updated(total_entries: int)
signal patch_inventory_changed()

const DEFAULT_NAME_KEY := "DEFAULT_PLAYER_NAME"
const INITIAL_PATCH_STOCK := 2
const PATCH_DEFS := [
	{"id": "open_door", "name_key": "PATCH_OPEN_DOOR"},
	{"id": "warm_light", "name_key": "PATCH_WARM_LIGHT"},
	{"id": "silence", "name_key": "PATCH_SILENCE"}
]

var player_name: String = "":
	set(value):
		player_name = value.strip_edges()
		if player_name.is_empty():
			player_name = tr(DEFAULT_NAME_KEY)
		player_name_changed.emit(player_name)

var black_tape_archive: Array[Dictionary] = []
var patch_inventory: Dictionary = {}
var night_results: Array[Dictionary] = []


func _ready() -> void:
	if player_name.is_empty():
		player_name = tr(DEFAULT_NAME_KEY)
	reset_patch_inventory()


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
	patch_inventory[patch_id] = mini(INITIAL_PATCH_STOCK, int(patch_inventory[patch_id]) + 1)
	patch_inventory_changed.emit()


func get_patch_name_key(patch_id: String) -> String:
	for def in PATCH_DEFS:
		if String(def["id"]) == patch_id:
			return String(def["name_key"])
	return "PATCH_OPEN_DOOR"


func has_archived_signal(case_id: String, frame_id: String) -> bool:
	for entry in black_tape_archive:
		if entry.get("case_id", "") == case_id and entry.get("frame_id", "") == frame_id:
			return true
	return false


func archive_anomaly_signal(case_id: String, frame_data: Dictionary) -> bool:
	var frame_id := String(frame_data.get("id", ""))
	if has_archived_signal(case_id, frame_id):
		return false
	black_tape_archive.append({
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


func reset_night_state() -> void:
	black_tape_archive.clear()
	black_tape_updated.emit(0)
	night_results.clear()
	reset_patch_inventory()
