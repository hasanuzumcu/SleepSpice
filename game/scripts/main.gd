extends Control

const DEFAULT_CASE_PATH := "res://data/cases/test_case_01.json"
const BASE_WIDTH := 270
const BASE_HEIGHT := 480

@onready var safe_frame: Control = $SafeFrame
@onready var upper_scene: Control = $SafeFrame/UpperScene
@onready var lower_deck: Control = $SafeFrame/LowerTapeDeck

var active_case: Dictionary = {}


func _ready() -> void:
	get_viewport().size_changed.connect(_center_safe_frame)
	_center_safe_frame()

	lower_deck.connect("case_evaluated", _on_case_evaluated)
	_load_case_from_json(DEFAULT_CASE_PATH)


func _center_safe_frame() -> void:
	var vp_size := get_viewport_rect().size
	var ox := floori((vp_size.x - float(BASE_WIDTH)) * 0.5)
	var oy := floori((vp_size.y - float(BASE_HEIGHT)) * 0.5)
	safe_frame.position = Vector2(ox, oy)
	safe_frame.size = Vector2(BASE_WIDTH, BASE_HEIGHT)


func _load_case_from_json(path: String) -> void:
	if not FileAccess.file_exists(path):
		push_error("Missing case JSON: " + path)
		return
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("Invalid case JSON: " + path)
		return

	active_case = parsed as Dictionary
	var aura_id := String(active_case.get("aura", "midnight_blue"))
	var tape_code := String(active_case.get("tape_code", "03:17"))
	var night_num := int(active_case.get("night", 1))
	var clock_str := String(active_case.get("clock", "02:15"))
	var visitor_key := String(active_case.get("visitor_name_key", ""))
	var intro_key := String(active_case.get("intro_dialogue_key", ""))
	var actor_sprite_path := String(active_case.get("actor_sprite_path", ""))
	var portrait_path := String(active_case.get("portrait_path", ""))

	upper_scene.call("set_header_info", tape_code, night_num, clock_str)
	upper_scene.call("set_visitor_sprites", actor_sprite_path, portrait_path)
	upper_scene.call("set_aura_immediate", aura_id)
	upper_scene.call("set_dialogue", visitor_key, intro_key, "anxious")
	lower_deck.call("load_case", active_case, false)


func _on_case_evaluated(result: Dictionary) -> void:
	var visitor_key := String(active_case.get("visitor_name_key", ""))
	var dlg_key := String(result.get("dialogue_key", active_case.get("intro_dialogue_key", "")))
	var mood := String(result.get("mood", "anxious"))
	var target_aura := String(result.get("aura", ""))

	upper_scene.call("set_dialogue", visitor_key, dlg_key, mood)
	if not target_aura.is_empty():
		upper_scene.call("transition_to_aura", target_aura, 1.5)
