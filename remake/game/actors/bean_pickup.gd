class_name BeanPickup
extends Area3D

## Unique collectible Bertie Bott's Every Flavour Bean.
## Once collected, stays removed across revisits and save/load cycles.

@export var stable_id: String = ""
@export var bean_value: int = 1
@export var tint: Color = Color(0.95, 0.35, 0.45)

var _visual: MeshInstance3D = null


func _ready() -> void:
	if stable_id != "" and SessionManager.has_collected(stable_id):
		queue_free()
		return
	_build_geometry()
	body_entered.connect(_on_body_entered)


func _build_geometry() -> void:
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.55
	col.shape = sphere
	add_child(col)

	_visual = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.14
	cap.height = 0.34
	_visual.mesh = cap
	_visual.rotation_degrees = Vector3(25.0, 0.0, 20.0)
	_visual.material_override = MaterialFactory.make_solid(tint, 0.25, 0.15, tint, 0.45)
	add_child(_visual)


func _process(delta: float) -> void:
	if _visual != null:
		_visual.rotate_y(delta * 2.2)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		if SessionManager.collect_unique_item(stable_id, bean_value):
			LocalAudio.effect("bernie_beans")
			queue_free()
