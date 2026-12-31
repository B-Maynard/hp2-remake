extends Node3D

## M3 Full Challenge: `ChallengeRictusempra`
## Authored from the reusable modular `RoomKit`, featuring 4 Challenge Stars,
## a timed score/grade countdown, Rictusempra creature targets, and hub return.

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud
@onready var exit_portal: PortalTrigger = $ExitPortal

var challenge_status: Dictionary = {}
var _banner_label: Label = null


func _ready() -> void:
	RoomKit.build_walled_hall(self, 24.0, 32.0, 6.0, Color(0.22, 0.24, 0.26), Color(0.28, 0.25, 0.30))
	# Modular obstacle dividers inside the challenge course.
	var stone_mat := MaterialFactory.make_solid(Color(0.32, 0.30, 0.34), 0.85)
	RoomKit.add_box(self, "DividerWest", Vector3(-5.0, 1.8, -2.0), Vector3(8.0, 3.6, 1.0), stone_mat)
	RoomKit.add_box(self, "DividerEast", Vector3(5.0, 1.8, -8.0), Vector3(8.0, 3.6, 1.0), stone_mat)

	player.activate_camera()
	player.target_preview_updated.connect(hud.set_target_preview)
	player.cast_resolved.connect(hud.show_cast_result)
	hud.resume_requested.connect(_toggle_pause)
	hud.save_requested.connect(func(): SessionManager.save_game("ChallengeRictusempra", player.global_position, player.rotation.y))
	hud.return_to_title_requested.connect(func(): SessionManager.return_to_title())
	hud.quit_requested.connect(func(): get_tree().quit())

	if SessionManager.bridge != null:
		SessionManager.bridge.start_challenge("rictusempra", 4, 90.0)

	_build_banner()
	_refresh_banner(0.0)


func _build_banner() -> void:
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
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_banner_label)


func _refresh_banner(delta: float) -> void:
	if SessionManager.bridge == null:
		return
	var parsed = JSON.parse_string(SessionManager.bridge.tick_challenge_json(delta))
	challenge_status = parsed if parsed is Dictionary else {}
	if _banner_label != null:
		_banner_label.text = SessionManager.ui("challenge.status") % [
			int(challenge_status.get("stars", 0)),
			int(challenge_status.get("total_stars", 4)),
			float(challenge_status.get("time_remaining", 0.0)),
			SessionManager.ui_value("grade", str(challenge_status.get("grade", "incomplete"))).to_upper(),
		]


func finish_and_return_to_hub() -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	var parsed = JSON.parse_string(SessionManager.bridge.finish_challenge_json())
	var res: Dictionary = parsed if parsed is Dictionary else {}
	hud.refresh_status()
	SessionManager.pending_restore_transform = false
	SessionManager.transition_to_visit("Entryhall_hub")
	return res


func _process(delta: float) -> void:
	if not get_tree().paused:
		_refresh_banner(delta)


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	hud.set_pause_visible(paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		_toggle_pause()
	elif event.is_action_pressed("quick_save") and not get_tree().paused:
		SessionManager.save_game("ChallengeRictusempra", player.global_position, player.rotation.y)
