extends Node3D

## M4 Hub & Ending Ceremony: `GreatHall_G`
## Serves as the Great Hall hub and hosts the House Cup Victory Ceremony, Credits,
## and post-completion free-roam return to `Entryhall_hub` once `campaign_completed` is set.

@onready var player: PlayerController = $Player
@onready var hud: GameHud = $GameHud
@onready var cutscene: CutscenePlayer = $CutscenePlayer

var ending_active: bool = false
var credits_completed: bool = false


func _ready() -> void:
	RoomKit.build_walled_hall(self, 28.0, 38.0, 9.0, Color(0.28, 0.25, 0.22), Color(0.34, 0.30, 0.28))
	# Four long primitive House Tables & Staff Dais.
	var table_mat := MaterialFactory.make_solid(Color(0.42, 0.28, 0.18), 0.72)
	for x_off in [-8.0, -3.0, 3.0, 8.0]:
		RoomKit.add_box(self, "HouseTable_%d" % int(x_off), Vector3(x_off, 0.55, 0.0), Vector3(2.2, 1.1, 22.0), table_mat)
	RoomKit.add_box(self, "HeadmasterDais", Vector3(0.0, 0.8, -14.5), Vector3(14.0, 1.6, 4.0), MaterialFactory.make_solid(Color(0.48, 0.34, 0.20), 0.7))

	player.activate_camera()
	hud.resume_requested.connect(_toggle_pause)
	hud.save_requested.connect(func(): SessionManager.save_game("GreatHall_G", player.global_position, player.rotation.y))
	hud.return_to_title_requested.connect(func(): SessionManager.return_to_title())
	hud.quit_requested.connect(func(): get_tree().quit())
	SessionManager.set_flag_once("greathall_visited")

	if SessionManager.has_flag("campaign_completed") and not SessionManager.has_flag("ending_credits_viewed"):
		_start_ending_ceremony()
	else:
		hud.refresh_status()


func _start_ending_ceremony() -> void:
	ending_active = true
	player.controls_enabled = false
	hud.set_cutscene_mode(true)
	var pts: int = SessionManager.bridge.get_house_points() if SessionManager.bridge != null else 0
	var beats := SessionManager.get_dialogue_beats("ending").duplicate(true)
	for beat in beats:
		beat.text = beat.text.replace("{points}", str(pts))
	cutscene.beat_changed.connect(hud.set_subtitle)
	cutscene.sequence_finished.connect(_on_ending_finished)
	cutscene.start_sequence(beats)


func skip_ending_credits() -> void:
	if ending_active:
		cutscene.skip()


func _on_ending_finished(_was_skipped: bool) -> void:
	ending_active = false
	credits_completed = true
	SessionManager.set_flag_once("ending_credits_viewed")
	hud.set_cutscene_mode(false)
	hud.set_subtitle("", "")
	player.controls_enabled = true
	hud.show_cast_feedback(SessionManager.ui("campaign.complete"))
	hud.refresh_status()


func return_to_postgame_hub() -> bool:
	return SessionManager.transition_to_visit("Entryhall_hub")


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	hud.set_pause_visible(paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
