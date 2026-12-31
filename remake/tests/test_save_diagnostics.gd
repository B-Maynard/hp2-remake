extends Node

# Exercise real file failures in a fresh directory, never a player profile.
func _ready() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("TEST_FAIL: " + message)
	get_tree().quit(1)


func _write(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_fail("Cannot create diagnostic fixture")
		return
	file.store_string(contents)
	file.close()


func _run() -> void:
	var root := OS.get_environment("HP2_REMAKE_SAVE_DIR")
	if root.is_empty() or DirAccess.dir_exists_absolute(root):
		_fail("Expected a fresh save directory")
		return
	SessionManager.transition_to_visit("Startup")
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	var hud := GameHud.new()
	add_child(hud)
	var result := SessionManager.save_game("", Vector3.ZERO, 0)
	if result.get("error_code") != "no_slot" or hud._toast_label.text != "Save Failed: No active slot":
		_fail("Expected English no-slot toast")
		return
	if not SessionManager.update_settings({"text_locale": "fr"}):
		_fail("Could not switch to French")
		return
	if SessionManager.save_error_message({"error": root, "error_code": "future"}) != "Erreur inattendue":
		_fail("Unexpected diagnostic escaped the catalog")
		return
	var bridge := SessionManager.bridge
	if not bridge.start_new_game(0):
		_fail("Cannot initialize test slot")
		return
	for i in 2:
		if not SessionManager.save_game("Startup", Vector3.ZERO, 0).get("ok"):
			_fail("Cannot create backup")
			return
	_write(root.path_join("slot_0/save.json"), "invalid")
	DirAccess.make_dir_absolute(root.path_join("slot_1"))
	_write(root.path_join("slot_1/save.json"), '{"schema_version":999}')
	_write(root.path_join("slot_2"), "blocked")
	menu._show_view(menu.MenuView.LOAD_SLOTS)
	await get_tree().process_frame
	var slots: Array = menu._slots_list.get_children()
	if slots[0].disabled or not slots[0].text.contains("(restaurée)"):
		_fail("Expected localized backup recovery")
		return
	if not slots[1].disabled or slots[1].text != "Partie 2 — Version incompatible":
		_fail("Expected incompatible save label")
		return
	if not slots[2].disabled or slots[2].text != "Partie 3 — Données illisibles":
		_fail("Unreadable slot appeared empty")
		return
	# A save can change between opening the menu and clicking Load.
	_write(root.path_join("slot_0/save.json.bak"), "invalid")
	slots[0].pressed.emit()
	if menu._status_label.text != "Chargement impossible (partie 1) · Données endommagées":
		_fail("Expected French load failure")
		return
	var missing: Dictionary = menu.request_load_slot(3)
	if missing.get("error_code") != "missing" or not menu._status_label.text.ends_with("Fichier introuvable"):
		_fail("Expected missing file diagnostic")
		return
	menu._show_view(menu.MenuView.NEW_SLOTS)
	await get_tree().process_frame
	if not menu._slots_list.get_child(2).disabled or bridge.start_new_game(2):
		_fail("Unreadable slot allowed overwrite")
		return
	if menu.request_new_game_in_slot(0) != "needs_confirmation":
		_fail("Corrupt slot lost overwrite protection")
		return
	menu.cancel_overwrite()
	DirAccess.make_dir_absolute(root.path_join("slot_0/save.json.tmp"))
	hud.set_pause_visible(true)
	result = SessionManager.save_game("Startup", Vector3.ZERO, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	if result.get("error_code") != "write" or hud._toast_label.text != "Échec de la sauvegarde · Vérifiez l’espace libre et les droits d’écriture.":
		_fail("Expected French write failure")
		return
	if not hud._toast_panel.visible or not get_viewport().get_visible_rect().encloses(hud._toast_panel.get_global_rect()):
		_fail("Save failure toast outside viewport")
		return
	DirAccess.make_dir_absolute(root.path_join("settings.json.tmp"))
	menu._show_view(menu.MenuView.OPTIONS)
	var previous := bool(SessionManager.settings.subtitles_enabled)
	menu._subs_check.button_pressed = not previous
	if menu._subs_check.button_pressed != previous or menu._status_label.text != "Impossible d’enregistrer les options.":
		_fail("Failed settings write did not restore the menu")
		return
	hud._subs_toggle.button_pressed = not previous
	if hud._subs_toggle.button_pressed != previous or hud._toast_label.text != "Impossible d’enregistrer les options.":
		_fail("Failed settings write did not restore the HUD")
		return
	print("TEST_PASS: localized save, load, backup and settings diagnostics")
	get_tree().quit()
