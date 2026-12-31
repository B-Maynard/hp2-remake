extends Node

## Single authoritative session owner for the remake.
## Wraps the Rust `RemakeCoreBridge` GDExtension node, manages scene transitions,
## settings persistence, and emits UI signals for HUD/notifications.

signal visit_changed(visit_id: String)
signal save_succeeded(slot: int, visit_id: String)
signal save_failed(error: String)
signal settings_changed(settings: Dictionary)
signal hud_state_changed()

const VISITS_PATH := "res://content/visits.json"
const TEXT_LOCALES := ["", "en", "fr"]
const LANGUAGE_NAMES := {"en": "English", "fr": "Français"}
const CONTENT_DIR := "res://content/"

var bridge: Node = null
var visits_catalog: Dictionary = {}
var ui_catalog: Dictionary = {}
var dialogue_catalog: Dictionary = {}
var _dialogue_language := "en"
var settings: Dictionary = {}
var is_transitioning: bool = false
var pending_restore_transform: bool = false
var event_log: Array[String] = []


func _ready() -> void:
	_init_rust_bridge()
	visit_changed.connect(LocalAudio.change_visit)
	_load_content_tables()
	_apply_audio_settings()


func _load_content_tables() -> void:
	if FileAccess.file_exists(VISITS_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(VISITS_PATH))
		if parsed is Dictionary and parsed.has("visits"):
			visits_catalog = parsed["visits"]
	_load_text()


func _load_text() -> void:
	var locale := str(settings.get("text_locale", ""))
	if locale.is_empty() or locale not in TEXT_LOCALES:
		locale = TranslationServer.get_locale()
	_dialogue_language = locale.get_slice("_", 0)
	if _dialogue_language not in ["en", "fr", "es"]:
		_dialogue_language = "en"
	dialogue_catalog = _load_catalog("dialogue", locale)
	ui_catalog = _load_catalog("ui", locale)


func _load_catalog(kind: String, locale: String) -> Dictionary:
	var catalog := {}
	var language := locale.get_slice("_", 0)
	var layers := ["en"]
	if language != "en":
		layers.append(language)
	if locale != language:
		layers.append(locale)
	for layer in layers:
		var path := CONTENT_DIR + "%s_%s.json" % [kind, layer]
		if not FileAccess.file_exists(path) and layer != "en":
			continue
		var table = JSON.parse_string(FileAccess.get_file_as_string(path))
		if table is Dictionary:
			catalog.merge(table, true)
		else:
			push_error("Invalid localization table " + path)
	return catalog


func ui(key: String) -> String:
	return str(ui_catalog.get(key, key))


func ui_value(group: String, value: String) -> String:
	return str(ui_catalog.get(group + "." + value, value))


func _init_rust_bridge() -> void:
	if ClassDB.class_exists("RemakeCoreBridge"):
		bridge = ClassDB.instantiate("RemakeCoreBridge")
		bridge.name = "RemakeCoreBridge"
		add_child(bridge)
	else:
		push_error("RemakeCoreBridge GDExtension class is not loaded.")
		return

	var env_save_dir := OS.get_environment("HP2_REMAKE_SAVE_DIR")
	if env_save_dir != "":
		bridge.configure_save_dir(env_save_dir)
	else:
		var user_saves := ProjectSettings.globalize_path("user://remake_saves")
		bridge.configure_save_dir(user_saves)

	settings = _parse_json_dict(bridge.get_settings_json())


func record_event(tag: String) -> void:
	event_log.append(tag)


func get_slot_summaries() -> Array:
	if bridge == null:
		return []
	var parsed = JSON.parse_string(bridge.get_slot_summaries_json())
	return parsed if parsed is Array else []


func is_slot_occupied(slot: int) -> bool:
	if bridge == null:
		return false
	return bridge.is_slot_occupied(slot)


func get_active_slot() -> int:
	if bridge == null:
		return -1
	return bridge.get_active_slot()


func get_current_visit() -> String:
	if bridge == null:
		return "Startup"
	return bridge.get_current_visit()


func get_dialogue_beats(key: String) -> Array:
	var local_beats := LocalAudio.opening_beats(key, _dialogue_language)
	if not local_beats.is_empty():
		return local_beats
	var beats = dialogue_catalog.get(key, [])
	return beats if beats is Array else []


func start_new_game(slot: int) -> bool:
	if bridge == null:
		return false
	if not bridge.start_new_game(slot):
		return false
	pending_restore_transform = false
	record_event("new_game:slot_%d" % slot)
	hud_state_changed.emit()
	return transition_to_visit("PrivetDr")


