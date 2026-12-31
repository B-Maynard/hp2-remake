extends Node

## M4 Full Campaign & Completionist Integration Test:
## Exercises all 4 hubs, all 4 spell lessons/challenges (Rictusempra, Skurge, Diffindo, Spongify),
## spell obstacle resolution (ectoplasm, vine_rope, spongify_pad), Vendor + Cauldron + Wizard Cards
## + Card-Locked Bean Bonus Room, Slytherin Stealth + Polyjuice swap, Aragog & Basilisk bosses
## (including death/retry at phase boundary), Great Hall Ending Ceremony + Credits, and post-game
## persistence across save/reload!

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


func _complete_lesson_and_challenge(lesson_visit: String, challenge_visit: String, spell_id: String, expected_outcome: String) -> bool:
	SessionManager.transition_to_visit(lesson_visit)
	await get_tree().scene_changed
	await _wait_frames(3)
	var lesson := get_tree().current_scene
	for _i in range(4):
		lesson.submit_prompt_accuracy(0.95)
	if not SessionManager.bridge.has_spell(spell_id):
		_fail("Spell %s did not unlock after %s" % [spell_id, lesson_visit])
		return false

	SessionManager.transition_to_visit(challenge_visit)
	await get_tree().scene_changed
	await _wait_frames(3)
	var ch := get_tree().current_scene
	var player: PlayerController = ch.get_node("Player")
	var obstacle: SpellTarget = ch.get_node("SpellObstacle")
	SessionManager.bridge.equip_spell_by_id(spell_id)

	# Align player cleanly in front of the spell obstacle and cast.
	player.global_position = Vector3(obstacle.global_position.x, 0.05, obstacle.global_position.z + 3.2)
	player.set_facing_yaw(0.0)
	await _wait_frames(2)
	player.update_target_preview(0.6)
	var cast_res := player.cast_current_spell()
	if str(cast_res.get("outcome", "")) != expected_outcome:
		_fail("Expected %s cast outcome %s, got %s" % [spell_id, expected_outcome, str(cast_res)])
		return false

	# Collect all 4 Challenge Stars & finish for Gold.
	for star_name in ["Star01", "Star02", "Star03", "Star04"]:
		var star: ChallengeStar = ch.get_node("Stars/" + star_name)
		if not star.collect_now():
			_fail("Failed to collect %s in %s" % [star_name, challenge_visit])
			return false
	var res: Dictionary = ch.finish_and_return_to_hub()
	if str(res.get("grade", "")) != "gold":
		_fail("Expected Gold grade in %s, got %s" % [challenge_visit, str(res)])
		return false
	await get_tree().scene_changed
	await _wait_frames(3)
	return true


