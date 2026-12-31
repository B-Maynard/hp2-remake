extends Control

## Retail-style title menu (`Startup`):
## - New Game (6 slots, overwrite confirmation with Cancel on occupied slots)
## - Load Game (6 slots, loads valid saves into their saved visit)
## - Options (Display, Audio, Gameplay settings persisted across restarts)
## - Quit
## No external launcher and no exposed developer level selector.

enum MenuView { MAIN, NEW_SLOTS, LOAD_SLOTS, OPTIONS }

var current_view: MenuView = MenuView.MAIN
var pending_overwrite_slot: int = -1

var _main_panel: VBoxContainer = null
var _slots_panel: VBoxContainer = null
var _slots_title: Label = null
var _slots_list: VBoxContainer = null
var _options_panel: VBoxContainer = null
var _confirm_overlay: ColorRect = null
var _confirm_label: Label = null
var _status_label: Label = null
var _bars_check: CheckButton = null
var _subs_check: CheckButton = null
var _invert_check: CheckButton = null
var _autocenter_check: CheckButton = null
var _language: OptionButton = null
var _volume_slider: HSlider = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	_build_ui()
	_show_view(MenuView.MAIN)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Midnight indigo backdrop.
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.07, 0.16, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Subtle warm gold top accent bar.
	var accent := ColorRect.new()
	accent.color = Color(0.84, 0.67, 0.25, 0.85)
	accent.anchor_right = 1.0
	accent.offset_top = 88.0
	accent.offset_bottom = 91.0
	add_child(accent)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var outer := VBoxContainer.new()
	outer.custom_minimum_size = Vector2(460, 0)
	outer.add_theme_constant_override("separation", 18)
	center.add_child(outer)

	var heading := Label.new()
	heading.text = SessionManager.ui("menu.title")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 28)
	heading.modulate = Color(0.95, 0.82, 0.42)
	outer.add_child(heading)

	var card := PanelContainer.new()
	outer.add_child(card)

	var card_margin := MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 24)
	card_margin.add_theme_constant_override("margin_right", 24)
	card_margin.add_theme_constant_override("margin_top", 20)
	card_margin.add_theme_constant_override("margin_bottom", 20)
	card.add_child(card_margin)

	# Main menu buttons.
	_main_panel = VBoxContainer.new()
	_main_panel.add_theme_constant_override("separation", 12)
	card_margin.add_child(_main_panel)

	var btn_new := _make_button(SessionManager.ui("menu.new"), func(): _show_view(MenuView.NEW_SLOTS))
	var btn_load := _make_button(SessionManager.ui("menu.load"), func(): _show_view(MenuView.LOAD_SLOTS))
	var btn_opt := _make_button(SessionManager.ui("menu.options"), func(): _show_view(MenuView.OPTIONS))
	var btn_quit := _make_button(SessionManager.ui("menu.quit"), func(): get_tree().quit())
	_main_panel.add_child(btn_new)
	_main_panel.add_child(btn_load)
	_main_panel.add_child(btn_opt)
	_main_panel.add_child(btn_quit)

	# 6-slot selector panel.
	_slots_panel = VBoxContainer.new()
	_slots_panel.add_theme_constant_override("separation", 10)
	_slots_panel.visible = false
	card_margin.add_child(_slots_panel)

	_slots_title = Label.new()
	_slots_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slots_panel.add_child(_slots_title)

	_slots_list = VBoxContainer.new()
	_slots_list.add_theme_constant_override("separation", 8)
	_slots_panel.add_child(_slots_list)

	_slots_panel.add_child(_make_button(SessionManager.ui("menu.back"), func(): _show_view(MenuView.MAIN)))

	# Options panel.
	_options_panel = VBoxContainer.new()
	_options_panel.add_theme_constant_override("separation", 10)
	_options_panel.visible = false
	card_margin.add_child(_options_panel)

	var opt_title := Label.new()
	opt_title.text = SessionManager.ui("settings.title")
	opt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_options_panel.add_child(opt_title)

	var language_row := HBoxContainer.new()
	_options_panel.add_child(language_row)
	var language_label := Label.new()
	language_label.text = SessionManager.ui("settings.language")
	language_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	language_row.add_child(language_label)
	_language = OptionButton.new()
	for locale in SessionManager.TEXT_LOCALES:
		_language.add_item(SessionManager.LANGUAGE_NAMES.get(locale, SessionManager.ui("settings.auto")))
	_language.item_selected.connect(_set_language, CONNECT_DEFERRED)
	language_row.add_child(_language)

	_bars_check = CheckButton.new()
	_bars_check.text = SessionManager.ui("settings.bars")
	_bars_check.toggled.connect(func(v: bool): _change_option({"cinematic_black_bars": v}))
	_options_panel.add_child(_bars_check)

	_subs_check = CheckButton.new()
	_subs_check.text = SessionManager.ui("settings.subtitles")
	_subs_check.toggled.connect(func(v: bool): _change_option({"subtitles_enabled": v}))
	_options_panel.add_child(_subs_check)

	var vol_label := Label.new()
	vol_label.text = SessionManager.ui("settings.volume")
	_options_panel.add_child(vol_label)

	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 1.0
	_volume_slider.step = 0.05
	_volume_slider.value_changed.connect(func(v: float): _change_option({"master_volume": v}))
	_options_panel.add_child(_volume_slider)

	_invert_check = CheckButton.new()
	_invert_check.text = SessionManager.ui("settings.invert")
	_invert_check.toggled.connect(func(v: bool): _change_option({"invert_y": v}))
	_options_panel.add_child(_invert_check)

	_autocenter_check = CheckButton.new()
	_autocenter_check.text = SessionManager.ui("settings.center")
	_autocenter_check.toggled.connect(func(v: bool): _change_option({"auto_center_camera": v}))
	_options_panel.add_child(_autocenter_check)

	_options_panel.add_child(_make_button(SessionManager.ui("menu.back"), func(): _show_view(MenuView.MAIN)))

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.modulate = Color(0.78, 0.84, 0.96)
	outer.add_child(_status_label)

	# Overwrite confirmation dialog.
	_confirm_overlay = ColorRect.new()
	_confirm_overlay.color = Color(0.02, 0.03, 0.08, 0.84)
	_confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.visible = false
	add_child(_confirm_overlay)

	var ccenter := CenterContainer.new()
	ccenter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(ccenter)

	var cpanel := PanelContainer.new()
	cpanel.custom_minimum_size = Vector2(400, 0)
	ccenter.add_child(cpanel)

	var cvbox := VBoxContainer.new()
	cvbox.add_theme_constant_override("separation", 12)
	cpanel.add_child(cvbox)

	_confirm_label = Label.new()
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cvbox.add_child(_confirm_label)

	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 16)
	cvbox.add_child(crow)

	crow.add_child(_make_button(SessionManager.ui("save.confirm"), _confirm_overwrite))
	crow.add_child(_make_button(SessionManager.ui("save.cancel"), cancel_overwrite))


