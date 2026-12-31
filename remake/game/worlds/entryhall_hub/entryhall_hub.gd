extends Node3D

## M3 Hub: `Entryhall_hub` (Hogwarts Entry Hall)
## Built from the modular `RoomKit`, connecting:
## - `LessonRictusempra` (Spell Lesson)
## - `ChallengeRictusempra` (Timed Challenge — unlocked once Rictusempra is learned)
## - `Duel01` (Dueling Club prototype)
## - `QuidditchPractice` (Quidditch Flight prototype)
## - `Adv1Willow` (Bidirectional return to the opening courtyard)

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud


const Cloister = preload("res://worlds/entryhall_hub/star_cloister.gd")


func _enter_tree() -> void:
	# Supply door artwork before the triggers create their default frames.
	if has_node("ModularHallShell"):
		return
	var shell := RoomKit.build_walled_hall(self, 30.0, 30.0, 7.0, Color.WHITE, Color.WHITE, true)
	RoomKit.add_box(self, "GrandStairLanding", Vector3(0.0, 0.6, -10.5), Vector3(8.5, 1.2, 4.5), null)
	Cloister.furnish(shell, $Portals)


func _ready() -> void:
	if SessionManager.pending_restore_transform and SessionManager.bridge != null and SessionManager.bridge.has_saved_transform():
		player.global_position = SessionManager.bridge.get_saved_position()
		player.set_facing_yaw(SessionManager.bridge.get_saved_yaw())
		SessionManager.pending_restore_transform = false

	player.activate_camera()
	player.target_preview_updated.connect(hud.set_target_preview)
	player.cast_resolved.connect(hud.show_cast_result)
	hud.resume_requested.connect(_toggle_pause)
	hud.save_requested.connect(func(): SessionManager.save_game("Entryhall_hub", player.global_position, player.rotation.y))
	hud.return_to_title_requested.connect(func(): SessionManager.return_to_title())
	hud.quit_requested.connect(func(): get_tree().quit())

	SessionManager.set_flag_once("entryhall_visited")
	hud.refresh_status()


func get_portal(portal_name: String) -> PortalTrigger:
	return get_node_or_null("Portals/" + portal_name) as PortalTrigger


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	hud.set_pause_visible(paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		_toggle_pause()
	elif event.is_action_pressed("quick_save") and not get_tree().paused:
		SessionManager.save_game("Entryhall_hub", player.global_position, player.rotation.y)
