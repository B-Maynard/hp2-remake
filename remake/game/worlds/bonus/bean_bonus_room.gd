extends Node3D

## M4 Economy Bonus: `BeanBonusRoom`
## Card-locked timed room where players grab bonus Bertie Bott's Beans before time runs out.

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud

var room_state: Dictionary = {}
var _banner_label: Label = null


func _ready() -> void:
	RoomKit.build_walled_hall(self, 20.0, 20.0, 5.0, Color(0.28, 0.22, 0.30), Color(0.36, 0.26, 0.38))
	player.activate_camera()
	if SessionManager.bridge != null:
		SessionManager.bridge.start_bean_bonus_room(30.0)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = -220.0
	panel.offset_right = 220.0
	panel.offset_top = 18.0
	panel.offset_bottom = 58.0
	hud.add_child(panel)
	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_banner_label)
	step_timer(0.0)


func grab_bonus_beans(value: int = 5) -> int:
	if SessionManager.bridge == null:
		return 0
	var added: int = SessionManager.bridge.collect_bonus_room_bean(value)
	hud.refresh_status()
	return added


func step_timer(dt: float) -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	var parsed = JSON.parse_string(SessionManager.bridge.tick_bean_bonus_room_json(dt))
	room_state = parsed if parsed is Dictionary else {}
	if _banner_label != null:
		_banner_label.text = SessionManager.ui("bonus.status") % [
			float(room_state.get("remaining_sec", 0.0)),
			int(room_state.get("beans_collected_this_run", 0)),
		]
	if bool(room_state.get("expired", false)):
		SessionManager.transition_to_visit("Grandstaircase_hub")
	return room_state


func _process(delta: float) -> void:
	if not get_tree().paused:
		step_timer(delta)
