extends Node3D

## M4 Final Boss Encounter: `BasiliskBoss` (Chamber of Secrets)
## 3-phase Basilisk encounter with Sword of Gryffindor counter window, phase-boundary retry,
## and single victory transition setting `campaign_completed` into `GreatHall_G` Ending Ceremony.

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud

var boss_state: Dictionary = {}
var _weakpoint_mat: StandardMaterial3D = null
var _banner_label: Label = null


func _ready() -> void:
	RoomKit.build_walled_hall(self, 28.0, 36.0, 8.0, Color(0.14, 0.19, 0.18), Color(0.18, 0.24, 0.22))
	# Slytherin statue backdrop & primitive Basilisk serpent head.
	RoomKit.add_box(self, "SalazarStatue", Vector3(0, 4.0, -14.5), Vector3(7.0, 8.0, 3.0), MaterialFactory.make_solid(Color(0.24, 0.28, 0.26), 0.85))
	RoomKit.add_box(self, "BasiliskBody", Vector3(0, 2.2, -7.5), Vector3(2.4, 2.4, 8.0), MaterialFactory.make_solid(Color(0.16, 0.42, 0.22), 0.55), false)
	_weakpoint_mat = MaterialFactory.make_solid(Color(0.92, 0.22, 0.22), 0.25, 0.2, Color(0.95, 0.22, 0.22), 1.2)
	RoomKit.add_box(self, "BasiliskWeakpoint", Vector3(0, 2.4, -3.2), Vector3(1.4, 1.2, 1.0), _weakpoint_mat, false)

	player.activate_camera()
	player.cast_resolved.connect(func(_r: Dictionary): strike_weakpoint(25))

	if SessionManager.bridge != null:
		SessionManager.bridge.start_boss_encounter("basilisk_boss", "basilisk_defeated", 3, 25)
		boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(0.0))

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -250.0
	panel.offset_right = 250.0
	panel.offset_top = 18.0
	panel.offset_bottom = 58.0
	hud.add_child(panel)
	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_banner_label)
	_sync_visuals()


func step_boss_time(dt: float) -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	SessionManager.bridge.tick_player_combat(dt)
	boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(dt))
	_sync_visuals()
	return boss_state


func strike_weakpoint(damage: int = 25) -> Dictionary:
	if SessionManager.bridge == null:
		return {"accepted": false}
	var res := _parse_dict(SessionManager.bridge.hit_boss_weakpoint_json(damage))
	boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(0.0))
	_sync_visuals()
	if res.get("victory_triggered", false):
		SessionManager.set_flag_once("campaign_completed")
		SessionManager.record_event("basilisk_victory_campaign_complete")
		SessionManager.transition_to_visit("GreatHall_G")
	return res


func simulate_player_hit(damage: int) -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	var res := _parse_dict(SessionManager.bridge.damage_player_json(damage))
	if str(res.get("outcome", "")) == "defeated":
		SessionManager.bridge.retry_boss_phase()
		boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(0.0))
		_sync_visuals()
	hud.refresh_status()
	return res


func _sync_visuals() -> void:
	var w := str(boss_state.get("window", "windup"))
	if _banner_label != null:
		_banner_label.text = SessionManager.ui("basilisk.status") % [
			int(boss_state.get("phase", 1)),
			int(boss_state.get("max_phases", 3)),
			int(boss_state.get("phase_hp", 0)),
			int(boss_state.get("phase_max_hp", 25)),
			SessionManager.ui_value("window", w).to_upper(),
		]
	if _weakpoint_mat != null:
		_weakpoint_mat.albedo_color = Color(0.24, 0.96, 0.56) if w == "vulnerable" else Color(0.95, 0.24, 0.22)


func _process(delta: float) -> void:
	if not get_tree().paused:
		step_boss_time(delta)


func _parse_dict(raw: String) -> Dictionary:
	var parsed = JSON.parse_string(raw)
	return parsed if parsed is Dictionary else {}
