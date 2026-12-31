extends Node3D

## M3 Early Quidditch Flight Prototype (`QuidditchPractice`):
## Primitive broomstick flyer, stadium pitch & rings, moving Golden Snitch chase & catch window,
## score tracking, and clean return to `Entryhall_hub`.

@onready var hud: GameHud = $GameHud
@onready var camera: Camera3D = $Camera3D

var flight_state: Dictionary = {}
var _broom: Node3D = null
var _snitch: Node3D = null
var _banner_label: Label = null
var _elapsed: float = 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.current = true
	_build_pitch()
	_build_flight_ui()
	if SessionManager.bridge != null:
		SessionManager.bridge.start_quidditch()
		flight_state = _parse_dict(SessionManager.bridge.quidditch_tick_json(0.0, 20.0, false, false))
	_sync_ui()


func _build_pitch() -> void:
	# Grass pitch & stadium boundary stands.
	RoomKit.add_box(self, "PitchGrass", Vector3(0, -1.0, 0), Vector3(70, 1.0, 100), MaterialFactory.make_solid(Color(0.16, 0.42, 0.18), 0.92), false)
	var stand_mat := MaterialFactory.make_solid(Color(0.45, 0.18, 0.20), 0.8)
	RoomKit.add_box(self, "StandWest", Vector3(-36, 7.0, 0), Vector3(4, 16, 92), stand_mat, false)
	RoomKit.add_box(self, "StandEast", Vector3(36, 7.0, 0), Vector3(4, 16, 92), stand_mat, false)

	# Three golden goal hoops at the north end.
	var gold_mat := MaterialFactory.make_solid(Color(0.92, 0.76, 0.22), 0.3, 0.7)
	for x_off in [-8.0, 0.0, 8.0]:
		RoomKit.add_box(self, "HoopPost_%d" % int(x_off), Vector3(x_off, 6.0, -40.0), Vector3(0.45, 12.0, 0.45), gold_mat, false)
		RoomKit.add_box(self, "HoopRing_%d" % int(x_off), Vector3(x_off, 13.5, -40.0), Vector3(3.4, 3.4, 0.35), gold_mat, false)

	# Primitive broomstick rider.
	_broom = Node3D.new()
	_broom.name = "BroomRider"
	_broom.position = Vector3(0.0, 10.0, 18.0)
	add_child(_broom)
	RoomKit.add_box(_broom, "BroomShaft", Vector3(0, 0, 0), Vector3(0.18, 0.18, 2.6), MaterialFactory.make_solid(Color(0.42, 0.25, 0.12), 0.7), false)
	RoomKit.add_box(_broom, "RiderCloak", Vector3(0, 0.65, 0.15), Vector3(0.65, 1.1, 0.65), MaterialFactory.make_solid(Color(0.65, 0.14, 0.16), 0.65), false)

	# Primitive glowing Golden Snitch.
	_snitch = Node3D.new()
	_snitch.name = "GoldenSnitch"
	_snitch.position = Vector3(0.0, 10.5, 4.0)
	add_child(_snitch)
	var orb := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.32
	sp.height = 0.64
	orb.mesh = sp
	orb.material_override = MaterialFactory.make_solid(Color(1.0, 0.86, 0.22), 0.15, 0.8, Color(1.0, 0.88, 0.25), 2.2)
	_snitch.add_child(orb)


func _build_flight_ui() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.22
	panel.anchor_right = 0.78
	panel.anchor_top = 0.04
	panel.anchor_bottom = 0.14
	hud.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 16)
	panel.add_child(hbox)

	_banner_label = Label.new()
	hbox.add_child(_banner_label)

	var hub_btn := Button.new()
	hub_btn.text = SessionManager.ui("hub.return")
	hub_btn.pressed.connect(func(): SessionManager.transition_to_visit("Entryhall_hub"))
	hbox.add_child(hub_btn)


func step_flight(delta: float, move_x: float, move_y: float, boosting: bool, grab_pressed: bool) -> Dictionary:
	_elapsed += delta
	if _snitch != null:
		_snitch.position = Vector3(sin(_elapsed * 1.1) * 14.0, 10.5 + cos(_elapsed * 1.7) * 3.0, -4.0 + cos(_elapsed * 0.8) * 10.0)
	if _broom != null:
		var speed := 18.0 if boosting else 11.0
		_broom.position.x = clampf(_broom.position.x + move_x * speed * delta, -28.0, 28.0)
		_broom.position.y = clampf(_broom.position.y + move_y * speed * delta, 3.0, 22.0)
		_broom.position.z = lerpf(_broom.position.z, _snitch.position.z + 3.5, clampf(delta * 1.8, 0.0, 1.0))
		camera.global_position = _broom.global_position + Vector3(0.0, 2.2, 8.5)
		camera.look_at(_snitch.global_position)

	var dist := _broom.global_position.distance_to(_snitch.global_position) if (_broom != null and _snitch != null) else 20.0
	if SessionManager.bridge != null:
		flight_state = _parse_dict(SessionManager.bridge.quidditch_tick_json(delta, dist, boosting, grab_pressed))
		hud.refresh_status()
	_sync_ui()
	return flight_state


func catch_snitch_test_helper() -> Dictionary:
	if _broom != null and _snitch != null:
		_broom.global_position = _snitch.global_position + Vector3(0.0, 0.0, 1.2)
	if SessionManager.bridge != null:
		SessionManager.bridge.quidditch_pass_ring()
	return step_flight(0.1, 0.0, 0.0, false, true)


func _sync_ui() -> void:
	if _banner_label == null:
		return
	var score := int(flight_state.get("player_score", 0))
	var caught := bool(flight_state.get("snitch_caught", false))
	var in_win := bool(flight_state.get("in_catch_window", false))
	var msg := SessionManager.ui("flight.caught") if caught else (SessionManager.ui("flight.grab") if in_win else SessionManager.ui("flight.chase"))
	_banner_label.text = SessionManager.ui("flight.status") % [score, msg]


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	step_flight(delta, iv.x, -iv.y, Input.is_action_pressed("cast_spell"), Input.is_action_just_pressed("jump"))


func _parse_dict(raw: String) -> Dictionary:
	var parsed = JSON.parse_string(raw)
	return parsed if parsed is Dictionary else {}
