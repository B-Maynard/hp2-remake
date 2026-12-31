extends RefCounted

# Shared rest pose in metres. The full uniform, shoes, hands and spectacles
# keep their imported materials. Only the portrait uses a facial shader.
const FACE = preload("performance.gdshader")
const FEATURES := Vector4(1.53, .042, 1.448, .143)
var role: String
var body: Node3D
var head: Node3D
var face: ShaderMaterial
var rig := Skeleton3D.new()
var skin := Skin.new()
var joints: Array[Vector3]
var seated: bool
var reach := Vector2.ZERO
var aim := Vector2.ZERO
var brace := 0.0
var emphasis := 0.0
var phase := 0.0


func setup(root: Node3D, key: String, sit: bool, meshes: Dictionary) -> void:
	role = key
	seated = sit
	phase = float(root.get_index()) * 1.93
	body = Node3D.new()
	root.add_child(body)
	head = Node3D.new()
	body.add_child(head)
	head.position = Vector3(0, 1.377, .011)
	body.add_child(rig)
	joints = [Vector3(.17, 1.28, -.01), Vector3(.268, 1.027, -.01), Vector3(.33, .757, .022)]
	for s in [-1, 1]:
		for i in 3:
			var bone := rig.get_bone_count()
			rig.add_bone("Joint_%d" % bone)
			if i > 0:
				rig.set_bone_parent(bone, bone - 1)
			var point := joints[i] * Vector3(s, 1, 1)
			var anchor := joints[i - 1] * Vector3(s, 1, 1) if i > 0 else Vector3.ZERO
			rig.set_bone_rest(bone, Transform3D(Basis.IDENTITY, point - anchor))
			skin.add_bind(bone, Transform3D(Basis.IDENTITY, -point))
	rig.reset_bone_poses()
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var id := str(mesh.name)
		var portrait := (
			id.begins_with("Head_")
			or id.begins_with("Spectacles_")
			or id in ["Student_Portrait", "Student_BaseHair", "Hair_Locks"]
		)
		var lower := (
			id.contains("Shoe")
			or id.contains("Cuff")
			or id == "Student_Twill"
			or id.begins_with("Skirt_")
		)
		if sit and lower:
			mesh.hide()
			continue
		if portrait:
			mesh.reparent(head, false)
			mesh.position = -head.position
			if id in ["Head_Face", "Student_Portrait"]:
				face = ShaderMaterial.new()
				face.shader = FACE
				face.set_shader_parameter("portrait", mesh.get_active_material(0).albedo_texture)
				face.set_shader_parameter("features", FEATURES)
				mesh.material_override = face
		elif not lower:
			mesh.reparent(body, false)
		if (
			id.begins_with("Hands_")
			or id.begins_with("Tailoring_")
			or id in ["Student_Sleeve", "Arms_Skin"]
		):
			var source := mesh.mesh
			if not meshes.has(source):
				meshes[source] = _bind(source)
			mesh.mesh = meshes[source]
			mesh.skin = skin
			mesh.skeleton = mesh.get_path_to(rig)
			mesh.extra_cull_margin = 1.0
		if sit and (id.begins_with("OuterRobe_") or id.begins_with("Hood_")):
			mesh.hide()


func _bind(source: Mesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	var a := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(vertices.size() * 4)
	weights.resize(vertices.size() * 4)
	for i in vertices.size():
		var p := vertices[i]
		var start := 3 if p.x > 0 else 0
		var width := .075
		var elbow := 1. - smoothstep(joints[1].y - width, joints[1].y + width, p.y)
		var wrist := 1. - smoothstep(joints[2].y - .015, joints[2].y + .038, p.y)
		for k in 3:
			bones[4 * i + k] = start + k
		weights[4 * i] = 1. - elbow
		weights[4 * i + 1] = elbow - wrist
		weights[4 * i + 2] = wrist
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = weights
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	result.surface_set_material(0, source.surface_get_material(0))
	return result


func _arm(side: int, goal: Vector3, amount: float) -> void:
	var offset := 0 if side < 0 else 3
	var mirror := Vector3(side, 1, 1)
	var shoulder := joints[0] * mirror
	var upper := (joints[1] - joints[0]) * mirror
	var lower := (joints[2] - joints[1]) * mirror
	var d := goal - shoulder
	var axis := d.normalized()
	var length := clampf(d.length(), .095, upper.length() + lower.length() - .003)
	var a := (length * length + upper.length_squared() - lower.length_squared()) / (2. * length)
	var pole := Vector3(side * .56, -1, -.48).slide(axis).normalized()
	var elbow := axis * a + pole * sqrt(maxf(0, upper.length_squared() - a * a))
	var q1 := Quaternion(upper.normalized(), elbow.normalized())
	var q2 := Quaternion(lower.normalized(), (axis * length - elbow).normalized())
	rig.set_bone_pose_rotation(offset, Quaternion.IDENTITY.slerp(q1, amount))
	rig.set_bone_pose_rotation(offset + 1, Quaternion.IDENTITY.slerp(q1.inverse() * q2, amount))
	rig.set_bone_pose_rotation(offset + 2, Quaternion(Vector3.RIGHT, .22 * amount))


func play(time: float, talk: float, mouth: float) -> void:
	var t := time + phase
	var breath := sin(t * 2.42)
	var tilt := .011 * breath
	var stress := .52 * talk + .48 * mouth
	body.rotation.x = tilt + emphasis * .085 + brace * .14 + .034 * stress
	body.rotation.y = .16 * aim.x + .023 * sin(t * 1.4) if not seated else 0.
	body.rotation.z = .015 * sin(t * 1.63) + .027 * stress
	body.position = Vector3(0, .003 * breath, -.85 * body.rotation.x)
	head.rotation = Vector3(
		aim.y + .017 * breath + .044 * talk - .048 * stress,
		aim.x - body.rotation.y + .033 * sin(t * 1.37),
		.02 * sin(t * 1.63) + .055 * emphasis
	)
	if face:
		face.set_shader_parameter("jaw", mouth)
		face.set_shader_parameter(
			"blink", 1. - smoothstep(.012, .091, abs(fposmod(t, 3.81) - 1.22))
		)
	for s in [-1, 1]:
		var amount := maxf(.10 + .045 * sin(t * 1.33 + s), reach.x if s < 0 else reach.y)
		var goal := Vector3((.34 + .099 * stress) * s, 1.12 + .14 * stress, .39)
		if seated:
			goal = Vector3(.22 * s, .919, .249).lerp(Vector3(.26 * s, 1.19, .45), brace)
			amount = 1.
		elif s == 1 and talk > 0.:
			amount = maxf(amount, .32 * talk)
		_arm(s, goal, amount)
