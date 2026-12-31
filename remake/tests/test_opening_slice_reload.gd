extends Node

## M2 Opening Slice Phase 2 (Fresh process restart):
## Startup -> verify Slot 0 occupied -> test Overwrite confirmation & Cancel
## -> Load Slot 0 -> verify Adv1Willow restores directly in walking mode with
## saved position, Ron freed / RonGate open, and unique bean not respawned.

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
	SessionManager.transition_to_visit("Startup")
	await get_tree().scene_changed
	await _wait_frames(3)
	var menu := get_tree().current_scene

	if not SessionManager.is_slot_occupied(0):
		_fail("Expected Slot 0 to be occupied after restart")
		return

	# 1. Verify New Game on occupied Slot 0 requires overwrite confirmation and Cancel preserves save.
	var overwrite_check: String = menu.request_new_game_in_slot(0)
	if overwrite_check != "needs_confirmation":
		_fail("Expected overwrite confirmation on occupied Slot 0, got %s" % overwrite_check)
		return
	menu.cancel_overwrite()
	if not SessionManager.is_slot_occupied(0):
		_fail("Canceling overwrite must preserve Slot 0")
		return

	# 2. Load Slot 0.
	var load_res: Dictionary = menu.request_load_slot(0)
	if not load_res.get("ok", false):
		_fail("Failed to load Slot 0: %s" % str(load_res))
		return
	await get_tree().scene_changed
	await _wait_frames(4)

	if SessionManager.get_current_visit() != "Adv1Willow":
		_fail("Expected loaded visit Adv1Willow, got %s" % SessionManager.get_current_visit())
		return

	var willow := get_tree().current_scene
	var player: PlayerController = willow.get_node("Player")
	var ron_gate: StaticBody3D = willow.get_node("Movers/RonGate")

	if willow.control_state != "walking" or not player.controls_enabled:
		_fail("Reloaded Adv1Willow must restore directly in walking state, got %s" % willow.control_state)
		return

	var expected_pos := Arch.ue(-1621, 1443, -512) + Vector3(0.0, 0.05, 0.0)
	if player.global_position.distance_to(expected_pos) > 0.25:
		_fail("Restored player position mismatch: expected %s, got %s" % [str(expected_pos), str(player.global_position)])
		return

	if ron_gate.visible or not SessionManager.has_flag("willow_gate_unlocked") or not SessionManager.has_flag("willow_ron_freed"):
		_fail("RonGate / willow_ron_freed state was not preserved across save/reload")
		return

	if SessionManager.get_beans() != 1:
		_fail("Expected 1 bean restored, got %d" % SessionManager.get_beans())
		return

	if willow.get_node_or_null("Collectibles/Bean01") != null:
		_fail("Collected unique item willow_bean_01 respawned after reload!")
		return

	print("TEST_PASS: opening_slice_reload (pos=%s, beans=%d, ron_freed=%s)" % [
		str(player.global_position),
		SessionManager.get_beans(),
		str(SessionManager.has_flag("willow_ron_freed")),
	])
	if not LocalAudio.library.is_empty():
		LocalAudio.change_visit("")
		await get_tree().create_timer(0.3).timeout
	get_tree().quit(0)
