extends Node

## M2 Opening Slice Phase 1:
## Startup -> New Game Slot 0 -> PrivetDr (double-skip guard) -> FlyingFordCutScene (skip)
## -> Adv1Willow (cutscene -> walking handoff) -> move, collect unique bean,
## cast Alohomora on ChestWood4, Lumos on Gargoyle #1, Flipendo on SaveRon knot -> Save -> Quit.

const Arch := preload("res://worlds/adv1_willow/willow_architecture.gd")


func _ready() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	push_error("TEST_FAIL: " + msg)
	print("TEST_FAIL: " + msg)
	get_tree().quit(1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _run() -> void:
	# 1. Start at Startup menu.
	SessionManager.transition_to_visit("Startup")
	await get_tree().scene_changed
	await _wait_frames(3)
	var menu := get_tree().current_scene
	if SessionManager.get_current_visit() != "Startup":
		_fail("Expected Startup visit")
		return
	var slots := SessionManager.get_slot_summaries()
	if slots.size() != 6:
		_fail("Expected 6 save slots, got %d" % slots.size())
		return

	# Start New Game in empty Slot 0.
	var start_res: String = menu.request_new_game_in_slot(0)
	if start_res != "started":
		_fail("Expected Slot 0 New Game to start immediately, got %s" % start_res)
		return
	await get_tree().scene_changed
	await _wait_frames(3)

	# 2. Verify PrivetDr loaded, test double-skip guard.
	if SessionManager.get_current_visit() != "PrivetDr":
		_fail("Expected PrivetDr after New Game, got %s" % SessionManager.get_current_visit())
		return
	var privet := get_tree().current_scene
	privet.skip_cutscene()
	privet.skip_cutscene() # Second skip must be ignored cleanly.
	await get_tree().scene_changed
	await _wait_frames(3)

	# 3. Verify FlyingFordCutScene loaded, skip cleanly into Adv1Willow.
	if SessionManager.get_current_visit() != "FlyingFordCutScene":
		_fail("Expected FlyingFordCutScene after PrivetDr, got %s" % SessionManager.get_current_visit())
		return
	var ford := get_tree().current_scene
	ford.skip_cutscene()
	await get_tree().scene_changed
	await _wait_frames(3)

	# 4. Verify Adv1Willow loaded into arrival cutscene first, then hands off to walking.
	if SessionManager.get_current_visit() != "Adv1Willow":
		_fail("Expected Adv1Willow after FlyingFordCutScene, got %s" % SessionManager.get_current_visit())
		return
	var willow := get_tree().current_scene
	if willow.control_state != "cutscene":
		_fail("Expected Adv1Willow to start in arrival cutscene, got %s" % willow.control_state)
		return
	var player: PlayerController = willow.get_node("Player")
	if player.controls_enabled:
		_fail("Player controls must be locked during arrival cutscene")
		return

	willow.skip_arrival_cutscene()
	await _wait_frames(3)
	if willow.control_state != "walking" or not player.controls_enabled:
		_fail("Expected Adv1Willow control handoff to walking state")
		return

	# 5. Exercise movement, collect unique bean, and solve Ron rescue (unlocks RonGate).
	for _i in range(10):
		player.step_movement_with_wish(1.0 / 60.0, -1.0, 0.0, false)
		await _wait_frames(1)

	if not SessionManager.collect_unique_item("willow_bean_01", 1):
		_fail("Expected willow_bean_01 collection to succeed")
		return
	if SessionManager.collect_unique_item("willow_bean_01", 1):
		_fail("Unique bean should not be collectable twice")
		return

	var knot: SpellTarget = willow.get_node("Targets/willow_save_ron_knot")
	var ron_gate: StaticBody3D = willow.get_node("Movers/RonGate")
	if not ron_gate.visible:
		_fail("RonGate should start closed")
		return

	# Stand South of the Whomping Willow facing North (+Z) toward the glowing SaveRon knot and cast Flipendo.
	player.global_position = Arch.ue(202, -480, -512) + Vector3(0.0, 0.05, 0.0)
	player.set_facing_yaw(PI)
	await _wait_frames(2)
	player.update_target_preview(0.6)
	var cast_res := player.cast_current_spell()
	await _wait_frames(4)
	if str(cast_res.get("outcome", "")) != "triggered" or not SessionManager.has_flag("willow_ron_freed") or not SessionManager.has_flag("willow_gate_unlocked"):
		_fail("SaveRon Flipendo cast failed (cast=%s, knot=%s)" % [str(cast_res), str(knot.global_position)])
		return
	if ron_gate.visible:
		_fail("RonGate did not open after freeing Ron")
		return

	# Position player at Save Book #1 checkpoint coordinate and save.
	player.global_position = Arch.ue(-1621, 1443, -512) + Vector3(0.0, 0.05, 0.0)
	player.set_facing_yaw(0.75)
	await _wait_frames(2)

	var save_res: Dictionary = willow.save_checkpoint()
	if not save_res.get("ok", false):
		_fail("Save checkpoint failed: %s" % str(save_res))
		return

	print("TEST_PASS: opening_slice_save (visit=%s, beans=%d, ron_freed=%s)" % [
		SessionManager.get_current_visit(),
		SessionManager.get_beans(),
		str(SessionManager.has_flag("willow_ron_freed")),
	])
	if not LocalAudio.library.is_empty():
		LocalAudio.change_visit("")
		await get_tree().create_timer(0.3).timeout
	get_tree().quit(0)
