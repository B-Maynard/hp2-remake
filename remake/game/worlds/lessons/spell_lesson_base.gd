class_name SpellLessonRoom
extends Node3D

## Reusable spell-tracing lesson controller for Skurge, Diffindo, Spongify, etc.

@export var lesson_id: String = "skurge"
@export var reward_spell_id: String = "skurge"
@export var spell_display_name: String = "Skurge"
@export var challenge_visit: String = "ChallengeSkurge"
@export var return_hub: String = "Grandstaircase_hub"
@export var crest_color: Color = Color(0.24, 0.90, 0.45)

@onready var hud: GameHud = $GameHud
@onready var camera: Camera3D = $Camera3D

var _phase_val: float = 0.0
var _lesson_label: Label = null
var _meter_bar: ProgressBar = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.current = true
	RoomKit.build_walled_hall(self, 20.0, 18.0, 5.5, Color(0.22, 0.23, 0.27), Color(0.26, 0.27, 0.32))
	RoomKit.add_box(self, "SpellCrest", Vector3(0, 1.1, -3.5), Vector3(1.6, 2.2, 1.6), MaterialFactory.make_solid(crest_color, 0.3, 0.2, crest_color, 0.85), false)
	if SessionManager.bridge != null:
		SessionManager.bridge.start_spell_lesson(lesson_id, reward_spell_id, 4, 70)
	_build_ui()
	hud.refresh_status()


func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.25
	panel.anchor_right = 0.75
	panel.anchor_top = 0.65
	panel.anchor_bottom = 0.92
	hud.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	_lesson_label = Label.new()
	_lesson_label.text = SessionManager.ui("lesson.start") % spell_display_name
	_lesson_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_lesson_label)

	_meter_bar = ProgressBar.new()
	_meter_bar.min_value = 0.0
	_meter_bar.max_value = 100.0
	_meter_bar.value = 50.0
	vbox.add_child(_meter_bar)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vbox.add_child(row)

	var trace_btn := Button.new()
	trace_btn.text = SessionManager.ui("lesson.trace")
	trace_btn.pressed.connect(_submit_live)
	row.add_child(trace_btn)

	var ch_btn := Button.new()
	ch_btn.text = SessionManager.ui("lesson.enter")
	ch_btn.pressed.connect(func(): SessionManager.transition_to_visit(challenge_visit))
	row.add_child(ch_btn)

	var hub_btn := Button.new()
	hub_btn.text = SessionManager.ui("hub.return")
	hub_btn.pressed.connect(func(): SessionManager.transition_to_visit(return_hub))
	row.add_child(hub_btn)


func _process(delta: float) -> void:
	_phase_val += delta * 2.2
	if _meter_bar != null:
		_meter_bar.value = (sin(_phase_val) * 0.5 + 0.5) * 100.0


func _submit_live() -> void:
	var acc := clampf(1.0 - absf((_meter_bar.value - 50.0) / 50.0), 0.0, 1.0)
	submit_prompt_accuracy(acc)


func submit_prompt_accuracy(accuracy: float) -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	var parsed = JSON.parse_string(SessionManager.bridge.submit_lesson_prompt_json(accuracy))
	var res: Dictionary = parsed if parsed is Dictionary else {}
	if bool(res.get("completed", false)):
		_lesson_label.text = (SessionManager.ui("lesson.unlocked") % [spell_display_name, int(res.get("score", 0))]) if bool(res.get("passed", false)) else SessionManager.ui("lesson.retry_hint")
	else:
		_lesson_label.text = SessionManager.ui("lesson.progress") % [spell_display_name, int(res.get("prompts_hit", 0)), int(res.get("score", 0))]
	hud.refresh_status()
	return res
