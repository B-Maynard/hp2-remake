extends Node3D

## M4 Scripted & Stealth Sequence: `SlytherinInfiltration`
## Combines Prefect sightline detection meter (`stealth_tick_json`), `SleepingGoyle`,
## and `HarryToGoyleTrigger` Polyjuice disguise swap, returning cleanly to `Grandstaircase_hub`.

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud

var stealth_state: Dictionary = {}
var _banner_label: Label = null
var _prefect_node: Node3D = null
var _elapsed: float = 0.0


func _ready() -> void:
	RoomKit.build_walled_hall(self, 22.0, 28.0, 5.5, Color(0.14, 0.20, 0.16), Color(0.16, 0.24, 0.18))
	_prefect_node = RoomKit.add_box(self, "PatrolPrefect", Vector3(0, 1.0, -4.0), Vector3(0.8, 1.9, 0.8), MaterialFactory.make_solid(Color(0.82, 0.24, 0.24), 0.5, 0.1, Color(0.95, 0.25, 0.25), 0.7), false)
	RoomKit.add_box(self, "SleepingGoyleStandin", Vector3(-6.0, 0.35, 3.0), Vector3(1.5, 0.6, 0.8), MaterialFactory.make_solid(Color(0.22, 0.45, 0.26), 0.75), false)

	player.activate_camera()
	if SessionManager.bridge != null:
		SessionManager.bridge.start_stealth_sequence()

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
	step_stealth(0.0, false)


func knock_out_goyle() -> void:
	if SessionManager.bridge != null:
		SessionManager.bridge.stealth_knock_out_goyle()
		hud.show_cast_feedback(SessionManager.ui("stealth.ready"))


func trigger_polyjuice_swap() -> bool:
	if SessionManager.bridge == null:
		return false
	var ok: bool = SessionManager.bridge.stealth_trigger_polyjuice()
	if ok:
		hud.show_cast_feedback(SessionManager.ui("stealth.disguised"))
	step_stealth(0.0, false)
	return ok


func step_stealth(dt: float, in_sight_cone: bool) -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	var parsed = JSON.parse_string(SessionManager.bridge.stealth_tick_json(dt, in_sight_cone))
	stealth_state = parsed if parsed is Dictionary else {}
	if bool(stealth_state.get("caught", false)):
		player.global_position = Vector3(0.0, 0.05, 10.5)
		hud.show_cast_feedback(SessionManager.ui("stealth.spotted"))
	if _banner_label != null:
		_banner_label.text = SessionManager.ui("stealth.status") % [
			SessionManager.ui_value("identity", str(stealth_state.get("identity", "harry"))).to_upper(),
			int(round(float(stealth_state.get("detection_meter", 0.0)) * 100.0)),
		]
	return stealth_state


func complete_infiltration_and_return() -> bool:
	if SessionManager.bridge == null:
		return false
	var ok: bool = SessionManager.bridge.stealth_complete_infiltration()
	if ok:
		SessionManager.transition_to_visit("Grandstaircase_hub")
	return ok


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_elapsed += delta
	if _prefect_node != null:
		_prefect_node.position.x = sin(_elapsed * 1.2) * 6.0
	var spotted := _prefect_node != null and player.global_position.distance_to(_prefect_node.global_position) < 4.5
	step_stealth(delta, spotted)
