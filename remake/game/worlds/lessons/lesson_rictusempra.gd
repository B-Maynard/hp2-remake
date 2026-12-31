extends Node3D

## M3 Spell Lesson: `LessonRictusempra`
## Timed spell-tracing prompt lesson that unlocks `Rictusempra` in the player's SpellBook.
## Built with `RoomKit` modular classroom geometry.

@onready var hud: GameHud = $GameHud
@onready var camera: Camera3D = $Camera3D

var _phase_val: float = 0.0
var _lesson_label: Label = null
var _meter_bar: ProgressBar = null
var _action_row: HBoxContainer = null
var _result_state: Dictionary = {}


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.current = true
	RoomKit.build_walled_hall(self, 20.0, 18.0, 5.5, Color(0.24, 0.22, 0.28), Color(0.28, 0.26, 0.34))
	# Primitive spell crest pedestal in front of the classroom camera.
	RoomKit.add_box(self, "SpellCrestPedestal", Vector3(0, 1.1, -3.5), Vector3(1.6, 2.2, 1.6), MaterialFactory.make_solid(Color(0.68, 0.34, 0.96), 0.3, 0.2, Color(0.75, 0.35, 1.0), 0.8), false)

	if SessionManager.bridge != null:
		SessionManager.bridge.start_spell_lesson("rictusempra", "rictusempra", 4, 70)

	_build_lesson_ui()
	hud.refresh_status()


func _build_lesson_ui() -> void:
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
	_lesson_label.text = SessionManager.ui("lesson.begin")
	_lesson_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_lesson_label)

	_meter_bar = ProgressBar.new()
	_meter_bar.min_value = 0.0
	_meter_bar.max_value = 100.0
	_meter_bar.value = 50.0
	vbox.add_child(_meter_bar)

	_action_row = HBoxContainer.new()
	_action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_action_row.add_theme_constant_override("separation", 12)
	vbox.add_child(_action_row)

	var cast_btn := Button.new()
	cast_btn.text = SessionManager.ui("lesson.trace")
	cast_btn.pressed.connect(_submit_live_timing)
	_action_row.add_child(cast_btn)

	var challenge_btn := Button.new()
	challenge_btn.text = SessionManager.ui("lesson.enter")
	challenge_btn.pressed.connect(func(): SessionManager.transition_to_visit("ChallengeRictusempra"))
	_action_row.add_child(challenge_btn)

	var hub_btn := Button.new()
	hub_btn.text = SessionManager.ui("hub.return")
	hub_btn.pressed.connect(func(): SessionManager.transition_to_visit("Entryhall_hub"))
	_action_row.add_child(hub_btn)


func _process(delta: float) -> void:
	_phase_val += delta * 2.2
	if _meter_bar != null:
		_meter_bar.value = (sin(_phase_val) * 0.5 + 0.5) * 100.0


func _submit_live_timing() -> void:
	var dist_from_center := absf((_meter_bar.value - 50.0) / 50.0)
	var accuracy := clampf(1.0 - dist_from_center, 0.0, 1.0)
	submit_prompt_accuracy(accuracy)


func submit_prompt_accuracy(accuracy: float) -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	var parsed = JSON.parse_string(SessionManager.bridge.submit_lesson_prompt_json(accuracy))
	_result_state = parsed if parsed is Dictionary else {}
	var hits := int(_result_state.get("prompts_hit", 0))
	var score := int(_result_state.get("score", 0))
	var completed := bool(_result_state.get("completed", false))
	var passed := bool(_result_state.get("passed", false))
	if completed:
		if passed:
			_lesson_label.text = SessionManager.ui("lesson.passed") % score
		else:
			_lesson_label.text = SessionManager.ui("lesson.failed") % score
	else:
		_lesson_label.text = SessionManager.ui("lesson.status") % [hits, score]
	hud.refresh_status()
	return _result_state


func retry_lesson() -> void:
	if SessionManager.bridge != null:
		SessionManager.bridge.retry_spell_lesson()
	_lesson_label.text = SessionManager.ui("lesson.retry")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump") or event.is_action_pressed("cast_spell"):
		_submit_live_timing()
	elif event.is_action_pressed("pause_game"):
		SessionManager.transition_to_visit("Entryhall_hub")
