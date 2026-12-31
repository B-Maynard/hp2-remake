extends Node3D

const Scenery = preload("res://presentation/storm/scenery.gd")
const Finishes = preload("res://presentation/storm/finishes.gd")

## M2 Intermediate travel visit: `FlyingFordCutScene`
## The external PC opening library supplies the sets and cast. Keep the standalone diorama fallback.

@onready var cutscene: CutscenePlayer = $CutscenePlayer
@onready var hud: GameHud = $GameHud
@onready var camera: Camera3D = $Camera3D

var _car_node: Node3D = null
var _clouds: Array[Node3D] = []
var _elapsed: float = 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.current = true
	if not preload("res://presentation/opening/flight.gd").new().setup(self, camera):
		_build_flight_diorama()

	hud.set_cutscene_mode(true)
	cutscene.beat_changed.connect(hud.set_subtitle)
	cutscene.sequence_finished.connect(_on_sequence_finished)
	cutscene.start_sequence(SessionManager.get_dialogue_beats("flying_ford"))


func _build_flight_diorama() -> void:
	Scenery.sky(camera, true)
	var root := Node3D.new()
	root.name = "FlightDiorama"
	add_child(root)

	_car_node = Node3D.new()
	_car_node.name = "FlyingCar"
	root.add_child(_car_node)
	var kit := Scenery.new()
	kit.add("Saloon", Vector3.ZERO, PI/2)
	kit.flush(_car_node)
	_add_box(_car_node, "TailGlowL", Vector3(-0.6, 0.1, 2.02), Vector3(0.3, 0.22, 0.1), MaterialFactory.make_solid(Color(1.0, 0.2, 0.2), 0.2, 0.0, Color(1.0, 0.2, 0.2), 2.0))
	_add_box(_car_node, "TailGlowR", Vector3(0.6, 0.1, 2.02), Vector3(0.3, 0.22, 0.1), MaterialFactory.make_solid(Color(1.0, 0.2, 0.2), 0.2, 0.0, Color(1.0, 0.2, 0.2), 2.0))

	for i in range(8):
		var cloud := Node3D.new()
		cloud.position = Vector3((i % 2 * 2 - 1) * (4.5 + (i % 3) * 2.5), -2.5 + (i % 3) * 1.1, -6.0 - i * 5.0)
		root.add_child(cloud)
		kit.add("Cloud", Vector3.ZERO, i*.35)
		kit.flush(cloud)
		_clouds.append(cloud)

	kit.add("Turret", Vector3(-5.,11.,-44.), 0., Vector3.ONE*1.62)
	kit.add("Turret", Vector3(5.2,13.2,-44.), 0., Vector3.ONE*1.8)
	for x in [-3., 0., 3.]:
		kit.add("Lancet", Vector3(x, 1., -40.))
	kit.flush(root)
	# Distant castle silhouette ahead.
	var castle_mat := Finishes.surface("wall", Color(0.16, 0.18, 0.26), 0.88)
	_add_box(root, "CastleKeep", Vector3(0, -1.5, -44.0), Vector3(14.0, 12.0, 8.0), castle_mat)
	_add_box(root, "CastleSpireL", Vector3(-5.0, 6.0, -44.0), Vector3(3.2, 10.0, 3.2), castle_mat)
	_add_box(root, "CastleSpireR", Vector3(5.2, 7.2, -44.0), Vector3(3.6, 12.0, 3.6), castle_mat)


func _add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = node_name
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = mat
	parent.add_child(m)
	return m


func _process(delta: float) -> void:
	_elapsed += delta
	if _car_node != null:
		_car_node.position.y = sin(_elapsed * 3.0) * 0.35
		_car_node.rotation.z = sin(_elapsed * 2.1) * 0.08
	for c in _clouds:
		c.position.z += delta * 14.0
		if c.position.z > 12.0:
			c.position.z -= 48.0


func skip_cutscene() -> void:
	cutscene.skip()


func _on_sequence_finished(was_skipped: bool) -> void:
	SessionManager.record_event("flying_ford_finished:skipped=%s" % str(was_skipped))
	SessionManager.set_flag_once("intro_ford_done")
	SessionManager.transition_to_visit("Adv1Willow")
