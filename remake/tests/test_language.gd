extends Node

# Run with --language en in a fresh save directory. The next process must
# start in French even though its system language is still English.
func _ready() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("TEST_FAIL: " + message)
	get_tree().quit(1)


func _run() -> void:
	SessionManager.transition_to_visit("Startup")
	await get_tree().scene_changed
	var menu := get_tree().current_scene
	menu._show_view(menu.MenuView.OPTIONS)
	if menu._language.selected != 0 or menu._subs_check.text != "Subtitles":
		_fail("Expected automatic English on first launch")
		return
	menu._language.item_selected.emit(SessionManager.TEXT_LOCALES.find("fr"))
	await get_tree().process_frame
	await get_tree().process_frame
	if menu._subs_check.text != "Sous-titres" or menu._language.get_item_text(menu._language.selected) != "Français":
		_fail("French options did not refresh")
		return
	menu._show_view(menu.MenuView.NEW_SLOTS)
	await get_tree().process_frame
	if menu._slots_list.get_child(0).text != "Partie 1 — Vide":
		_fail("Expected a localized empty save slot")
		return
	print("TEST_PASS: text language selection, settings and save labels")
	get_tree().quit()
