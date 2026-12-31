class_name GameHud
extends CanvasLayer

## Unified gameplay & cutscene HUD:
## - Health, beans, equipped spell, target preview reticle & cast feedback
## - Subtitle bar & optional cinematic black bars (disabling bars preserves subtitles)
## - Non-modal top-right "Game Saved" toast (only emitted after verified save persistence)
## - Pause overlay with Resume, Save Game, Options (Cinematic bars / Subtitles), Return to Title, Quit

signal save_requested()
signal resume_requested()
signal return_to_title_requested()
signal quit_requested()

var _top_bar: ColorRect = null
var _bottom_bar: ColorRect = null
var _subtitle_panel: PanelContainer = null
var _subtitle_label: Label = null
var _gameplay_hud: Control = null
var _status_label: Label = null
var _reticle_label: Label = null
var _feedback_label: Label = null
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _pause_overlay: Control = null
var _bars_toggle: CheckButton = null
var _subs_toggle: CheckButton = null

var _cutscene_mode: bool = false
var _feedback_timer: float = 0.0
var _toast_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	SessionManager.save_succeeded.connect(_on_save_succeeded)
	SessionManager.save_failed.connect(_on_save_failed)
	SessionManager.hud_state_changed.connect(refresh_status)
	SessionManager.settings_changed.connect(_on_settings_changed)
	refresh_status()
	_apply_settings()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HudRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Cinematic black bars (controlled by cutscene mode AND Display setting).
	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.02, 0.02, 0.04, 1.0)
	_top_bar.anchor_right = 1.0
	_top_bar.offset_bottom = 78.0
	_top_bar.visible = false
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.color = Color(0.02, 0.02, 0.04, 1.0)
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.anchor_bottom = 1.0
	_bottom_bar.offset_top = -78.0
	_bottom_bar.visible = false
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bottom_bar)

	# Gameplay status panel (top-left) and reticle (center-bottom).
	_gameplay_hud = Control.new()
	_gameplay_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameplay_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_gameplay_hud)

	var status_panel := PanelContainer.new()
	status_panel.position = Vector2(20, 20)
	_gameplay_hud.add_child(status_panel)

	_status_label = Label.new()
	_status_label.text = SessionManager.ui("hud.initial")
	status_panel.add_child(_status_label)

	_reticle_label = Label.new()
	_reticle_label.anchor_left = 0.5
	_reticle_label.anchor_right = 0.5
	_reticle_label.anchor_top = 0.5
	_reticle_label.anchor_bottom = 0.5
	_reticle_label.offset_left = -220.0
	_reticle_label.offset_right = 220.0
	_reticle_label.offset_top = 24.0
	_reticle_label.offset_bottom = 54.0
	_reticle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameplay_hud.add_child(_reticle_label)

	_feedback_label = Label.new()
	_feedback_label.anchor_left = 0.5
	_feedback_label.anchor_right = 0.5
	_feedback_label.anchor_top = 0.5
	_feedback_label.anchor_bottom = 0.5
	_feedback_label.offset_left = -240.0
	_feedback_label.offset_right = 240.0
	_feedback_label.offset_top = 56.0
	_feedback_label.offset_bottom = 86.0
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameplay_hud.add_child(_feedback_label)

	# Subtitle panel (remains visible even if cinematic black bars are disabled).
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.anchor_left = 0.14
	_subtitle_panel.anchor_right = 0.86
	_subtitle_panel.anchor_top = 1.0
	_subtitle_panel.anchor_bottom = 1.0
	_subtitle_panel.offset_top = -148.0
	_subtitle_panel.offset_bottom = -86.0
	_subtitle_panel.visible = false
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_subtitle_panel)

	_subtitle_label = Label.new()
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_panel.add_child(_subtitle_label)

	# Non-modal top-right "Game Saved" toast.
	_toast_panel = PanelContainer.new()
	_toast_panel.z_index = 1
	_toast_panel.anchor_left = 1.0
	_toast_panel.anchor_right = 1.0
	_toast_panel.offset_left = -340.0
	_toast_panel.offset_right = -20.0
	_toast_panel.offset_top = 20.0
	_toast_panel.offset_bottom = 64.0
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.text = SessionManager.ui("save.success")
	_toast_panel.add_child(_toast_label)

	# Pause overlay.
	_pause_overlay = ColorRect.new()
	_pause_overlay.color = Color(0.04, 0.05, 0.11, 0.78)
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	root.add_child(_pause_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 0)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = SessionManager.ui("pause.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var resume_btn := Button.new()
	resume_btn.text = SessionManager.ui("pause.resume")
	resume_btn.pressed.connect(func(): resume_requested.emit())
	vbox.add_child(resume_btn)

	var save_btn := Button.new()
	save_btn.text = SessionManager.ui("pause.save")
	save_btn.pressed.connect(func(): save_requested.emit())
	vbox.add_child(save_btn)

	_bars_toggle = CheckButton.new()
	_bars_toggle.text = SessionManager.ui("settings.bars")
	_bars_toggle.toggled.connect(func(v: bool): _change_option({"cinematic_black_bars": v}))
	vbox.add_child(_bars_toggle)

	_subs_toggle = CheckButton.new()
	_subs_toggle.text = SessionManager.ui("settings.subtitles")
	_subs_toggle.toggled.connect(func(v: bool): _change_option({"subtitles_enabled": v}))
	vbox.add_child(_subs_toggle)

	var title_btn := Button.new()
	title_btn.text = SessionManager.ui("pause.title_menu")
	title_btn.pressed.connect(func(): return_to_title_requested.emit())
	vbox.add_child(title_btn)

	var quit_btn := Button.new()
	quit_btn.text = SessionManager.ui("pause.quit")
	quit_btn.pressed.connect(func(): quit_requested.emit())
	vbox.add_child(quit_btn)


func set_cutscene_mode(enabled: bool) -> void:
	_cutscene_mode = enabled
	_gameplay_hud.visible = not enabled
	_apply_settings()


func set_subtitle(speaker: String, text: String) -> void:
	_subtitle_label.text = ("%s: %s" % [speaker, text]) if speaker != "" and text != "" else text
	_subtitle_panel.visible = text != "" and bool(SessionManager.settings.get("subtitles_enabled", true))


func set_target_preview(preview: Dictionary) -> void:
	var state := str(preview.get("state", "none"))
	var label := SessionManager.ui_value("preview", state)
	if state == "ready":
		label = label % SessionManager.get_equipped_spell()
	if state == "none":
		_reticle_label.text = "+"
		_reticle_label.modulate = Color(0.85, 0.88, 0.95, 0.7)
	elif state == "ready":
		_reticle_label.text = "[ %s ]" % label
		_reticle_label.modulate = Color(0.30, 0.95, 1.0, 1.0)
	elif state == "blocked":
		_reticle_label.text = SessionManager.ui("hud.blocked") % label
		_reticle_label.modulate = Color(1.0, 0.45, 0.35, 1.0)
	elif state == "fixed":
		_reticle_label.text = "[ %s ]" % label
		_reticle_label.modulate = Color(0.95, 0.78, 0.35, 1.0)
	else:
		_reticle_label.text = "[ %s ]" % label
		_reticle_label.modulate = Color(0.75, 0.75, 0.85, 0.9)


func show_cast_result(result: Dictionary) -> void:
	var outcome := str(result.get("outcome", "no_target"))
	var message := SessionManager.ui_value("cast", outcome)
	if outcome in ["triggered", "hit"]:
		message = message % SessionManager.get_equipped_spell()
	show_cast_feedback(message)


func show_cast_feedback(message: String) -> void:
	_feedback_label.text = message
	_feedback_timer = 1.6


func set_pause_visible(visible_state: bool) -> void:
	_pause_overlay.visible = visible_state


func refresh_status() -> void:
	if _status_label == null:
		return
	var slot := SessionManager.get_active_slot()
	var slot_txt := (SessionManager.ui("hud.slot") % (slot + 1)) if slot >= 0 else SessionManager.ui("hud.trial")
	var pts: int = SessionManager.bridge.get_house_points() if SessionManager.bridge != null else 0
	_status_label.text = SessionManager.ui("hud.status") % [
		slot_txt,
		SessionManager.ui_value("visit", SessionManager.get_current_visit()),
		SessionManager.get_health(),
		SessionManager.get_max_health(),
		SessionManager.get_equipped_spell(),
		SessionManager.get_beans(),
		pts,
	]


func _on_save_succeeded(_slot: int, _visit_id: String) -> void:
	_toast_label.text = SessionManager.ui("save.success")
	_toast_panel.modulate = Color(0.75, 1.0, 0.82, 1.0)
	_toast_panel.visible = true
	_toast_timer = 2.6


func _on_save_failed(error: String) -> void:
	_show_error(SessionManager.ui("save.failure") % error)


func _change_option(patch: Dictionary) -> void:
	if not SessionManager.update_settings(patch):
		_apply_settings()
		_show_error(SessionManager.ui("settings.save_error"))


func _show_error(message: String) -> void:
	_toast_label.text = message
	_toast_panel.modulate = Color(1.0, 0.65, 0.65, 1.0)
	_toast_panel.visible = true
	_toast_timer = 5.0


func _on_settings_changed(_s: Dictionary) -> void:
	_apply_settings()


func _apply_settings() -> void:
	var bars_on := bool(SessionManager.settings.get("cinematic_black_bars", true))
	var subs_on := bool(SessionManager.settings.get("subtitles_enabled", true))
	if _top_bar != null:
		_top_bar.visible = _cutscene_mode and bars_on
	if _bottom_bar != null:
		_bottom_bar.visible = _cutscene_mode and bars_on
	if _bars_toggle != null:
		_bars_toggle.set_pressed_no_signal(bars_on)
	if _subs_toggle != null:
		_subs_toggle.set_pressed_no_signal(subs_on)
	if _subtitle_panel != null:
		_subtitle_panel.visible = subs_on and _subtitle_label.text != ""


func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer = maxf(0.0, _feedback_timer - delta)
		if _feedback_timer == 0.0:
			_feedback_label.text = ""
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer == 0.0:
			_toast_panel.visible = false
