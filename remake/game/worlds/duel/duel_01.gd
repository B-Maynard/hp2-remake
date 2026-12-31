extends Node3D

## M3 Early Dueling Club prototype (`Duel01`):
## Primitive dueling stage with opponent windup telegraphs, Duel Rictusempra,
## Mimblewimble, Expelliarmus, timed Shield deflection, win/loss/rematch, and hub return.

@onready var hud: GameHud = $GameHud
@onready var camera: Camera3D = $Camera3D

var duel_state: Dictionary = {}
var _opponent_mat: StandardMaterial3D = null
var _status_label: Label = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.current = true
	RoomKit.build_walled_hall(self, 22.0, 26.0, 6.0, Color(0.20, 0.18, 0.24), Color(0.24, 0.22, 0.30))
	_build_duel_stage()
	_build_duel_ui()

	if SessionManager.bridge != null:
		SessionManager.bridge.start_duel("Draco Malfoy", 60)
		duel_state = _parse_dict(SessionManager.bridge.duel_tick_json(0.0))
	_sync_ui()


func _build_duel_stage() -> void:
	# Raised dueling platform.
	RoomKit.add_box(self, "DuelPlatform", Vector3(0, 0.45, 0), Vector3(4.4, 0.9, 14.0), MaterialFactory.make_solid(Color(0.42, 0.30, 0.22), 0.7))
	# Player stand-in at south end.
	RoomKit.add_box(self, "PlayerDuellist", Vector3(0, 1.75, 4.5), Vector3(0.75, 1.7, 0.75), MaterialFactory.make_solid(Color(0.18, 0.24, 0.48), 0.6), false)
	# Opponent stand-in at north end.
	_opponent_mat = MaterialFactory.make_solid(Color(0.18, 0.42, 0.24), 0.6, 0.1, Color(0.95, 0.22, 0.22), 0.0)
	RoomKit.add_box(self, "OpponentDuellist", Vector3(0, 1.75, -4.5), Vector3(0.75, 1.7, 0.75), _opponent_mat, false)


func _build_duel_ui() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.2
	panel.anchor_right = 0.8
	panel.anchor_top = 0.72
	panel.anchor_bottom = 0.95
	hud.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_status_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	for pair in [
		[SessionManager.ui("duel.rictusempra"), func(): cast_duel_spell("rictusempra")],
		[SessionManager.ui("duel.mimblewimble"), func(): cast_duel_spell("mimblewimble")],
		[SessionManager.ui("duel.expelliarmus"), func(): cast_duel_spell("expelliarmus")],
		[SessionManager.ui("duel.shield"), func(): raise_shield()],
		[SessionManager.ui("duel.rematch"), func(): start_rematch()],
		[SessionManager.ui("hub.return"), func(): SessionManager.transition_to_visit("Entryhall_hub")],
	]:
		var btn := Button.new()
		btn.text = pair[0]
		btn.pressed.connect(pair[1])
		row.add_child(btn)


func step_duel(dt: float) -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	duel_state = _parse_dict(SessionManager.bridge.duel_tick_json(dt))
	_sync_ui()
	return duel_state


func raise_shield() -> void:
	if SessionManager.bridge != null:
		SessionManager.bridge.duel_raise_shield()
		hud.show_cast_feedback(SessionManager.ui("duel.raised"))


func cast_duel_spell(spell_id: String) -> Dictionary:
	if SessionManager.bridge == null:
		return {}
	var res := _parse_dict(SessionManager.bridge.duel_cast_json(spell_id))
	duel_state = _parse_dict(SessionManager.bridge.duel_tick_json(0.0))
	hud.show_cast_feedback(SessionManager.ui_value("event", str(res.get("event", ""))))
	hud.refresh_status()
	_sync_ui()
	return res


func start_rematch() -> void:
	if SessionManager.bridge != null:
		SessionManager.bridge.duel_rematch()
		duel_state = _parse_dict(SessionManager.bridge.duel_tick_json(0.0))
		_sync_ui()


func _sync_ui() -> void:
	var php := int(duel_state.get("player_hp", 100))
	var ohp := int(duel_state.get("opponent_hp", 60))
	var incoming := bool(duel_state.get("incoming", false))
	var status := str(duel_state.get("status", "active"))
	if _status_label != null:
		var alert := SessionManager.ui("duel.incoming") if incoming else ""
		_status_label.text = SessionManager.ui("duel.status") % [
			php, ohp, SessionManager.ui_value("duel", status).to_upper(), alert
		]
	if _opponent_mat != null:
		_opponent_mat.emission_energy_multiplier = 2.0 if incoming else 0.0


func _process(delta: float) -> void:
	if not get_tree().paused:
		step_duel(delta)


func _parse_dict(raw: String) -> Dictionary:
	var parsed = JSON.parse_string(raw)
	return parsed if parsed is Dictionary else {}