func _make_button(label_text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(180, 40)
	btn.pressed.connect(func(): LocalAudio.effect("menu_click"))
	btn.pressed.connect(cb)
	return btn


func _show_view(view: MenuView) -> void:
	current_view = view
	_confirm_overlay.visible = false
	pending_overwrite_slot = -1
	_status_label.text = ""

	_main_panel.visible = (view == MenuView.MAIN)
	_slots_panel.visible = (view == MenuView.NEW_SLOTS or view == MenuView.LOAD_SLOTS)
	_options_panel.visible = (view == MenuView.OPTIONS)

	if view == MenuView.NEW_SLOTS or view == MenuView.LOAD_SLOTS:
		_populate_slots(view == MenuView.NEW_SLOTS)
	elif view == MenuView.OPTIONS:
		_sync_options_controls()
	elif _main_panel.get_child_count() > 0:
		(_main_panel.get_child(0) as Control).grab_focus()


func _populate_slots(is_new_game: bool) -> void:
	_slots_title.text = SessionManager.ui("save.choose_new") if is_new_game else SessionManager.ui("save.choose_load")
	for child in _slots_list.get_children():
		child.queue_free()

	var summaries := SessionManager.get_slot_summaries()
	for entry in summaries:
		var slot := int(entry.get("slot", 0))
		var occupied := bool(entry.get("occupied", false))
		var valid := bool(entry.get("valid", false))
		var note := SessionManager.ui("save.empty")
		if occupied and valid:
			var visit := str(entry.get("visit", ""))
			note = SessionManager.ui_value("visit", visit)
			if bool(entry.get("recovered_from_backup", false)):
				note = SessionManager.ui("save.recovered") % note
		elif occupied:
			note = SessionManager.save_error_message(entry)
		var beans := int(entry.get("beans", 0))
		var text := SessionManager.ui("save.slot") % [slot + 1, note]
		if occupied and valid:
			text += SessionManager.ui("save.beans") % beans

		var btn := _make_button(text, func(): _on_slot_pressed(slot, is_new_game))
		if (not is_new_game and not valid) or entry.get("error_code") == "unreadable":
			btn.disabled = true
		_slots_list.add_child(btn)


func _change_option(patch: Dictionary) -> void:
	if SessionManager.update_settings(patch):
		_status_label.text = ""
	else:
		_sync_options_controls()
		_status_label.text = SessionManager.ui("settings.save_error")


func _set_language(index: int) -> void:
	if not SessionManager.update_settings({"text_locale": SessionManager.TEXT_LOCALES[index]}):
		_sync_options_controls()
		_status_label.text = SessionManager.ui("settings.language_error")
		return
	# Rebuild the title controls after the option popup closes.
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_build_ui()
	_show_view(MenuView.OPTIONS)
	_language.grab_focus()


func _sync_options_controls() -> void:
	var s := SessionManager.settings
	_language.select(maxi(0, SessionManager.TEXT_LOCALES.find(s.get("text_locale", ""))))
	_bars_check.set_pressed_no_signal(bool(s.get("cinematic_black_bars", true)))
	_subs_check.set_pressed_no_signal(bool(s.get("subtitles_enabled", true)))
	_volume_slider.set_value_no_signal(float(s.get("master_volume", 0.85)))
	_invert_check.set_pressed_no_signal(bool(s.get("invert_y", false)))
	_autocenter_check.set_pressed_no_signal(bool(s.get("auto_center_camera", false)))


func _on_slot_pressed(slot: int, is_new_game: bool) -> void:
	if is_new_game:
		request_new_game_in_slot(slot)
	else:
		request_load_slot(slot)


func request_new_game_in_slot(slot: int) -> String:
	if SessionManager.is_slot_occupied(slot):
		pending_overwrite_slot = slot
		_confirm_label.text = SessionManager.ui("save.overwrite") % (slot + 1)
		_confirm_overlay.visible = true
		return "needs_confirmation"
	return _try_start(slot)


func _try_start(slot: int) -> String:
	if SessionManager.start_new_game(slot):
		return "started"
	_status_label.text = SessionManager.ui("save.start_failed") % (slot + 1)
	return "failed"


func _confirm_overwrite() -> void:
	if pending_overwrite_slot < 0:
		return
	var slot := pending_overwrite_slot
	pending_overwrite_slot = -1
	_confirm_overlay.visible = false
	_try_start(slot)


func cancel_overwrite() -> void:
	pending_overwrite_slot = -1
	_confirm_overlay.visible = false
	_status_label.text = SessionManager.ui("save.cancelled")


func request_load_slot(slot: int) -> Dictionary:
	var res := SessionManager.load_slot(slot)
	if not res.get("ok", false):
		_status_label.text = SessionManager.ui("save.load_failed") % [slot + 1, SessionManager.save_error_message(res)]
	return res


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _confirm_overlay.visible:
			cancel_overwrite()
		elif current_view != MenuView.MAIN:
			_show_view(MenuView.MAIN)
