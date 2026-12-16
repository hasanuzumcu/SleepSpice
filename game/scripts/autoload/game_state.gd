extends Node

signal player_name_changed(new_name: String)
signal black_tape_updated(total_entries: int)

const DEFAULT_NAME_KEY := "DEFAULT_PLAYER_NAME"

var player_name: String = "":
	set(value):
		player_name = value.strip_edges()
		if player_name.is_empty():
			player_name = tr(DEFAULT_NAME_KEY)
		player_name_changed.emit(player_name)

var black_tape_archive: Array[Dictionary] = []


func _ready() -> void:
	if player_name.is_empty():
		player_name = tr(DEFAULT_NAME_KEY)


func tr_fmt(key: String, params: Dictionary = {}) -> String:
	var text := tr(key)
	var merged := {"player_name": player_name}
	for k in params.keys():
		merged[k] = params[k]
	return text.format(merged)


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
