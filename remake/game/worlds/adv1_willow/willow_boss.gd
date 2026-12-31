extends Node3D

## M3 Multi-phase encounter: `WillowBoss` (Whomping Willow)
## - 3 phases with distinct Windup -> Strike -> Vulnerable root-core recovery windows
## - Player death retries cleanly at the current phase boundary while preserving all unlocks
## - Defeating Phase 3 triggers exactly one victory transition to `Entryhall_hub`

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud

var boss_state: Dictionary = {}
var victory_transitions: int = 0
var _tree_root: Node3D = null
var _branches: Node3D = null
var _weakpoint_mat: StandardMaterial3D = null
var _banner_label: Label = null
var _elapsed: float = 0.0


func _ready() -> void:
	$DirectionalLight3D.shadow_enabled = true
	var shell := RoomKit.build_walled_hall(self, 28.0, 28.0, 6.0)
	var arch := preload("willow_architecture.gd")
	arch.setup_atmosphere(self)
	var scenery := preload("res://presentation/storm/scenery.gd").new()
	var mats := arch.create_materials()
	for body in shell.get_children():
		if body is StaticBody3D:
			var mesh := body.find_children("*", "MeshInstance3D", false, false)[0] as MeshInstance3D
			if body.name == "Floor":
				mesh.material_override = arch.clearing(mats, Vector3(0.,0.,-5.5), 4.5)
			elif body.name.begins_with("Wall"):
				mesh.material_override = mats.stone_wall
			else:
				mesh.material_override = mats.pillar_stone
	scenery.section(shell, mats)
	_build_willow_boss_mesh(scenery)
	_build_boss_banner()

	player.activate_camera()
	player.cast_resolved.connect(_on_player_cast)
	hud.resume_requested.connect(_toggle_pause)
	hud.save_requested.connect(func(): SessionManager.save_game("WillowBoss", player.global_position, player.rotation.y))
	hud.return_to_title_requested.connect(func(): SessionManager.return_to_title())
	hud.quit_requested.connect(func(): get_tree().quit())

	if SessionManager.bridge != null:
		SessionManager.bridge.start_boss_encounter("willow_boss", "willow_boss_defeated", 3, 20)
		boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(0.0))
	_update_boss_visuals()


func _build_willow_boss_mesh(scenery: RefCounted) -> void:
	_tree_root = Node3D.new()
	_tree_root.name = "WhompingWillowBoss"
	_tree_root.position = Vector3(0.0, 0.0, -5.5)
	add_child(_tree_root)

	var trunk := Node3D.new()
	trunk.scale = Vector3.ONE*.62
	_tree_root.add_child(trunk)

	# Glowing root-knot weakpoint.
	var knot := MeshInstance3D.new()
	knot.name = "WeakpointKnot"
	var sphere := SphereMesh.new()
	sphere.radius = 0.72
	sphere.height = 1.44
	knot.mesh = sphere
	knot.position = Vector3(0.0, 1.8, 1.35)
	_weakpoint_mat = MaterialFactory.make_solid(Color(0.65, 0.55, 0.25), 0.35, 0.1, Color(0.85, 0.65, 0.2), 0.6)
	knot.material_override = _weakpoint_mat
	_tree_root.add_child(knot)

	_branches = Node3D.new()
	_branches.position = Vector3(0.0, 6.2, 0.0)
	_tree_root.add_child(_branches)
	_branches.scale = Vector3.ONE*.62
	scenery.willow(trunk, _branches)


func _build_boss_banner() -> void:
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
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_banner_label)


func step_boss_time(dt: float) -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	SessionManager.bridge.tick_player_combat(dt)
	boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(dt))
	_update_boss_visuals()
	return boss_state


