extends Node

## M1 First Gameplay Test Room verification:
## - Target priority (movable block over adjacent fixed pillar)
## - Line-of-sight occlusion rejection (blocked shot does not move block)
## - Rapid second cast rejection during cooldown
## - Flipendo pushes block onto pressure plate, unlocking exit once
## - Room reset relocks exit without allowing duplicate progress awards

func _ready() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	push_error("TEST_FAIL: " + msg)
	print("TEST_FAIL: " + msg)
	get_tree().quit(1)


func _wait_physics(frames: int) -> void:
	for _i in range(frames):
		await get_tree().physics_frame


func _run() -> void:
	SessionManager.start_new_game(0)
	await get_tree().scene_changed
	SessionManager.transition_to_visit("TestRoomFlipendo")
	await get_tree().scene_changed
	await _wait_physics(4)

	var room := get_tree().current_scene
	var player: PlayerController = room.get_node("Player")
	var block: SpellTarget = room.get_node("Targets/MovableBlock")
	var plate: PressurePlate = room.get_node("PressurePlate")
	var exit_door: LockedGate = room.get_node("ExitDoor")

	if exit_door.unlocked:
		_fail("Exit door should start locked")
		return

	# 1. Aim toward movable block & adjacent fixed pillar; movable block must win.
	player.global_position = Vector3(0.5, 0.05, 5.2)
	player.set_facing_yaw(0.0)
	await _wait_physics(2)
	var prev := player.update_target_preview(0.016)
	if str(prev.get("target_id", "")) != "tr_block_01" or str(prev.get("state", "")) != "ready":
		_fail("Expected movable block ready over fixed pillar, got: %s" % str(prev))
		return

	# 2. Move behind OccluderWall so line of sight to tr_block_01 is blocked.
	var block_pos_before := block.global_position
	player.global_position = Vector3(-5.0, 0.05, -4.2)
	# Look from (-5, -4.2) toward block at (0, 0.5) through OccluderWall at (-5, -1.5).
	player.global_position = Vector3(-5.2, 0.05, 1.5)
	# Place block directly behind occluder relative to player for unambiguous ray test.
	var saved_block_pos := block.global_position
	block.global_position = Vector3(-5.0, 0.02, -4.5)
	player.global_position = Vector3(-5.0, 0.05, 2.0)
	player.set_facing_yaw(0.0)
	await _wait_physics(2)

	var blocked_prev := player.update_target_preview(0.016)
	if str(blocked_prev.get("state", "")) != "blocked":
		_fail("Expected occluded target to report blocked, got: %s" % str(blocked_prev))
		return
	var blocked_cast := player.cast_current_spell()
	if str(blocked_cast.get("outcome", "")) != "blocked":
		_fail("Expected occluded cast to fail as blocked, got: %s" % str(blocked_cast))
		return
	await _wait_physics(4)
	if block.global_position.distance_to(Vector3(-5.0, 0.02, -4.5)) > 0.05:
		_fail("Occluded block moved when shot should have been blocked")
		return

	# Wait out cooldown and restore original alignment.
	player.update_target_preview(0.6)
	block.global_position = saved_block_pos
	block.velocity = Vector3.ZERO
	player.global_position = Vector3(0.0, 0.05, 4.8)
	player.set_facing_yaw(0.0)
	await _wait_physics(2)

	# 3. Cast Flipendo -> block moves toward plate; immediate second cast rejected (cooldown).
	var cast1 := player.cast_current_spell()
	if str(cast1.get("outcome", "")) != "pushed":
		_fail("Expected first Flipendo cast to push block, got: %s" % str(cast1))
		return
	var rapid_cast := player.cast_current_spell()
	if str(rapid_cast.get("outcome", "")) != "cooldown":
		_fail("Expected rapid second cast to be rejected by cooldown, got: %s" % str(rapid_cast))
		return

	# Step physics and continue casting until block reaches the pressure plate.
	var attempts := 0
	while not exit_door.unlocked and attempts < 12:
		await _wait_physics(15)
		player.update_target_preview(0.6)
		# Keep player aligned behind the block as it slides toward the plate.
		player.global_position = Vector3(block.global_position.x, 0.05, block.global_position.z + 3.2)
		player.set_facing_yaw(0.0)
		await _wait_physics(2)
		player.cast_current_spell()
		attempts += 1

	await _wait_physics(10)
	if not plate.activated or not exit_door.unlocked:
		_fail("Block failed to activate plate and unlock exit (block_z=%f, plate_z=%f)" % [block.global_position.z, plate.global_position.z])
		return
	if not SessionManager.has_flag("test_room_exit_unlocked"):
		_fail("Expected progress flag test_room_exit_unlocked")
		return
	if room.unlock_award_count != 1:
		_fail("Expected unlock_award_count=1, got %d" % room.unlock_award_count)
		return

	# 4. Reset test room, verify exit relocks, solve again and confirm reward is NOT duplicated.
	room.reset_test_room()
	await _wait_physics(2)
	if exit_door.unlocked:
		_fail("Exit door should relock after room reset")
		return
	if block.global_position.distance_to(block_pos_before) > 0.1:
		_fail("Block did not return to origin on reset")
		return

	# Slide block onto plate a second time.
	block.global_position = plate.global_position + Vector3(0.0, 0.05, 0.0)
	await _wait_physics(4)
	if not exit_door.unlocked:
		_fail("Exit door did not unlock on second solve")
		return
	if room.unlock_award_count != 1:
		_fail("Duplicate progress reward granted after reset! count=%d" % room.unlock_award_count)
		return

	print("TEST_PASS: flipendo_test_room (attempts=%d, awards=%d)" % [attempts, room.unlock_award_count])
	get_tree().quit(0)
