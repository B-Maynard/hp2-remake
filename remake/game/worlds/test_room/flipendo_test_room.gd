extends Node3D

## M1 First Gameplay Test Room:
## - Movable Flipendo block (`tr_block_01`) beside a fixed non-movable pillar (`tr_pillar_fixed_01`)
## - Pressure plate (`tr_plate_01`) across the room
## - Locked exit door (`tr_exit_door_01`) that unlocks once the block activates the plate
## - Occluder pillar for line-of-sight blocking verification
## - Room reset action (`R`) that returns the block to origin without duplicating progress rewards

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud
@onready var movable_block: SpellTarget = $Targets/MovableBlock
@onready var fixed_pillar: SpellTarget = $Targets/FixedPillar
@onready var pressure_plate: PressurePlate = $PressurePlate
@onready var exit_door: LockedGate = $ExitDoor

var unlock_award_count: int = 0


func _ready() -> void:
	_build_room_shell()
	player.activate_camera()
	player.target_preview_updated.connect(hud.set_target_preview)
	player.cast_resolved.connect(hud.show_cast_result)
	pressure_plate.puzzle_unlocked.connect(_on_puzzle_unlocked)
	hud.resume_requested.connect(_toggle_pause)
	hud.save_requested.connect(_save_now)
	hud.return_to_title_requested.connect(func(): SessionManager.return_to_title())
	hud.quit_requested.connect(func(): get_tree().quit())

	if SessionManager.has_flag("test_room_exit_unlocked"):
		exit_door.unlock()


func _build_room_shell() -> void:
	var shell := Node3D.new()
	shell.name = "RoomGeometry"
	add_child(shell)

	var floor_mat := MaterialFactory.make_solid(Color(0.28, 0.30, 0.34), 0.85)
	var wall_mat := MaterialFactory.make_solid(Color(0.20, 0.22, 0.28), 0.88)

	_add_static_box(shell, "Floor", Vector3(0.0, -0.5, 0.0), Vector3(22.0, 1.0, 22.0), floor_mat)
	_add_static_box(shell, "WallNorthLeft", Vector3(-6.2, 2.5, -10.5), Vector3(9.6, 5.0, 1.0), wall_mat)
	_add_static_box(shell, "WallNorthRight", Vector3(6.2, 2.5, -10.5), Vector3(9.6, 5.0, 1.0), wall_mat)
	_add_static_box(shell, "WallSouth", Vector3(0.0, 2.5, 10.5), Vector3(22.0, 5.0, 1.0), wall_mat)
	_add_static_box(shell, "WallWest", Vector3(-10.5, 2.5, 0.0), Vector3(1.0, 5.0, 22.0), wall_mat)
	_add_static_box(shell, "WallEast", Vector3(10.5, 2.5, 0.0), Vector3(1.0, 5.0, 22.0), wall_mat)
	# Line-of-sight occluder baffle on the west side for blocked-shot testing.
	_add_static_box(shell, "OccluderWall", Vector3(-5.0, 1.5, -1.5), Vector3(3.2, 3.0, 0.7), wall_mat)


func _add_static_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	body.add_child(mesh)
	parent.add_child(body)


func _on_puzzle_unlocked(newly_awarded: bool) -> void:
	if newly_awarded:
		unlock_award_count += 1
	exit_door.unlock()
	hud.show_cast_feedback(SessionManager.ui("room.exit"))


func reset_test_room() -> void:
	movable_block.reset_to_origin()
	pressure_plate.reset_plate()
	exit_door.lock()
	hud.show_cast_feedback(SessionManager.ui("room.reset"))


func _save_now() -> void:
	SessionManager.save_game("TestRoomFlipendo", player.global_position, player.rotation.y)


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	hud.set_pause_visible(paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		_toggle_pause()
	elif event.is_action_pressed("reset_room") and not get_tree().paused:
		reset_test_room()
	elif event.is_action_pressed("quick_save") and not get_tree().paused:
		_save_now()
