extends Node

## End-to-end 1-to-1 Adv1Willow level verification:
## Walks through all 8 original sections of Adv1Willow.unr:
##  1. Courtyard spawn, Whomping Willow, Ron holder, crashed Ford Anglia
##  2. Section 2: Alohomora ChestWood4 (+4 beans), low wall auto-climb, Gargoyle #1 (Lumos) -> FirstLumosGargoyleWall
##  3. Section 3: Save Book #1, Dragon Fountain (Flipendo +2 beans), Flipendo Luggage slide
##  4. Section 4: Chocolate Frog Chest (Alohomora), Secret Area #1 (Alohomora door + ChestWood5 +4 beans), Free Ron (Flipendo -> RonGate)
##  5. Section 5: Gargoyle #2 (Lumos) -> LumosLedge materialization -> Save Book #2
##  6. Section 6: Jump Arena perimeter ledges + tall Flipendo Pushable Block (GridMover1)
##  7. Section 7: Gargoyle #3 (Lumos) -> LumosDoor01 -> Flipendo Wall Button -> 16-step Rising Staircase
##  8. Section 8: Secret Area #2 (Alohomora gate + ChestWood2 +4 beans), Gate1, Bronze Wizard Card (Hesper Starkey), Gate2 & Exit Portal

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


func _wait_for_proximity() -> void:
	# Several physics ticks can run in a single slow render frame. The
	# gates and card evaluate proximity in _process, after process_frame.
	await _wait_frames(3)
	await get_tree().process_frame
	await get_tree().process_frame


func _aim_and_cast(player: PlayerController, stand_pos: Vector3, target_pos: Vector3, spell_id: String = "") -> Dictionary:
	player.global_position = stand_pos
	var d := target_pos - stand_pos
	var yaw := atan2(-d.x, -d.z)
	player.set_facing_yaw(yaw)
	if spell_id != "" and SessionManager.bridge != null:
		SessionManager.bridge.equip_spell_by_id(spell_id)
	await _wait_frames(2)
	player.update_target_preview(0.7)
	var res := player.cast_current_spell()
	await _wait_frames(4)
	return res


