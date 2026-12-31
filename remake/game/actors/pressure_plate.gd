class_name PressurePlate
extends Area3D

## Floor pressure plate linked to `remake-core`'s deterministic PressurePlatePuzzle.

signal puzzle_unlocked(newly_awarded: bool)
signal plate_state_changed(activated: bool)

@export var stable_id: String = ""
@export var puzzle_id: String = ""
@export var expected_block_id: String = ""
@export var exit_id: String = ""
@export var progress_flag: String = ""
@export var plate_size: Vector3 = Vector3(1.8, 0.14, 1.8)

var activated: bool = false
var _center_mat: StandardMaterial3D = null


func _ready() -> void:
	_ensure_geometry()
	body_entered.connect(_on_body_entered)
	if SessionManager.bridge != null:
		SessionManager.bridge.register_plate_puzzle(
			puzzle_id,
			expected_block_id,
			stable_id,
			exit_id,
			progress_flag
		)
	if progress_flag != "" and SessionManager.has_flag(progress_flag):
		_set_visual_activated(true)


func _ensure_geometry() -> void:
	if get_node_or_null("CollisionShape3D") == null:
		var shape := BoxShape3D.new()
		shape.size = Vector3(plate_size.x, 0.8, plate_size.z)
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		col.shape = shape
		col.position = Vector3(0.0, 0.4, 0.0)
		add_child(col)

	if get_node_or_null("VisualRoot") == null:
		var root := Node3D.new()
		root.name = "VisualRoot"
		add_child(root)

		var frame := MeshInstance3D.new()
		var frame_box := BoxMesh.new()
		frame_box.size = plate_size
		frame.mesh = frame_box
		frame.position = Vector3(0.0, plate_size.y * 0.5, 0.0)
		frame.material_override = MaterialFactory.make_solid(Color(0.55, 0.43, 0.22), 0.45, 0.6)
		root.add_child(frame)

		var center := MeshInstance3D.new()
		var center_box := BoxMesh.new()
		center_box.size = Vector3(plate_size.x * 0.72, plate_size.y + 0.04, plate_size.z * 0.72)
		center.mesh = center_box
		center.position = Vector3(0.0, plate_size.y * 0.5 + 0.02, 0.0)
		_center_mat = MaterialFactory.make_solid(
			Color(0.88, 0.60, 0.18),
			0.35,
			0.2,
			Color(0.88, 0.55, 0.12),
			0.55
		)
		center.material_override = _center_mat
		root.add_child(center)


func _is_target_within_plate(target: SpellTarget) -> bool:
	var dx := absf(target.global_position.x - global_position.x)
	var dz := absf(target.global_position.z - global_position.z)
	return dx <= plate_size.x * 0.7 and dz <= plate_size.z * 0.7


func _on_body_entered(body: Node3D) -> void:
	if body is SpellTarget and _is_target_within_plate(body):
		check_block_overlap(body)


func check_block_overlap(target: SpellTarget) -> Dictionary:
	if SessionManager.bridge == null:
		return {"exit_unlocked": false, "newly_awarded": false}
	var raw: String = SessionManager.bridge.trigger_plate_overlap_json(puzzle_id, target.stable_id)
	var parsed = JSON.parse_string(raw)
	var result: Dictionary = parsed if parsed is Dictionary else {}
	if result.get("plate_activated", false):
		_set_visual_activated(true)
	if result.get("exit_unlocked", false):
		puzzle_unlocked.emit(bool(result.get("newly_awarded", false)))
	return result


func _physics_process(_delta: float) -> void:
	if activated:
		return
	for body in get_overlapping_bodies():
		if body is SpellTarget and body.stable_id == expected_block_id and _is_target_within_plate(body):
			check_block_overlap(body)
			return


func reset_plate() -> void:
	if SessionManager.bridge != null:
		SessionManager.bridge.reset_plate_puzzle(puzzle_id)
	_set_visual_activated(false)


func _set_visual_activated(value: bool) -> void:
	activated = value
	if _center_mat != null:
		if value:
			_center_mat.albedo_color = Color(0.22, 0.88, 0.52)
			_center_mat.emission = Color(0.22, 0.92, 0.52)
			_center_mat.emission_energy_multiplier = 1.4
		else:
			_center_mat.albedo_color = Color(0.88, 0.60, 0.18)
			_center_mat.emission = Color(0.88, 0.55, 0.12)
			_center_mat.emission_energy_multiplier = 0.55
	plate_state_changed.emit(value)
