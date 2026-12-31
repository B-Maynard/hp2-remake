extends Node

## M3 Repeatable Production integration test:
## - Multi-phase Whomping Willow encounter (windup guard, phase death/retry, single victory -> Entryhall_hub)
## - Hub travel & spell gate (`ChallengeRictusempra` locked until `LessonRictusempra` passed)
## - Lesson threshold fail -> retry -> pass unlocking Rictusempra
## - Full modular-kit Challenge (4 stars, Gold grade, house points, return to hub)
## - Early Duel01 (deflect, spells, win, rematch, return to hub)
## - Early QuidditchPractice (ring + Snitch catch, score 160, return to hub)
## - Unlocks survive travel, death/respawn, and save/reload

func _ready() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	push_error("TEST_FAIL: " + msg)
	print("TEST_FAIL: " + msg)
	get_tree().quit(1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _advance_boss_to_vulnerable(boss_scene: Node) -> void:
	var guard := 0
	while str(boss_scene.boss_state.get("window", "")) != "vulnerable" and guard < 40:
		boss_scene.step_boss_time(0.25)
		guard += 1


func _run() -> void:
	SessionManager.start_new_game(1)
	await get_tree().scene_changed
	SessionManager.transition_to_visit("WillowBoss")
	await get_tree().scene_changed
	await _wait_frames(4)

	# 1. Multi-phase Whomping Willow encounter.
	var boss := get_tree().current_scene
	var guarded: Dictionary = boss.strike_weakpoint(20)
	if guarded.get("accepted", false):
		_fail("Boss must reject hits outside vulnerable window")
		return

	_advance_boss_to_vulnerable(boss)
	var p1: Dictionary = boss.strike_weakpoint(20)
	if not p1.get("phase_advanced", false) or int(p1.get("phase", 0)) != 2:
		_fail("Expected Phase 1 -> Phase 2 advance, got %s" % str(p1))
		return

	# Simulate player death during Phase 2 -> retry preserves Phase 2 boundary and existing unlocks.
	SessionManager.set_flag_once("willow_gate_unlocked")
	var death: Dictionary = boss.simulate_player_hit(100)
	if str(death.get("outcome", "")) != "defeated":
		_fail("Expected fatal hit outcome defeated, got %s" % str(death))
		return
	if int(boss.boss_state.get("phase", 0)) != 2:
		_fail("Death retry must keep Phase 2 boundary, got %s" % str(boss.boss_state))
		return
	if SessionManager.get_health() != SessionManager.get_max_health():
		_fail("Player health should be restored after retry")
		return

	# Finish Phases 2 and 3 -> single victory transition to Entryhall_hub.
	_advance_boss_to_vulnerable(boss)
	boss.strike_weakpoint(20)
	_advance_boss_to_vulnerable(boss)
	var p3: Dictionary = boss.strike_weakpoint(20)
	if not p3.get("victory_triggered", false):
		_fail("Expected Phase 3 defeat to trigger victory, got %s" % str(p3))
		return
	await get_tree().scene_changed
	await _wait_frames(4)

	if SessionManager.get_current_visit() != "Entryhall_hub":
		_fail("Expected victory transition into Entryhall_hub, got %s" % SessionManager.get_current_visit())
		return
	if not SessionManager.has_flag("willow_boss_defeated"):
		_fail("Missing willow_boss_defeated flag")
		return

	# 2. Hub portal gating before vs after LessonRictusempra.
	var hub := get_tree().current_scene
	var ch_portal: PortalTrigger = hub.get_portal("PortalChallenge")
	if ch_portal.is_unlocked():
		_fail("Challenge portal must stay locked until Rictusempra is learned")
		return

	if not hub.get_portal("PortalLesson").activate_portal():
		_fail("Failed to travel to LessonRictusempra")
		return
	await get_tree().scene_changed
	await _wait_frames(4)

	# 3. Lesson threshold check: below threshold fails, retry + pass unlocks Rictusempra.
	var lesson := get_tree().current_scene
	for _i in range(4):
		lesson.submit_prompt_accuracy(0.52)
	if SessionManager.bridge.has_spell("rictusempra"):
		_fail("Rictusempra should not unlock when score is below threshold")
		return
	lesson.retry_lesson()
	for _i in range(4):
		lesson.submit_prompt_accuracy(0.95)
	if not SessionManager.bridge.has_spell("rictusempra"):
		_fail("Rictusempra should be unlocked after passing lesson")
		return

	# Return to hub and confirm Challenge portal is now unlocked.
	SessionManager.transition_to_visit("Entryhall_hub")
	await get_tree().scene_changed
	await _wait_frames(4)
	hub = get_tree().current_scene
	ch_portal = hub.get_portal("PortalChallenge")
	if not ch_portal.is_unlocked():
		_fail("Challenge portal should be unlocked after learning Rictusempra")
		return
	ch_portal.activate_portal()
	await get_tree().scene_changed
	await _wait_frames(4)

	# 4. Complete ChallengeRictusempra with all 4 stars (Gold = +30 house points).
	var ch := get_tree().current_scene
	for star_name in ["Star01", "Star02", "Star03", "Star04"]:
		var star: ChallengeStar = ch.get_node("Stars/" + star_name)
		if not star.collect_now():
			_fail("Failed to collect %s" % star_name)
			return
	var ch_res: Dictionary = ch.finish_and_return_to_hub()
	if str(ch_res.get("grade", "")) != "gold" or int(ch_res.get("points", 0)) != 30:
		_fail("Expected Gold grade (+30 pts), got %s" % str(ch_res))
		return
	await get_tree().scene_changed
	await _wait_frames(4)
	if SessionManager.get_current_visit() != "Entryhall_hub":
		_fail("Expected return to Entryhall_hub after challenge")
		return

	# 5. Early Duel01 prototype: shield deflection, Mimblewimble, victory, rematch, return.
	SessionManager.transition_to_visit("Duel01")
	await get_tree().scene_changed
	await _wait_frames(4)
	var duel := get_tree().current_scene
	duel.step_duel(1.1)
	duel.raise_shield()
	duel.step_duel(0.4)
	duel.cast_duel_spell("mimblewimble")
	duel.cast_duel_spell("rictusempra")
	var win_res: Dictionary = duel.cast_duel_spell("rictusempra")
	if str(win_res.get("status", "")) != "player_won":
		_fail("Expected Duel01 victory, got %s" % str(win_res))
		return
	duel.start_rematch()
	if str(duel.duel_state.get("status", "")) != "active":
		_fail("Expected Duel01 rematch to reset status to active")
		return

	# 6. Early QuidditchPractice prototype: ring + Snitch catch (+25 house points, score 160).
	SessionManager.transition_to_visit("QuidditchPractice")
	await get_tree().scene_changed
	await _wait_frames(4)
	var quid := get_tree().current_scene
	var catch_res: Dictionary = quid.catch_snitch_test_helper()
	if not catch_res.get("snitch_caught", false) or int(catch_res.get("player_score", 0)) != 160:
		_fail("Expected Snitch catch with score 160, got %s" % str(catch_res))
		return

	# 7. Return to hub, verify unlocks survive death & save/reload.
	SessionManager.transition_to_visit("Entryhall_hub")
	await get_tree().scene_changed
	await _wait_frames(4)
	SessionManager.bridge.damage_player_json(100)
	SessionManager.bridge.respawn_player()
	var save_res := SessionManager.save_game("Entryhall_hub", Vector3(2.0, 0.05, 3.0), 0.5)
	if not save_res.get("ok", false):
		_fail("Failed to save hub state: %s" % str(save_res))
		return
	var load_res := SessionManager.load_slot(1)
	if not load_res.get("ok", false):
		_fail("Failed to reload hub slot 1: %s" % str(load_res))
		return
	await get_tree().scene_changed
	await _wait_frames(3)

	var total_pts: int = SessionManager.bridge.get_house_points()
	if not SessionManager.bridge.has_spell("rictusempra") or total_pts != 70:
		_fail("Unlocks/points lost across death or save/reload (has_rict=%s, pts=%d)" % [
			str(SessionManager.bridge.has_spell("rictusempra")), total_pts
		])
		return

	print("TEST_PASS: m3_production_loop (boss=defeated, spell=rictusempra, challenge=gold, duel=won, quidditch=160, house_points=%d)" % total_pts)
	get_tree().quit(0)