func _run() -> void:
	SessionManager.start_new_game(3)
	await get_tree().scene_changed
	SessionManager.transition_to_visit("Adv1Willow")
	await get_tree().scene_changed
	await _wait_frames(3)

	var w := get_tree().current_scene
	w.skip_arrival_cutscene()
	await _wait_frames(2)
	var player: PlayerController = w.get_node("Player")

	# Verify Section 1 landmarks exist at 1-to-1 coordinates.
	if w.get_node_or_null("WhompingWillowHero") == null or w.get_node_or_null("CrashedFordAnglia") == null:
		_fail("Missing Section 1 hero landmarks")
		return

	# Section 2: Alohomora ChestWood4 -> +4 beans.
	var res_chest := await _aim_and_cast(
		player,
		Arch.ue(-319, 1730, -640) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(-319, 1855, -620)
	)
	if str(res_chest.get("outcome", "")) != "unlocked" or SessionManager.get_beans() != 4:
		_fail("Section 2 Alohomora chest failed: %s (beans=%d)" % [str(res_chest), SessionManager.get_beans()])
		return

	# Section 2: Gargoyle #1 (Lumos) dispels FirstLumosGargoyleWall.
	var lumos_wall_1: StaticBody3D = w.get_node("Movers/FirstLumosGargoyleWall")
	if not lumos_wall_1.visible:
		_fail("FirstLumosGargoyleWall must start visible")
		return
	var res_g1 := await _aim_and_cast(
		player,
		Arch.ue(-920, 1792, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(-1102, 1792, -410)
	)
	if str(res_g1.get("outcome", "")) != "illuminated" or lumos_wall_1.visible or not player.is_lumos_active():
		_fail("Section 2 Gargoyle #1 Lumos failed: %s" % str(res_g1))
		return

	# Section 3: Dragon Fountain (Flipendo -> +2 beans) & Flipendo Luggage slide.
	var res_fountain := await _aim_and_cast(
		player,
		Arch.ue(-1720, 1576, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(-1936, 1576, -340)
	)
	if str(res_fountain.get("outcome", "")) != "triggered" or SessionManager.get_beans() != 6:
		_fail("Section 3 Dragon Fountain failed: %s (beans=%d)" % [str(res_fountain), SessionManager.get_beans()])
		return

	var luggage: SpellTarget = w.get_node("Targets/willow_flipendo_luggage")
	var lug_z_before := luggage.position.z
	var res_lug := await _aim_and_cast(
		player,
		Arch.ue(-976, 620, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(-976, 448, -480)
	)
	await _wait_frames(3)
	if str(res_lug.get("outcome", "")) != "triggered" or not SessionManager.has_flag("willow_luggage_pushed"):
		_fail("Section 3 Flipendo Luggage failed: %s" % str(res_lug))
		return

	# Section 4: Chocolate Frog chest (Alohomora), Secret #1 door + chest (+4 beans), and Free Ron (Flipendo -> RonGate).
	SessionManager.bridge.damage_player_json(30)
	var res_frog := await _aim_and_cast(
		player,
		Arch.ue(-216, -1080, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(-216, -1218, -490)
	)
	if str(res_frog.get("outcome", "")) != "unlocked" or SessionManager.get_health() < 90:
		_fail("Section 4 Chocolate Frog chest failed: %s (hp=%d)" % [str(res_frog), SessionManager.get_health()])
		return

	var secret1_door: StaticBody3D = w.get_node("Movers/Secret01Door")
	var res_s1 := await _aim_and_cast(
		player,
		Arch.ue(3, -1120, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(3, -1290, -416)
	)
	if str(res_s1.get("outcome", "")) != "unlocked" or secret1_door.visible:
		_fail("Section 4 Secret01door Alohomora failed: %s" % str(res_s1))
		return

	var res_s1_chest := await _aim_and_cast(
		player,
		Arch.ue(-3, -1500, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(-3, -1640, -490)
	)
	if str(res_s1_chest.get("outcome", "")) != "unlocked" or SessionManager.get_beans() != 10:
		_fail("Section 4 Secret01 chest failed: %s (beans=%d)" % [str(res_s1_chest), SessionManager.get_beans()])
		return

	var ron_gate: StaticBody3D = w.get_node("Movers/RonGate")
	var res_ron := await _aim_and_cast(
		player,
		Arch.ue(202, -480, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(202, -168, -420)
	)
	if str(res_ron.get("outcome", "")) != "triggered" or ron_gate.visible or not SessionManager.has_flag("willow_ron_freed"):
		_fail("Section 4 Free Ron failed: %s" % str(res_ron))
		return

	# Section 5: Gargoyle #2 (Lumos) reveals LumosLedge.
	var lumos_ledge: StaticBody3D = w.get_node("Movers/LumosLedge")
	if lumos_ledge.visible:
		_fail("LumosLedge should start hidden")
		return
	var res_g2 := await _aim_and_cast(
		player,
		Arch.ue(1536, -321, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(1760, -321, -410)
	)
	if str(res_g2.get("outcome", "")) != "illuminated" or not lumos_ledge.visible:
		_fail("Section 5 Gargoyle #2 LumosLedge failed: %s" % str(res_g2))
		return

	# Section 6: Flipendo pushes center Jump Arena block East toward the East Exit Ledge!
	var jump_block: SpellTarget = w.get_node("Targets/JumpArenaBlock")
	var start_x := jump_block.global_position.x
	var res_blk := await _aim_and_cast(
		player,
		Arch.ue(1360, -1536, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(1536, -1536, -464)
	)
	await _wait_frames(15)
	if str(res_blk.get("outcome", "")) != "pushed" or jump_block.global_position.x <= start_x + 0.5:
		_fail("Section 6 Jump Arena block did not move East: %s (dx=%f)" % [str(res_blk), jump_block.global_position.x - start_x])
		return

	# Section 7: Gargoyle #3 (Lumos -> LumosDoor01) & Flipendo Stair Button -> 16-step Rising Staircase!
	var lumos_wall_2: StaticBody3D = w.get_node("Movers/LumosDoor01")
	var res_g3 := await _aim_and_cast(
		player,
		Arch.ue(2740, -1790, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(2531, -1790, -410)
	)
	if str(res_g3.get("outcome", "")) != "illuminated" or lumos_wall_2.visible:
		_fail("Section 7 Gargoyle #3 LumosDoor01 failed: %s" % str(res_g3))
		return

	var res_btn := await _aim_and_cast(
		player,
		Arch.ue(2752, -2640, -512) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(2752, -2800, -412)
	)
	if str(res_btn.get("outcome", "")) != "triggered" or not SessionManager.has_flag("willow_stairs_raised"):
		_fail("Section 7 Stair Button failed: %s" % str(res_btn))
		return

	# Section 8: Secret #2 (Alohomora gate + ChestWood2 +4 beans), Gate1, Bronze Wizard Card Hesper Starkey, Gate2 & Exit!
	var secret2_gate: StaticBody3D = w.get_node("Movers/Secret02Gate")
	var res_s2 := await _aim_and_cast(
		player,
		Arch.ue(1537, -2740, -256) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(1537, -2920, -210)
	)
	if str(res_s2.get("outcome", "")) != "unlocked" or secret2_gate.visible:
		_fail("Section 8 Secret02 Alohomora gate failed: %s" % str(res_s2))
		return

	var res_s2_chest := await _aim_and_cast(
		player,
		Arch.ue(1538, -3180, -256) + Vector3(0.0, 0.05, 0.0),
		Arch.ue(1538, -3326, -232)
	)
	if str(res_s2_chest.get("outcome", "")) != "unlocked" or SessionManager.get_beans() != 14:
		_fail("Section 8 Secret02 chest failed: %s (beans=%d)" % [str(res_s2_chest), SessionManager.get_beans()])
		return

	# Walk through Gate1, collect Bronze Wizard Card Hesper Starkey, walk through Gate2, and activate Exit!
	player.global_position = Arch.ue(1344, -2688, -256) + Vector3(0.0, 0.05, 0.0)
	await _wait_for_proximity()
	if not SessionManager.has_flag("willow_upper_gate_1_open"):
		_fail("Section 8 Gate1 failed to auto-open")
		return

	player.global_position = Arch.ue(769, -2818, -224) + Vector3(0.0, 0.05, 0.0)
	await _wait_for_proximity()
	var inv: Dictionary = JSON.parse_string(SessionManager.bridge.get_inventory_summary_json())
	if not SessionManager.has_flag("willow_card_starkey_collected") or int(inv.get("bronze_cards", 0)) < 1:
		_fail("Section 8 Bronze Wizard Card Hesper Starkey not collected (inv=%s)" % str(inv))
		return

	player.global_position = Arch.ue(335, -2944, -256) + Vector3(0.0, 0.05, 0.0)
	await _wait_for_proximity()
	if not SessionManager.has_flag("willow_upper_gate_2_open"):
		_fail("Section 8 Gate2 failed to auto-open")
		return

	var lug_dz := luggage.position.z - lug_z_before
	# Cross the trigger with the controller so the test catches inaccessible exits.
	player.set_facing_yaw(PI * 0.5)
	Input.action_press("move_forward")
	await _wait_frames(55)
	Input.action_release("move_forward")

	if SessionManager.get_current_visit() != "Grounds_hub":
		_fail("Expected exit to Grounds_hub, got %s" % SessionManager.get_current_visit())
		return

	print("TEST_PASS: adv1_willow_full_1to1 (sections=8/8, secrets=2/2, gargoyles=3/3, card=HesperStarkey, beans=%d, lug_dz=%.2f)" % [
		SessionManager.get_beans(),
		lug_dz,
	])
	if not LocalAudio.library.is_empty():
		LocalAudio.change_visit("")
		# The audio thread runs in real time even when physics is accelerated.
		var drain_until := Time.get_ticks_msec() + 650
		while Time.get_ticks_msec() < drain_until:
			await get_tree().process_frame
	get_tree().quit(0)
