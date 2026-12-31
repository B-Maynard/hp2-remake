extends Node

## Run with --fixed-fps 60 and an empty save directory. Steer the view
## toward each waypoint, then move, jump and cast via the input actions.
## Never set the player's position, unlock a flag or invoke a puzzle handler.
const Arch := preload("res://worlds/adv1_willow/willow_architecture.gd")

var player: PlayerController
var level: Node3D
var resolution := {}
var saves := 0


func _ready() -> void:
	call_deferred("_run")


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _fail(reason: String) -> void:
	if is_instance_valid(player):
		reason += " at %s, preview %s" % [player.position, player.current_preview]
		for i in player.get_slide_collision_count():
			var hit := player.get_slide_collision(i)
			print(hit.get_collider().name, hit.get_normal())
	push_error("TEST_FAIL: " + reason)
	get_tree().quit(1)
	await tree_exiting


func _aim(direction: Vector3) -> void:
	player.camera_yaw = atan2(-direction.x, -direction.z)
	var distance := Vector2(direction.x, direction.z).length()
	player.camera_pitch = clampf(atan2(direction.y, distance), -0.92, 0.54)


func _walk(x: int, z: int, jump_at := 0) -> void:
	var destination := Arch.ue(x, z)
	var best := INF
	var stuck := 0
	var jumped := false
	for frame in 720:
		var offset := destination - player.position
		offset.y = 0
		var distance := offset.length()
		if distance < 0.42:
			break
		if distance < best - 0.03:
			best = distance
			stuck = 0
		else:
			stuck += 1
		if stuck > 55 or frame == 719:
			await _fail("Blocked walking to " + str(Vector2(x, z)))
		_aim(offset)
		player.camera_pitch = -0.22
		Input.action_press("move_forward", clampf(distance * 1.8, 0.45, 1.0))
		if not jumped and distance < jump_at * Arch.UE_SCALE:
			Input.action_press("jump")
			jumped = true
		await _ticks(1)
		Input.action_release("jump")
	Input.action_release("move_forward")
	await _ticks(16)


func _cast(id: String) -> void:
	var key := "willow_" + id
	var target: SpellTarget = level._targets[key]
	var wand: Node3D = player.get_node("VisualRoot/WandTip")
	_aim(target.get_target_center() - wand.global_position)
	await _ticks(30)
	resolution = {}
	var event := InputEventAction.new()
	event.action = "cast_spell"
	event.pressed = true
	Input.parse_input_event(event)
	await _ticks(1)
	event.pressed = false
	Input.parse_input_event(event)
	await _ticks(56)
	var valid := ["unlocked", "triggered", "illuminated", "pushed"]
	if resolution.get("target_id") != key or resolution.get("outcome") not in valid:
		await _fail("Cast on %s returned %s" % [key, resolution])


func _bind_player() -> void:
	level = get_tree().current_scene
	player = level.get_node("Player")
	player.cast_resolved.connect(func(result): resolution = result)
	await _ticks(15)


func _book(index: int) -> void:
	if saves != index:
		await _fail("Expected save at book %d, got %d saves" % [index, saves])
	if "--reload-books" in OS.get_cmdline_user_args():
		var position := player.position
		if not SessionManager.load_slot(1).get("ok", false):
			await _fail("Could not load book %d" % index)
		await get_tree().scene_changed
		await _bind_player()
		if player.position.distance_to(position) > 2.0 or not player.controls_enabled:
			await _fail("Checkpoint did not restore the walking state")
		print("Reloaded book ", index)


func _opening() -> void:
	var watch := "--watch-opening" in OS.get_cmdline_user_args()
	var counts := {"PrivetDr": 22, "FlyingFordCutScene": 11, "Adv1Willow": 4}
	for visit in counts:
		if visit == "PrivetDr" or not watch or get_tree().current_scene == null:
			await get_tree().scene_changed
		var scene := get_tree().current_scene
		if SessionManager.get_current_visit() != visit or not scene.has_node("Opening"):
			await _fail("Expected prepared opening for " + visit)
		var sequence: CutscenePlayer = scene.get_node("CutscenePlayer")
		if not watch:
			sequence.skip()
			continue
		var director: Node = scene.get_node("Opening")
		var lens: Camera3D = director.camera
		var last := -1
		var frames := 0
		while is_instance_valid(sequence) and sequence.active:
			if not lens.current or not lens.global_transform.is_finite() or not (lens.fov > 0.0 and lens.fov < 150.0):
				await _fail("Invalid camera in %s cue %d" % [visit, sequence.beat_index])
			if sequence.beat_index != last:
				if sequence.beat_index != last + 1 or director.cue != sequence.beat_index:
					await _fail("Camera out of sequence in " + visit)
				last += 1
			frames += 1
			if frames > 36000:
				await _fail("Opening stalled in " + visit)
			await get_tree().process_frame
		if last + 1 != counts[visit]:
			await _fail("Missing dialogue cues in " + visit)
		print(visit, " played ", last + 1, " camera cues")


