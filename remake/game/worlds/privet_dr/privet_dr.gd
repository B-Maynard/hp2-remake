extends Node3D

const Scenery = preload("res://presentation/storm/scenery.gd")
const Finishes = preload("res://presentation/storm/finishes.gd")

## M2 Opening visit: `PrivetDr`
## The external PC opening library supplies the sets and cast. Keep the standalone diorama fallback.
## Natural playback and Skip share one completion path into `FlyingFordCutScene`.

@onready var cutscene: CutscenePlayer = $CutscenePlayer
@onready var hud: GameHud = $GameHud
@onready var camera: Camera3D = $Camera3D

var _car_node: Node3D = null
var _elapsed: float = 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.current = true
	if not preload("res://presentation/opening/privet.gd").new().setup(self, camera):
		_build_diorama()

	hud.set_cutscene_mode(true)
	cutscene.beat_changed.connect(hud.set_subtitle)
	cutscene.sequence_finished.connect(_on_sequence_finished)
	cutscene.start_sequence(SessionManager.get_dialogue_beats("privet_dr"))


func _build_diorama() -> void:
	Scenery.sky(camera, false)
	var env_node := Node3D.new()
	env_node.name = "PrivetDiorama"
	add_child(env_node)

	# Road & lawn.
	_add_box(env_node, "Lawn", Vector3(0, -0.25, 0), Vector3(58, .5, 48), Finishes.surface("turf", Color(0.11, 0.22, 0.12), 0.9))
	_add_box(env_node, "Road", Vector3(0, -0.185, 6.5), Vector3(58, .4, 6), Finishes.surface("dirt", Color(0.14, 0.15, 0.18), 0.92))

	# Number Four.
	_add_box(env_node, "HouseBody", Vector3(0, 3.0, -5.0), Vector3(10.0, 6.0, 6.0), Finishes.surface("brick", Color(0.46, 0.29, 0.24), 0.85))
	_add_box(env_node, "BedroomWindow", Vector3(2.2, 4.1, -1.95), Vector3(1.8, 1.5, 0.12), MaterialFactory.make_solid(Color(1.0, 0.86, 0.45), 0.2, 0.0, Color(1.0, 0.82, 0.38), 1.8))

	# Street lamp.
	_add_box(env_node, "LampPost", Vector3(-6.2, 2.3, 3.2), Vector3(0.24, 4.6, 0.24), Finishes.surface("metal", Color(0.15, 0.17, 0.20), 0.5, 0.6))
	var glow := OmniLight3D.new()
	glow.position = Vector3(-6.2,4.45,3.92)
	glow.light_color = Color("ffbd69")
	glow.light_energy = 4.
	glow.omni_range = 8.
	env_node.add_child(glow)

	# Turquoise flying car hovering outside the upstairs window.
	_car_node = Node3D.new()
	_car_node.name = "FlyingCar"
	_car_node.position = Vector3(2.4, 3.4, 1.6)
	env_node.add_child(_car_node)
	var kit := Scenery.new()
	kit.add("Saloon")
	kit.flush(_car_node)
	kit.add("Gable", Vector3(0.,6.,-5.))
	kit.add("Chimney", Vector3(-3.8, 6.65, -5.))
	kit.add("Town", Vector3(0.,-0.1,-14.))
	kit.add("Lantern", Vector3(-6.2,4.5,3.2), 0., Vector3.ONE*1.52)
	for x in [-2.2, 2.2]:
		for y in [1.65, 4.1]:
			var center := Vector3(x, y, -1.89)
			kit.add("Sash", center)
			if x < 0. or y < 2.:
				_add_box(env_node, "Glass", center - Vector3.BACK*.065, Vector3(1.8,1.5,.12), Finishes.surface("metal", Color("233344")))
	_add_box(env_node, "Door", Vector3(0.,1.18,-1.94), Vector3(1.32,2.36,.15), Finishes.surface("oak", Color("553325")))
	kit.add("Lantern", Vector3(.93, 2., -2.))
	for i in 28:
		kit.add("Tuft", Vector3(i-14, 0., 3.), i*.63)
	kit.flush(env_node)
	_add_box(_car_node, "HeadlightL", Vector3(1.97, 0.05, -0.5), Vector3(0.12, 0.28, 0.28), MaterialFactory.make_solid(Color(1.0, 0.96, 0.75), 0.1, 0.0, Color(1.0, 0.95, 0.72), 2.5))
	_add_box(_car_node, "HeadlightR", Vector3(1.97, 0.05, 0.5), Vector3(0.12, 0.28, 0.28), MaterialFactory.make_solid(Color(1.0, 0.96, 0.75), 0.1, 0.0, Color(1.0, 0.95, 0.72), 2.5))


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	m.name = node_name
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = mat
	parent.add_child(m)


func _process(delta: float) -> void:
	_elapsed += delta
	if _car_node != null:
		_car_node.position.y = 3.4 + sin(_elapsed * 2.4) * 0.22
		_car_node.rotation.z = sin(_elapsed * 1.5) * 0.04


func skip_cutscene() -> void:
	cutscene.skip()


func _on_sequence_finished(was_skipped: bool) -> void:
	SessionManager.record_event("privet_finished:skipped=%s" % str(was_skipped))
	SessionManager.set_flag_once("intro_privet_done")
	SessionManager.transition_to_visit("FlyingFordCutScene")
