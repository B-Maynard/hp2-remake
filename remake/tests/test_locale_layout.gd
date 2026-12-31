extends Node

# Run windowed to check rendered line breaks and optionally save diagnostic images.
func _ready() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("TEST_FAIL: " + message)
	get_tree().quit(1)


func _frame(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var directory := OS.get_environment("HP2_LAYOUT_OUT")
	if not directory.is_empty() and not name.is_empty():
		var image := get_viewport().get_texture().get_image()
		if image.save_png(directory.path_join(name + ".png")) != OK:
			_fail("Cannot write layout sample")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("A rendered window is required")
		return
	SessionManager.transition_to_visit("Startup")
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	menu._show_view(menu.MenuView.OPTIONS)
	await _frame("options")
	var screen := get_viewport().get_visible_rect()
	if not screen.encloses(menu._options_panel.get_global_rect()):
		_fail("Options exceed viewport")
		return
	var hud := GameHud.new()
	add_child(hud)
	menu.visible = false
	hud.set_pause_visible(true)
	for key in SessionManager.ui_catalog:
		if not str(key).begins_with("save.error."):
			continue
		hud._on_save_failed(SessionManager.ui(key))
		await _frame("")
		var toast := hud._toast_label
		if not screen.encloses(toast.get_global_rect()) or toast.get_visible_line_count() < toast.get_line_count():
			_fail("Clipped save diagnostic %s at %s" % [key, screen])
			return
	hud.set_pause_visible(false)
	hud._toast_panel.visible = false
	hud.set_cutscene_mode(true)
	var label := hud._subtitle_label
	var font := label.get_theme_font("font")
	var count := 0
	for key in SessionManager.dialogue_catalog:
		for beat in SessionManager.get_dialogue_beats(key):
			var text := str(beat.text).replace("{points}", "12345")
			hud.set_subtitle(beat.get("speaker_name", beat.speaker), text)
			count += 1
			await _frame("subtitle" if count == 14 else "")
			if not screen.encloses(label.get_global_rect()) or label.get_line_count() > 2 or label.get_visible_line_count() < label.get_line_count():
				_fail("Clipped or overlong cue %s at %s" % [label.text, screen])
				return
			for i in label.text.length():
				if not font.has_char(label.text.unicode_at(i)):
					_fail("Missing glyph " + label.text[i])
					return
	if count == 0:
		_fail("No subtitle cues found")
		return
	print("TEST_PASS: %d rendered cues in %s at %s" % [count, TranslationServer.get_locale(), DisplayServer.window_get_size()])
	get_tree().quit()
