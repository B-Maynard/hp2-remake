class_name LockedGate
extends Node3D

## Primitive twin-leaf archway gate that remains solid while locked and slides open on unlock.

@export var stable_id: String = ""
@export var unlocked: bool = false

var _left_leaf: StaticBody3D = null
var _right_leaf: StaticBody3D = null
var _status_mat: StandardMaterial3D = null
var _open_progress: float = 0.0


func _ready() -> void:
	_build_geometry()
	_apply_gate_state(true)


func _build_geometry() -> void:
	var pillar_mat := MaterialFactory.make_solid(Color(0.30, 0.30, 0.33), 0.85)
	var iron_mat := MaterialFactory.make_solid(Color(0.16, 0.18, 0.22), 0.45, 0.75)

	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.5, 3.6, 0.6)
		post.mesh = box
		post.position = Vector3(side * 1.55, 1.8, 0.0)
		post.material_override = pillar_mat
		add_child(post)

	var lintel := MeshInstance3D.new()
	var lbox := BoxMesh.new()
	lbox.size = Vector3(3.8, 0.55, 0.7)
	lintel.mesh = lbox
	lintel.position = Vector3(0.0, 3.6, 0.0)
	lintel.material_override = pillar_mat
	add_child(lintel)

	var orb := MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = 0.22
	smesh.height = 0.44
	orb.mesh = smesh
	orb.position = Vector3(0.0, 3.6, 0.38)
	_status_mat = MaterialFactory.make_solid(Color(0.88, 0.22, 0.22), 0.3, 0.1, Color(0.95, 0.22, 0.22), 1.0)
	orb.material_override = _status_mat
	add_child(orb)

	_left_leaf = _make_leaf("LeftLeaf", Vector3(-0.65, 1.6, 0.0), iron_mat)
	_right_leaf = _make_leaf("RightLeaf", Vector3(0.65, 1.6, 0.0), iron_mat)
	add_child(_left_leaf)
	add_child(_right_leaf)


func _make_leaf(node_name: String, pos: Vector3, mat: StandardMaterial3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos

	var shape := BoxShape3D.new()
	shape.size = Vector3(1.25, 3.2, 0.25)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = shape
	body.add_child(col)

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.25, 3.2, 0.25)
	mesh.mesh = box
	mesh.material_override = mat
	body.add_child(mesh)
	return body


func unlock() -> void:
	unlocked = true
	_apply_gate_state(false)


func lock() -> void:
	unlocked = false
	_apply_gate_state(false)


func _apply_gate_state(immediate: bool) -> void:
	if immediate:
		_open_progress = 1.0 if unlocked else 0.0
	if _status_mat != null:
		if unlocked:
			_status_mat.albedo_color = Color(0.24, 0.92, 0.48)
			_status_mat.emission = Color(0.24, 0.92, 0.48)
		else:
			_status_mat.albedo_color = Color(0.88, 0.22, 0.22)
			_status_mat.emission = Color(0.95, 0.22, 0.22)
	_update_leaf_positions()


func _process(delta: float) -> void:
	var target := 1.0 if unlocked else 0.0
	if not is_equal_approx(_open_progress, target):
		_open_progress = move_toward(_open_progress, target, delta * 2.2)
		_update_leaf_positions()


func _update_leaf_positions() -> void:
	if _left_leaf == null or _right_leaf == null:
		return
	var offset := lerpf(0.65, 1.95, _open_progress)
	_left_leaf.position.x = -offset
	_right_leaf.position.x = offset
	var disable_col := unlocked
	(_left_leaf.get_node("CollisionShape3D") as CollisionShape3D).set_deferred("disabled", disable_col)
	(_right_leaf.get_node("CollisionShape3D") as CollisionShape3D).set_deferred("disabled", disable_col)