func strike_weakpoint(damage: int = 20) -> Dictionary:
	if SessionManager.bridge == null:
		return {"accepted": false}
	var res := _parse_dict(SessionManager.bridge.hit_boss_weakpoint_json(damage))
	boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(0.0))
	_update_boss_visuals()

	if res.get("accepted", false):
		hud.show_cast_feedback(SessionManager.ui("willow.hit") % int(res.get("phase", 1)))
	else:
		hud.show_cast_feedback(SessionManager.ui("willow.guarded"))

	if res.get("victory_triggered", false):
		victory_transitions += 1
		SessionManager.record_event("willow_boss_victory_transition:%d" % victory_transitions)
		hud.show_cast_feedback(SessionManager.ui("willow.victory"))
		SessionManager.pending_restore_transform = false
		SessionManager.transition_to_visit("Entryhall_hub")
	return res


func simulate_player_hit(damage: int) -> Dictionary:
	if SessionManager.bridge == null:
		return {"outcome": "none"}
	var res := _parse_dict(SessionManager.bridge.damage_player_json(damage))
	hud.refresh_status()
	if str(res.get("outcome", "")) == "defeated":
		SessionManager.bridge.retry_boss_phase()
		player.global_position = Vector3(0.0, 0.05, 8.5)
		player.set_facing_yaw(0.0)
		boss_state = _parse_dict(SessionManager.bridge.tick_boss_json(0.0))
		_update_boss_visuals()
		hud.refresh_status()
		hud.show_cast_feedback(SessionManager.ui("willow.retry") % int(boss_state.get("phase", 1)))
	return res


func _on_player_cast(_resolution: Dictionary) -> void:
	# Allow Flipendo / Rictusempra casts while facing the Willow root knot.
	if player.global_position.distance_to(Vector3(0.0, 0.0, -5.5)) <= 15.0:
		strike_weakpoint(20)


func _update_boss_visuals() -> void:
	var phase := int(boss_state.get("phase", 1))
	var max_phases := int(boss_state.get("max_phases", 3))
	var hp := int(boss_state.get("phase_hp", 0))
	var max_hp := int(boss_state.get("phase_max_hp", 20))
	var window := str(boss_state.get("window", "windup"))

	if _banner_label != null:
		_banner_label.text = SessionManager.ui("willow.status") % [
			phase, max_phases, hp, max_hp, SessionManager.ui_value("window", window).to_upper()
		]

	if _weakpoint_mat != null:
		match window:
			"windup":
				_weakpoint_mat.albedo_color = Color(0.95, 0.68, 0.16)
				_weakpoint_mat.emission = Color(0.95, 0.62, 0.14)
				_weakpoint_mat.emission_energy_multiplier = 1.2
			"strike":
				_weakpoint_mat.albedo_color = Color(0.95, 0.22, 0.22)
				_weakpoint_mat.emission = Color(1.0, 0.18, 0.18)
				_weakpoint_mat.emission_energy_multiplier = 2.0
			"vulnerable":
				_weakpoint_mat.albedo_color = Color(0.22, 0.95, 0.55)
				_weakpoint_mat.emission = Color(0.20, 1.0, 0.55)
				_weakpoint_mat.emission_energy_multiplier = 2.4
			_:
				_weakpoint_mat.albedo_color = Color(0.45, 0.48, 0.52)
				_weakpoint_mat.emission_energy_multiplier = 0.2


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_elapsed += delta
	step_boss_time(delta)
	if _branches != null:
		var w := str(boss_state.get("window", "windup"))
		var speed := 4.5 if w == "strike" else (0.5 if w == "vulnerable" else 1.8)
		_branches.rotation.y += delta * speed
		_branches.rotation.z = sin(_elapsed * 3.0) * (0.35 if w == "strike" else 0.1)


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	hud.set_pause_visible(paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		_toggle_pause()
	elif event.is_action_pressed("quick_save") and not get_tree().paused:
		SessionManager.save_game("WillowBoss", player.global_position, player.rotation.y)


func _parse_dict(raw: String) -> Dictionary:
	var parsed = JSON.parse_string(raw)
	return parsed if parsed is Dictionary else {}
