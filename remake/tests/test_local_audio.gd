extends Node

# Optional integration test. Requires an external library, never a retail fixture.
func _ready() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("TEST_FAIL: " + message)
	get_tree().quit(1)


func _run() -> void:
	var saves := OS.get_environment("HP2_REMAKE_SAVE_DIR")
	if not saves.is_absolute_path() or SessionManager.is_slot_occupied(0) or SessionManager.is_slot_occupied(1):
		_fail("Use a disposable save directory with empty slots")
		return
	if LocalAudio.library.is_empty():
		_fail("No local audio library")
		return
	SessionManager.transition_to_visit("Startup")
	await get_tree().scene_changed
	if not LocalAudio.music.playing or LocalAudio.voice.playing:
		_fail("Title music failed")
		return
	LocalAudio.effect("menu_click")
	if not LocalAudio.effects[0].playing:
		_fail("No menu effect")
		return
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Dialogue"), capture)
	if not SessionManager.start_new_game(0):
		_fail("Could not begin opening")
		return
	var locale := TranslationServer.get_locale().get_slice("_", 0)
	var expect_models := "--expect-opening" in OS.get_cmdline_user_args()
	var count := 0
	var max_lines := 0
	for size in [22, 11, 4]:
		await get_tree().scene_changed
		var scene := get_tree().current_scene
		var player: CutscenePlayer = scene.get_node("CutscenePlayer")
		var hud: GameHud = scene.get_node("GameHud")
		player.set_process(false)
		var opening := scene.get_node_or_null("Opening")
		if expect_models and not opening:
			_fail("Missing local models for " + SessionManager.get_current_visit())
			return
		if expect_models:
			var cast_error := _cast_error(opening)
			if not cast_error.is_empty():
				_fail(cast_error)
				return
		if player.beats.size() != size or not LocalAudio.music.playing or not LocalAudio.ambience.playing:
			_fail("Missing scene audio in " + SessionManager.get_current_visit())
			return
		if count == 0:
			# Discard pre-dialogue silence accumulated while importing local models.
			capture.clear_buffer()
			await get_tree().create_timer(0.65).timeout
			var peak := 0.0
			for sample in capture.get_buffer(capture.get_frames_available()):
				peak = maxf(peak, absf(sample.x))
			if peak < 0.001:
				_fail("Silent dialogue bus")
				return
		for beat in player.beats:
			await get_tree().process_frame
			await get_tree().process_frame
			if expect_models:
				if opening.cue != player.beat_index or not opening.camera.current or not opening.voiced:
					_fail("Shot out of sync at " + beat.voice)
					return
				var blocking_error := _blocking_error(opening)
				if not blocking_error.is_empty():
					_fail(blocking_error)
					return
				for fraction in [0.0, 0.15, 0.5, 0.85, 0.99]:
					player.beat_elapsed = beat.duration * fraction
					opening._process(0.0)
					if size == 22 and player.beat_index in [16, 17] and not _diary_held(opening):
						_fail("Diary lost contact at %s, %.2f" % [beat.voice, fraction])
						return
					if not opening.camera.global_transform.is_finite():
						_fail("Invalid camera transform at " + beat.voice)
						return
				player.beat_elapsed = 0.0
				if size == 22:
					if not opening.street.is_visible_in_tree() or not opening.street.has_node("bedroomshag_PD"):
						_fail("Missing PC scenery for " + beat.voice)
						return
				elif size == 11:
					if not opening.car.get_node("Ron").visible or not opening.car.get_node("Harry").visible:
						_fail("Missing Ford passengers")
						return
				elif not opening.tree.visible or not opening.ron.visible or opening.driver.visible:
					_fail("Missing branch or duplicate player during crash")
					return
			var label := hud._subtitle_label
			if not beat.voice.begins_with(locale + "/") or not LocalAudio.voice.playing:
				_fail("Missing voice " + beat.voice)
				return
			if absf(LocalAudio.voice.stream.get_length() + 0.15 - beat.duration) > 0.001:
				_fail("Recording duration mismatch " + beat.voice)
				return
			if beat.text.is_empty():
				if hud._subtitle_panel.visible:
					_fail("Nonverbal cue showed empty caption")
					return
			else:
				max_lines = maxi(max_lines, label.get_line_count())
				if label.text != beat.speaker_name + ": " + beat.text or not hud._subtitle_panel.visible:
					_fail("Wrong caption " + beat.voice)
					return
				if not get_viewport().get_visible_rect().encloses(label.get_global_rect()) or label.get_visible_line_count() < label.get_line_count():
					_fail("Clipped caption " + beat.voice)
					return
			count += 1
			player._process(beat.duration)
		if LocalAudio.voice.playing or hud._subtitle_panel.visible:
			_fail("Dialogue survived end of sequence")
			return
	if expect_models:
		var arrival := get_tree().current_scene.get_node("Opening")
		if not arrival.get_parent().get_node("Collectibles").is_visible_in_tree():
			_fail("Gameplay props hidden after arrival")
			return
		if arrival.harry.visible or not arrival.driver.visible or arrival.camera.current:
			_fail("Cutscene models or camera left active after arrival")
			return
	if get_tree().current_scene.control_state != "walking":
		_fail("Control did not resume")
		return
	SessionManager.return_to_title()
	await get_tree().scene_changed
	if LocalAudio.ambience.playing or not LocalAudio.music.playing:
		_fail("Title retained level audio")
		return
	# Repeat with a skip on the first clip in each scene. Let the mixer
	# consume the queued stops before the headless process exits.
	SessionManager.start_new_game(1)
	for i in 3:
		await get_tree().scene_changed
		var scene := get_tree().current_scene
		var player: CutscenePlayer = scene.get_node("CutscenePlayer")
		if not LocalAudio.voice.playing:
			_fail("Expected active speech before skip")
			return
		player.skip()
		if LocalAudio.voice.playing:
			_fail("Voice survived skip")
			return
	if expect_models:
		var arrival := get_tree().current_scene.get_node("Opening")
		if not arrival.get_parent().get_node("Collectibles").is_visible_in_tree():
			_fail("Gameplay props hidden after arrival")
			return
		if arrival.harry.visible or not arrival.driver.visible or arrival.camera.current:
			_fail("Cutscene models or camera left active after arrival")
			return
	if get_tree().current_scene.control_state != "walking":
		_fail("Skip failed to return control")
		return
	for player in LocalAudio.effects:
		if player.playing:
			_fail("Effect survived skip")
			return
	LocalAudio.change_visit("")
	AudioServer.remove_bus_effect(AudioServer.get_bus_index("Dialogue"), 0)
	# The audio thread runs in real time even under accelerated headless tests.
	var drain_until := Time.get_ticks_msec() + 650
	while Time.get_ticks_msec() < drain_until:
		await get_tree().process_frame
	print("TEST_PASS: %d local %s cues, max %d lines, active dialogue bus, music and effects" % [count, locale, max_lines])
	get_tree().quit()


