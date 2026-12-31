extends Node

func _ready() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("TEST_FAIL: " + message)
	get_tree().quit(1)


func _run() -> void:
	SessionManager.transition_to_visit("Entryhall_hub")
	await get_tree().scene_changed
	var hall := get_tree().current_scene
	var player: PlayerController = hall.get_node("Player")
	var camera: Camera3D = player.get_node("CameraPivot/SpringArm3D/Camera3D")
	if camera.position.z < 1.0:
		_fail("Entry Hall camera starts inside Harry")
		return
	var shell := hall.get_node("ModularHallShell")
	var floor_shape: CollisionShape3D = shell.get_node("Floor").get_child(0)
	if not is_equal_approx(floor_shape.global_position.y + floor_shape.shape.size.y / 2, 0.0):
		_fail("Collision floor moved")
		return
	for side in ["North", "South", "East", "West"]:
		var wall: CollisionShape3D = shell.get_node("Wall" + side).get_child(0)
		var half: Vector3 = wall.shape.size * 0.5
		var inner := wall.global_position.abs() - half
		if not is_equal_approx(maxf(inner.x, inner.z), 14.5):
			_fail("Wall moved on " + side)
			return

	var paving := shell.find_children("Paving_Grout", "MeshInstance3D", true, false)
	var bounds := AABB()
	for panel: MeshInstance3D in paving:
		var box := panel.global_transform * panel.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	if paving.size() != 25 or not bounds.size.is_equal_approx(Vector3(29, 0.061, 29)):
		_fail("Unexpected paving coverage " + str(bounds))
		return
	var flags := shell.find_children("Paving_Flint", "MeshInstance3D", true, false)
	if flags.size() != 25:
		_fail("Missing flagstones")
		return
	for flag: MeshInstance3D in flags:
		var surface := flag.get_active_material(0) as StandardMaterial3D
		if not surface.normal_enabled or not surface.normal_texture or absf(flag.get_aabb().end.y) > 0.005:
			_fail("Flagstone height or normal map changed")
			return

	# A flat-shaded strip has one normal per triangle. On a curved web
	# the normals should vary across each triangle, even at texture seams.
	var web := shell.find_child("Vault_Slate", true, false) as MeshInstance3D
	if not web or not web.get_active_material(0).uv1_world_triplanar:
		_fail("Missing continuous vault texture projection")
		return
	var normals: PackedVector3Array = web.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = web.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var a := normals[indices[i]]
		if a.is_equal_approx(normals[indices[i + 1]]) and a.is_equal_approx(normals[indices[i + 2]]):
			_fail("Flat shading on the curved ceiling")
			return

	var portals := hall.get_node("Portals")
	if portals.get_child_count() != 9:
		_fail("Missing travel portal")
		return
	for portal: PortalTrigger in portals.get_children():
		var shapes := portal.find_children("*", "CollisionShape3D", true, false)
		if shapes.size() != 1 or not shapes[0].shape.size.is_equal_approx(Vector3(2.4, 3, 1.2)):
			_fail("Travel volume changed on " + portal.name)
			return
		var door := portal.doorway
		if not door or not door.has_node("Gateway_Honey") or door.global_basis.z.dot(portal.position) >= 0:
			_fail("Missing or reversed doorway on " + portal.name)
			return
	var vessels := shell.find_children("Hourglass_Crystal", "MeshInstance3D", true, false)
	if vessels.size() != 4:
		_fail("Expected four separate glass vessels")
		return
	var colors := {}
	var badges := ["Lion", "Serpent", "Eagle", "Badger"]
	for i in vessels.size():
		var vessel := vessels[i] as MeshInstance3D
		var counter := vessel.get_parent() as Node3D
		if not counter.has_node(badges[i]) or not vessel.material_override is ShaderMaterial:
			_fail("Missing relief badge or clear glass shader on " + badges[i])
			return
		# Check the assembled relief in counter space, including the mounting depth.
		var badge: Node3D = counter.get_node(badges[i])
		var relief := AABB()
		for detail: MeshInstance3D in badge.find_children("*", "MeshInstance3D", true, false):
			var local := counter.global_transform.affine_inverse() * detail.global_transform
			var piece := local * detail.get_aabb()
			relief = relief.merge(piece) if relief.has_volume() else piece
		if relief.size.y < 0.24 or relief.position.z < 0.49 or relief.end.z > 0.54:
			_fail("Missing or misplaced raised animal on " + badges[i])
			return
		for finish in ["Jewels", "Heart", "Flash", "Bronze", "Ormolu", "Enamel"]:
			if not counter.has_node("Hourglass_" + finish):
				_fail("Missing hourglass finish " + finish)
				return
		var stones: MeshInstance3D = counter.get_node("Hourglass_Jewels")
		var gems := stones.get_active_material(0) as StandardMaterial3D
		colors[gems.albedo_color] = true
	if colors.size() != 4:
		_fail("Each counter needs its own jewel color")
		return
	print("TEST_PASS: cloister paving, walls, nine portal frames and four jeweled counters")
	get_tree().quit()
