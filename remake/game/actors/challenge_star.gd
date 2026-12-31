class_name ChallengeStar
extends Area3D

## Collectible Challenge Star pickup used inside timed spell challenge courses.

signal collected(star_id: String)

@export var stable_id: String = ""

var _mesh: MeshInstance3D = null


func _ready() -> void:
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.75
	col.shape = sphere
	add_child(col)

	_mesh = MeshInstance3D.new()
	var prism := BoxMesh.new()
	prism.size = Vector3(0.55, 0.55, 0.55)
	_mesh.mesh = prism
	_mesh.rotation_degrees = Vector3(45.0, 45.0, 0.0)
	_mesh.material_override = MaterialFactory.make_solid(
		Color(1.0, 0.84, 0.22),
		0.2,
		0.5,
		Color(1.0, 0.82, 0.18),
		1.4
	)
	add_child(_mesh)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _mesh != null:
		_mesh.rotate_y(delta * 2.5)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		collect_now()


func collect_now() -> bool:
	if SessionManager.bridge == null:
		return false
	if SessionManager.bridge.collect_challenge_star(stable_id):
		collected.emit(stable_id)
		queue_free()
		return true
	return false