func _run() -> void:
	if not OS.get_environment("HP2_REMAKE_SAVE_DIR").is_absolute_path() or SessionManager.is_slot_occupied(1):
		await _fail("Supply an empty disposable save directory")
	SessionManager.start_new_game(1)
	await _opening()
	await _bind_player()
	if not player.controls_enabled or not player.get_node("CameraPivot/SpringArm3D/Camera3D").current:
		await _fail("Willow did not hand the camera and controls to the player")
	if not level.has_node("WillowEnvironment/PlayableMap"):
		await _fail("Missing PC map collision")
	SessionManager.save_succeeded.connect(func(_slot, _visit): saves += 1)

	# Courtyard and chest pit
	await _walk(490, 888)
	await _walk(-320, 1190)
	await _walk(-320, 1730)
	await _cast("alo_chest_01")
	await _walk(-919, 1780)
	await _cast("gargoyle_01")

	# Fountain and the west overlook
	await _walk(-900, 1440)
	await _walk(-1620, 1440)
	await _book(1)
	await _cast("dragon_fountain")
	await _walk(-1795, 1418)
	await _walk(-1802, 920)
	await _walk(-1260, 917)
	await _walk(-978, 652)
	await _cast("flipendo_luggage")
	await _walk(-979, 12)
	await _walk(-989, -488)

	# South alcove and the rescue
	await _walk(-409, -937)
	await _walk(-206, -1090)
	await _cast("frog_chest")
	await _walk(0, -1147)
	await _cast("secret_01_lock")
	await _walk(0, -1460)
	await _cast("secret_01_chest")
	await _walk(0, -1120)
	await _walk(204, -637)
	await _cast("save_ron_knot")

	# East ledge and arena perimeter
	await _walk(960, -322)
	await _walk(1536, -322)
	await _cast("gargoyle_02")
	await _walk(1536, -782)
	await _book(2)
	if SessionManager.has_flag("willow_closed_Block03"):
		await _fail("Arena gate closed before leaving the book")
	await _walk(1536, -1000)
	await _walk(1210, -1115, 340)
	await _walk(1120, -1200)
	for gate in ["Block01", "Block02", "LuggageAreaBacktrackBlocker", "Block04", "Block03"]:
		if not SessionManager.has_flag("willow_closed_" + gate):
			await _fail("Return gate still open at " + gate)
	await _walk(1007, -1473, 280)
	await _walk(1008, -1600)
	await _walk(1120, -1872, 280)
	await _walk(1200, -1952)
	await _walk(1536, -2063, 317)

	# Follow the block down its track
	await _walk(1350, -1536)
	await _cast("jump_block")
	await _walk(1504, -1536)
	await _cast("jump_block")
	await _walk(1662, -1536)
	await _cast("jump_block")
	await _walk(2222, -1536)

	# East corridor and rising stairs
	await _walk(2750, -1536)
	await _walk(2750, -1790)
	await _cast("gargoyle_03")
	await _walk(2752, -2660)
	var ramp: CollisionShape3D = level._stair_ramp_body.get_node("CollisionShape3D")
	if not ramp.disabled:
		await _fail("Invisible ramp before the stair switch")
	await _cast("stair_button")
	if not ramp.disabled:
		await _fail("Ramp active while the staircase is rising")
	await _ticks(130)
	if ramp.disabled:
		await _fail("No ramp after the staircase settled")

	# Upper courtyard and card
	await _walk(1536, -2688)
	await _cast("secret_02_lock")
	await _walk(1536, -3132)
	await _cast("secret_02_chest")
	await _walk(1536, -2688)
	await _walk(940, -2688)
	await _walk(767, -2818)
	await _walk(520, -2944)
	if SessionManager.get_beans() != 20 or not SessionManager.has_collected("willow_arena_frog_01"):
		await _fail("Missed a chest, fountain reward, arena bean or frog")
	for flag in ["ron_freed", "card_starkey_collected", "secret_01_open", "secret_02_open",
			"upper_gate_1_open", "lumos_wall_1_open", "lumos_wall_2_open", "stairs_raised"]:
		if not SessionManager.has_flag("willow_" + flag):
			await _fail("Missing " + flag)
	_aim(Vector3.LEFT)
	Input.action_press("move_forward")
	await _ticks(110)
	Input.action_release("move_forward")
	if SessionManager.get_current_visit() != "Grounds_hub":
		await _fail("Walking through Gate 2 did not reach Hogwarts Grounds")
	print("TEST_PASS: continuous Willow route, 2 books, 2 secrets, 20 beans, frog, card, Grounds")
	if not LocalAudio.library.is_empty():
		LocalAudio.change_visit("")
		# The audio thread runs in real time even when physics is accelerated.
		var drain_until := Time.get_ticks_msec() + 650
		while Time.get_ticks_msec() < drain_until:
			await get_tree().process_frame
	get_tree().quit()
