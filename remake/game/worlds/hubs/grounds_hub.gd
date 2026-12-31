extends Node3D

## M4 Hub: `Grounds_hub` (Hogwarts Grounds)
## Connects Entry Hall, Grand Staircase, Herbology (Diffindo Lesson & Challenge),
## Quidditch Pitch, and Forbidden Forest (`AragogBoss`).

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud


func _ready() -> void:
	RoomKit.build_walled_hall(self, 34.0, 34.0, 5.0, Color(0.16, 0.28, 0.16), Color(0.24, 0.26, 0.24))
	# Primitive greenhouse & Hagrid's hut stand-ins.
	RoomKit.add_box(self, "GreenhouseStandin", Vector3(-9.0, 2.0, -8.0), Vector3(6.5, 4.0, 5.0), MaterialFactory.make_solid(Color(0.55, 0.78, 0.72), 0.3, 0.2))
	RoomKit.add_box(self, "HagridHutStandin", Vector3(9.5, 2.2, -9.0), Vector3(5.5, 4.4, 5.5), MaterialFactory.make_solid(Color(0.36, 0.28, 0.22), 0.88))

	player.activate_camera()
	hud.resume_requested.connect(_toggle_pause)
	hud.save_requested.connect(func(): SessionManager.save_game("Grounds_hub", player.global_position, player.rotation.y))
	hud.return_to_title_requested.connect(func(): SessionManager.return_to_title())
	hud.quit_requested.connect(func(): get_tree().quit())
	SessionManager.set_flag_once("grounds_visited")
	hud.refresh_status()


func get_portal(portal_name: String) -> PortalTrigger:
	return get_node_or_null("Portals/" + portal_name) as PortalTrigger


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	hud.set_pause_visible(paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