# Only display catalog text. The bridge's diagnostic may contain a local path.
func save_error_message(result: Dictionary) -> String:
	var key := "save.error." + str(result.get("error_code", "unknown"))
	return str(ui_catalog.get(key, ui("save.error.unknown")))


func load_slot(slot: int) -> Dictionary:
	if bridge == null:
		return {"ok": false, "error": "bridge unavailable", "error_code": "unavailable"}
	var result := _parse_json_dict(bridge.load_slot_json(slot))
	if not result.get("ok", false):
		return result
	var target_visit := str(result.get("visit", "Adv1Willow"))
	pending_restore_transform = true
	record_event("load_slot:slot_%d:%s" % [slot, target_visit])
	hud_state_changed.emit()
	transition_to_visit(target_visit)
	return result


func save_game(visit_id: String, player_pos: Vector3, player_yaw: float) -> Dictionary:
	if bridge == null:
		var err := {"ok": false, "error": "bridge unavailable", "error_code": "unavailable"}
		save_failed.emit(save_error_message(err))
		return err
	var res := _parse_json_dict(bridge.save_current_game_json(visit_id, player_pos, player_yaw))
	if res.get("ok", false):
		var slot_num := int(res.get("slot", -1))
		record_event("save_ok:slot_%d:%s" % [slot_num, visit_id])
		save_succeeded.emit(slot_num, visit_id)
	else:
		record_event("save_failed:%s" % res.get("error_code", "unknown"))
		save_failed.emit(save_error_message(res))
	return res


func transition_to_visit(visit_id: String) -> bool:
	if bridge == null:
		return false
	if not visits_catalog.has(visit_id):
		push_error("Unknown visit ID: %s" % visit_id)
		return false
	if not bridge.begin_transition(visit_id):
		return false

	is_transitioning = true
	var scene_path := str(visits_catalog[visit_id].get("scene", ""))
	record_event("transition_begin:%s" % visit_id)

	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		is_transitioning = false
		bridge.complete_transition(get_current_visit())
		push_error("Failed to load scene %s (err=%d)" % [scene_path, err])
		return false

	bridge.complete_transition(visit_id)
	is_transitioning = false
	record_event("transition_complete:%s" % visit_id)
	visit_changed.emit(visit_id)
	hud_state_changed.emit()
	return true


func return_to_title() -> bool:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pending_restore_transform = false
	return transition_to_visit("Startup")


func set_flag_once(flag: String) -> bool:
	if bridge == null:
		return false
	var first_time: bool = bridge.set_flag_once(flag)
	if first_time:
		record_event("flag_set:%s" % flag)
		hud_state_changed.emit()
	return first_time


func has_flag(flag: String) -> bool:
	if bridge == null:
		return false
	return bridge.has_flag(flag)


func collect_unique_item(item_id: String, bean_delta: int) -> bool:
	if bridge == null:
		return false
	var collected: bool = bridge.collect_unique_item(item_id, bean_delta)
	if collected:
		record_event("collected:%s:+%d" % [item_id, bean_delta])
		hud_state_changed.emit()
	return collected


func has_collected(item_id: String) -> bool:
	if bridge == null:
		return false
	return bridge.has_collected(item_id)


func get_beans() -> int:
	return bridge.get_beans() if bridge != null else 0


func get_health() -> int:
	return bridge.get_health() if bridge != null else 100


func get_max_health() -> int:
	return bridge.get_max_health() if bridge != null else 100


func get_equipped_spell() -> String:
	return bridge.get_equipped_spell() if bridge != null else "Flipendo"


func cycle_spell() -> String:
	if bridge == null:
		return "Flipendo"
	var name_str: String = bridge.cycle_spell()
	hud_state_changed.emit()
	return name_str


func update_settings(patch: Dictionary) -> bool:
	if bridge == null:
		return false
	var next := settings.merged(patch, true)
	var ok: bool = bridge.save_settings_json(JSON.stringify(next))
	if ok:
		settings = next
		if patch.has("text_locale"):
			_load_text()
		_apply_audio_settings()
		settings_changed.emit(settings)
	return ok


func _apply_audio_settings() -> void:
	var master := clampf(float(settings.get("master_volume", 0.85)), 0.0, 1.0)
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(master, 0.0001)))


func _parse_json_dict(raw: String) -> Dictionary:
	var parsed = JSON.parse_string(raw)
	return parsed if parsed is Dictionary else {}
