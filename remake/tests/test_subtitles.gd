extends Node

func _ready() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("TEST_FAIL: " + message)
	get_tree().quit(1)


func _run() -> void:
	var french := "--expect-french" in OS.get_cmdline_user_args()
	var new_game := "Nouvelle partie" if french else "New Game"
	if SessionManager.ui("menu.new") != new_game or not SessionManager.start_new_game(0):
		_fail("Unexpected startup language or failed to start")
		return
	for key in ["privet_dr", "flying_ford", "willow_arrival"]:
		await get_tree().scene_changed
		var scene := get_tree().current_scene
		var player: CutscenePlayer = scene.get_node("CutscenePlayer")
		var hud: GameHud = scene.get_node("GameHud")
		# Drive the normal duration boundary without waiting in real time.
		player.set_process(false)
		var beats := SessionManager.get_dialogue_beats(key)
		if beats.is_empty():
			_fail("Missing sequence " + key)
			return
		if french and key == "privet_dr" and beats[0].get("speaker_name") != "Narrateur":
			_fail("French dialogue missing after restart")
			return
		for beat in beats:
			var expected := "%s: %s" % [beat.get("speaker_name", beat.speaker), beat.text]
			if not hud._subtitle_panel.visible or hud._subtitle_label.text != expected:
				_fail("Unexpected subtitle in " + key)
				return
			if not SessionManager.update_settings({"subtitles_enabled": false}) or hud._subtitle_panel.visible:
				_fail("Subtitles stayed visible")
				return
			SessionManager.update_settings({"subtitles_enabled": true, "cinematic_black_bars": false})
			if not hud._subtitle_panel.visible or hud._top_bar.visible:
				_fail("Subtitle did not resume independently of bars")
				return
			player._process(beat.duration - 0.01)
			if hud._subtitle_label.text != expected:
				_fail("Subtitle ended early")
				return
			player._process(0.02)
		if not player.finished or hud._subtitle_panel.visible or hud._subtitle_label.text != "":
			_fail("Incomplete subtitle cleanup in " + key)
			return
	if get_tree().current_scene.get("control_state") != "walking":
		_fail("Natural playback failed to return control")
		return
	if french:
		var hud: GameHud = get_tree().current_scene.get_node("GameHud")
		hud.set_target_preview({"state": "fixed", "label": "English fallback"})
		hud.show_cast_result({"outcome": "blocked", "message": "English fallback"})
		if hud._reticle_label.text != "[ Objet immobile ]" or hud._feedback_label.text != "Un obstacle bloque le sort":
			_fail("Target or cast message bypassed localization")
			return
		if not hud._status_label.text.contains("Cour du Saule Cogneur"):
			_fail("Untranslated visit title")
			return
	print("TEST_PASS: opening subtitle timing, settings, cleanup and handoff (%s)" % new_game)
	get_tree().quit()
