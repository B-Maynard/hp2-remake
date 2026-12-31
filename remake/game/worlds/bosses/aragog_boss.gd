extends Node3D

## M4 Boss Encounter: `AragogBoss` (Forbidden Forest)
## 3-phase encounter with distinct windup -> strike -> vulnerable recovery windows,
## phase-boundary death retry, and single victory transition unlocking the Chamber of Secrets.

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud

var boss_state: Dictionary = {}
var _weakpoint_mat: StandardMaterial3D = null
var _banner_label: Label = null


func _ready() -> void:
	RoomKit.build_walled_hall(self, 30.0, 30.0, 6.5, Color(0.12, 0.14, 0.12), Color(0.14, 0.18, 0.14))
	# Primitive giant spider silhouette (abdomen, legs, glowing abdomen weakpoint).
	var spider_mat := MaterialFactory.make_solid(Color(0.14, 0.12, 0.12), 0.85)
	RoomKit.add_box(self, "AragogBody", Vector3(0, 1.8, -6.0), Vector3(3.8, 2.4, 4.6), spider_mat, false)
	_weakpoint_mat = MaterialFactory.make_solid(Color(0.85, 0.60, 0.18), 0.3, 0.1, Color(0.95, 0.65, 0.18), 1.0)
	RoomKit.add_box(self, "AragogWeakpoint", Vector3(0, 2.2, -3.5), Vector3(1.2, 1.0, 0.8), _weakpoint_mat, false)

	player.activate_camera()
	player.cast_resolved.connect(func(_r: Dictionary): strike_weakpoint(20))

	if SessionManager.bridge != null:
		SessionManager.bridge.start_boss_encounter("aragog_boss", "aragog_defeated", 3, 20)
		boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(0.0))

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -240.0
	panel.offset_right = 240.0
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


func strike_weakpoint(damage: int = 20) -> Dictionary:
	if SessionManager.bridge == null:
		return {"accepted": false}
	var res := _parse_dict(SessionManager.bridge.hit_boss_weakpoint_json(damage))
	boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(0.0))
	_sync_visuals()
	if res.get("victory_triggered", false):
		SessionManager.record_event("aragog_victory")
		SessionManager.transition_to_visit("Entryhall_hub")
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
		_banner_label.text = SessionManager.ui("aragog.status") % [
			int(boss_state.get("phase", 1)),
			int(boss_state.get("max_phases", 3)),
			int(boss_state.get("phase_hp", 0)),
			int(boss_state.get("phase_max_hp", 20)),
			SessionManager.ui_value("window", w).to_upper(),
		]
	if _weakpoint_mat != null:
		_weakpoint_mat.albedo_color = Color(0.22, 0.95, 0.55) if w == "vulnerable" else Color(0.95, 0.45, 0.18)


func _process(delta: float) -> void:
	if not get_tree().paused:
		step_boss_time(delta)


func _parse_dict(raw: String) -> Dictionary:
	var parsed = JSON.parse_string(raw)
	return parsed if parsed is Dictionary else {}