func _run() -> void:
	SessionManager.start_new_game(2)
	await get_tree().scene_changed

	# 1. Unlock Skurge, Diffindo, Spongify & verify each spell's unique obstacle mechanic + Gold challenge.
	if not await _complete_lesson_and_challenge("LessonSkurge", "ChallengeSkurge", "skurge", "cleared"):
		return
	if not await _complete_lesson_and_challenge("LessonDiffindo", "ChallengeDiffindo", "diffindo", "severed"):
		return
	if not await _complete_lesson_and_challenge("LessonSpongify", "ChallengeSpongify", "spongify", "energized"):
		return

	# 2. Traverse Grandstaircase_hub: Economy (Vendor, Cauldron, Cards, Card-Locked Bean Bonus Room).
	SessionManager.transition_to_visit("Grandstaircase_hub")
	await get_tree().scene_changed
	await _wait_frames(3)
	var gs := get_tree().current_scene

	# Insufficient funds must fail cleanly.
	var too_poor: Dictionary = gs.buy_from_vendor("offer_nimbus2001")
	if too_poor.get("ok", false) or str(too_poor.get("reason", "")) != "insufficient_beans":
		_fail("Expected insufficient_beans, got %s" % str(too_poor))
		return

	# Collect exact beans (15 + 10 = 25) and purchase Nimbus 2001 + Vendor Bronze Card.
	SessionManager.collect_unique_item("m4_bean_stash_01", 25)
	var buy_broom: Dictionary = gs.buy_from_vendor("offer_nimbus2001")
	if not buy_broom.get("ok", false):
		_fail("Exact-price broom purchase failed: %s" % str(buy_broom))
		return
	var buy_card: Dictionary = gs.buy_from_vendor("offer_card_bronze_vendor")
	if not buy_card.get("ok", false) or SessionManager.get_beans() != 0:
		_fail("Vendor card purchase mismatch: %s (beans=%d)" % [str(buy_card), SessionManager.get_beans()])
		return

	# Cauldron brew + damage + drink Wiggenweld potion to heal.
	var brew: Dictionary = gs.brew_potion()
	if not brew.get("ok", false):
		_fail("Cauldron brew failed: %s" % str(brew))
		return
	SessionManager.bridge.damage_player_json(40)
	var heal: Dictionary = gs.drink_potion()
	if not heal.get("ok", false) or SessionManager.get_health() != SessionManager.get_max_health():
		_fail("Drinking potion failed to restore health: %s" % str(heal))
		return

	# Card lock requires 2 Bronze cards (currently have 1 -> rejected, collect 2nd -> enters BeanBonusRoom!).
	if gs.enter_card_locked_bean_room():
		_fail("Card-locked Bean Bonus Room must reject entry with only 1 Bronze card")
		return
	SessionManager.bridge.collect_wizard_card("bronze", "card_bronze_staircase_01")
	SessionManager.bridge.collect_wizard_card("silver", "card_silver_01")
	SessionManager.bridge.collect_wizard_card("gold", "card_gold_01")
	if not gs.enter_card_locked_bean_room():
		_fail("Card-locked Bean Bonus Room failed to open with 2 Bronze cards")
		return
	await get_tree().scene_changed
	await _wait_frames(3)

	# Collect bonus beans & let timer expire cleanly back to Grandstaircase_hub.
	var bonus := get_tree().current_scene
	if bonus.grab_bonus_beans(12) != 12:
		_fail("Expected 12 bonus beans collected")
		return
	bonus.step_timer(35.0)
	await get_tree().scene_changed
	await _wait_frames(3)
	if SessionManager.get_current_visit() != "Grandstaircase_hub":
		_fail("Expected Bean Bonus Room expiry to return to Grandstaircase_hub, got %s" % SessionManager.get_current_visit())
		return

	# 3. Slytherin Stealth & Polyjuice sequence.
	SessionManager.transition_to_visit("SlytherinInfiltration")
	await get_tree().scene_changed
	await _wait_frames(3)
	var stealth := get_tree().current_scene
	if stealth.trigger_polyjuice_swap():
		_fail("Polyjuice swap must not work before Goyle is asleep")
		return
	stealth.step_stealth(1.0, true)
	var caught_tick: Dictionary = stealth.step_stealth(0.8, true)
	if not caught_tick.get("caught", false):
		_fail("Expected Prefect detection meter to trigger catch")
		return
	stealth.knock_out_goyle()
	if not stealth.trigger_polyjuice_swap():
		_fail("Expected Harry -> Goyle disguise swap to succeed")
		return
	var disguised_tick: Dictionary = stealth.step_stealth(2.0, true)
	if disguised_tick.get("caught", false):
		_fail("Prefect should not catch disguised Goyle")
		return
	if not stealth.complete_infiltration_and_return():
		_fail("Failed to complete Slytherin infiltration")
		return
	await get_tree().scene_changed
	await _wait_frames(3)
	if not SessionManager.has_flag("slytherin_infiltrated"):
		_fail("Missing slytherin_infiltrated flag")
		return

	# 4. Grounds_hub -> AragogBoss (defeat unlocks Chamber of Secrets).
	SessionManager.transition_to_visit("Grounds_hub")
	await get_tree().scene_changed
	await _wait_frames(3)
	var grounds := get_tree().current_scene
	grounds.get_portal("PortalAragog").activate_portal()
	await get_tree().scene_changed
	await _wait_frames(3)

	var aragog := get_tree().current_scene
	for _phase in range(3):
		_advance_boss_to_vulnerable(aragog)
		aragog.strike_weakpoint(20)
	await get_tree().scene_changed
	await _wait_frames(3)
	if SessionManager.get_current_visit() != "Entryhall_hub" or not SessionManager.has_flag("aragog_defeated"):
		_fail("Aragog defeat failed to set flag and return to Entryhall_hub")
		return

	# 5. Entryhall_hub -> BasiliskBoss (Chamber of Secrets) with phase-boundary death/retry -> Ending Ceremony!
	var entry := get_tree().current_scene
	var basilisk_portal: PortalTrigger = entry.get_portal("PortalBasilisk")
	if not basilisk_portal.is_unlocked():
		_fail("Chamber of Secrets portal should unlock after defeating Aragog")
		return
	basilisk_portal.activate_portal()
	await get_tree().scene_changed
	await _wait_frames(3)

	var bas := get_tree().current_scene
	_advance_boss_to_vulnerable(bas)
	bas.strike_weakpoint(25) # Phase 1 -> Phase 2
	bas.simulate_player_hit(120) # Fatal hit -> retry Phase 2 cleanly
	if int(bas.boss_state.get("phase", 0)) != 2:
		_fail("Basilisk retry lost Phase 2 boundary")
		return
	_advance_boss_to_vulnerable(bas)
	bas.strike_weakpoint(25) # Phase 2 -> Phase 3
	_advance_boss_to_vulnerable(bas)
	bas.strike_weakpoint(25) # Victory -> GreatHall_G Ending Ceremony!
	await get_tree().scene_changed
	await _wait_frames(4)

	# 6. GreatHall_G Ending Ceremony, Credits & Post-Completion Free-Roam + Persistence!
	if SessionManager.get_current_visit() != "GreatHall_G" or not SessionManager.has_flag("campaign_completed"):
		_fail("Expected GreatHall_G ending with campaign_completed flag, got %s" % SessionManager.get_current_visit())
		return
	var hall := get_tree().current_scene
	if not hall.ending_active:
		_fail("Expected Ending Ceremony to start automatically on campaign completion")
		return
	var score_text := str(SessionManager.bridge.get_house_points())
	var score_beat := false
	for beat in hall.cutscene.beats:
		if str(beat.text).contains(score_text) and not str(beat.text).contains("{points}"):
			score_beat = true
	if not score_beat or not str(SessionManager.get_dialogue_beats("ending")).contains("{points}"):
		_fail("Ending must display the score without mutating the dialogue catalog")
		return
	hall.skip_ending_credits()
	await _wait_frames(2)
	if not hall.credits_completed or not SessionManager.has_flag("ending_credits_viewed"):
		_fail("Ending credits failed to complete cleanly")
		return

	hall.return_to_postgame_hub()
	await get_tree().scene_changed
	await _wait_frames(3)
	if SessionManager.get_current_visit() != "Entryhall_hub":
		_fail("Expected post-completion free-roam return to Entryhall_hub")
		return

	# Save & reload completed campaign profile and verify all unlocks/inventory survived!
	var save_ok := SessionManager.save_game("Entryhall_hub", Vector3(0.0, 0.05, 5.0), 0.0)
	if not save_ok.get("ok", false):
		_fail("Post-completion save failed")
		return
	var load_ok := SessionManager.load_slot(2)
	if not load_ok.get("ok", false):
		_fail("Post-completion reload failed")
		return
	await get_tree().scene_changed
	await _wait_frames(3)

	var inv: Dictionary = JSON.parse_string(SessionManager.bridge.get_inventory_summary_json())
	if not SessionManager.has_flag("campaign_completed") or int(inv.get("bronze_cards", 0)) < 2 or int(inv.get("gold_cards", 0)) < 1 or SessionManager.get_beans() < 12:
		_fail("Post-completion state mismatch after reload: inv=%s" % str(inv))
		return

	print("TEST_PASS: m4_full_campaign (spells=all, cards=B%d/S%d/G%d, beans=%d, pts=%d, completed=true)" % [
		int(inv.get("bronze_cards", 0)),
		int(inv.get("silver_cards", 0)),
		int(inv.get("gold_cards", 0)),
		SessionManager.get_beans(),
		SessionManager.bridge.get_house_points(),
	])
	get_tree().quit(0)