# Check the selected PC surface and motion buffers for each cutscene.
func _cast_error(opening) -> String:
	var archive = opening.art.archive
	if archive.animations.has("PrivetDr"):
		for atlas in ["fabricHD", "masonry", "windows"]:
			if not archive.textures.get(atlas):
				return "Missing remaster atlas " + atlas
		if not archive.motion.has(opening.hero):
			return "Missing gameplay Harry in Privet Drive"
		var material: ShaderMaterial = archive.motion[opening.owl][1][0]
		var previous: Vector3 = material.get_shader_parameter("frame")
		var duration: float = archive.animations.owlbarn.fly[2]
		opening.art.pose(opening.owl, "fly", 0., true)
		var start: Vector3 = material.get_shader_parameter("frame")
		opening.art.pose(opening.owl, "fly", duration * .5, true)
		var middle: Vector3 = material.get_shader_parameter("frame")
		material.set_shader_parameter("frame", previous)
		if start.x == middle.x or not material.get_shader_parameter("motion"):
			return "Owl flight did not advance"
	var found := false
	for actor: Node3D in archive.motion:
		if actor.name != "Harry":
			continue
		found = true
		if actor.get_meta("harry_variant") != HarryModel.selected or actor.get_child_count()!=4:
			return "Incorrect PC Harry or unexpected added geometry"
		for part: MeshInstance3D in actor.get_children():
			var mat: ShaderMaterial = part.material_override
			if not mat.get_shader_parameter("paint") or not mat.get_shader_parameter("motion"):
				return "Missing PC surface or animated points"
			if actor.get_parent() == opening.car:
				if not mat.get_shader_parameter("seated") or absf(actor.position.x) > .4:
					return "Passenger outside cabin"
	if not found:
		return "Missing PC Harry"
	return ""


func _blocking_error(opening) -> String:
	var clips: Dictionary = opening.art.archive.animations
	if clips.has("PrivetDr"):
		if not clips.owlbarn.has("fly") or clips.owlbarn.fly[1] < 3:
			return "Owl flight animation missing"
		if not opening.street.find_child("harrybed*", true, false) or opening.elf.position.y < 4.6:
			return "Missing bed or low Dobby placement"
		if opening.cue in [13,14,15]:
			if opening.rival.position.distance_to(opening.hero.position) < .65:
				return "Shop actors overlap"
	elif clips.has("FlyingFordCutScene"):
		if not clips.Ford.has("flyingeratic") or not opening.car.visible:
			return "Missing Ford flight"
	elif not clips.Willow.has("holdron") or not opening.art.archive.motion[opening.ron][0].has("stuckintree"):
		return "Missing rescue animations"
	return ""


# The book is part of the shared animated mesh with both performers.
func _diary_held(opening) -> bool:
	if not opening.handoff.visible or opening.sister.visible or opening.father.visible:
		return false
	var book := opening.handoff.get_node_or_null("Handoff6") as MeshInstance3D
	if not book:
		return false
	var frame: Vector3 = book.material_override.get_shader_parameter("frame")
	var span: Array = opening.art.archive.motion[opening.handoff][0].givebook
	return (frame.x >= span[0] and frame.x < span[0] + span[1]) == (opening.cue == 17)
