class_name PortalTrigger
extends Area3D

## Glowing modular doorway trigger for bidirectional hub/visit travel.

@export var stable_id: String = ""
@export var target_visit: String = ""
@export var required_flag: String = ""
@export var required_spell: String = ""
@export var label_text: String = "Portal"
@export var accent_color: Color = Color(0.28, 0.72, 1.0)

var doorway: Node3D
var _portal_mat: StandardMaterial3D = null


func _ready() -> void:
	_build_geometry()
	body_entered.connect(_on_body_entered)


func _build_geometry() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 3.0, 1.2)
	col.shape = box
	col.position = Vector3(0.0, 1.5, 0.0)
	add_child(col)

	if doorway != null:
		add_child(doorway)
		return

	var frame_mat := MaterialFactory.make_solid(Color(0.34, 0.32, 0.36), 0.8)
	for side in [-1.25, 1.25]:
		var post := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(0.35, 3.2, 0.5)
		post.mesh = pbox
		post.position = Vector3(side, 1.6, 0.0)
		post.material_override = frame_mat
		add_child(post)

	var top := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(2.9, 0.4, 0.55)
	top.mesh = tbox
	top.position = Vector3(0.0, 3.2, 0.0)
	top.material_override = frame_mat
	add_child(top)

	var glow := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(2.1, 2.8, 0.14)
	glow.mesh = gbox
	glow.position = Vector3(0.0, 1.45, 0.0)
	_portal_mat = MaterialFactory.make_solid(accent_color, 0.25, 0.1, accent_color, 1.1)
	glow.material_override = _portal_mat
	add_child(glow)


func is_unlocked() -> bool:
	if required_flag != "" and not SessionManager.has_flag(required_flag):
		return false
	if required_spell != "" and SessionManager.bridge != null and not SessionManager.bridge.has_spell(required_spell):
		return false
	return true


func activate_portal() -> bool:
	if target_visit == "" or not is_unlocked():
		return false
	SessionManager.pending_restore_transform = false
	return SessionManager.transition_to_visit(target_visit)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		# Defer scene teardown until the physics server has finished emitting overlaps.
		activate_portal.call_deferred()
