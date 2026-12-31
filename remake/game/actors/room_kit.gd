class_name RoomKit
extends RefCounted

## Reusable modular primitive architecture kit for authoring castle halls,
## classrooms, and challenge rooms with consistent scale, collision, and lighting.


## Pass a null material to keep only the collision body for imported artwork.
static func add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D, with_collision: bool = true) -> Node3D:
	var container: Node3D
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = pos
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		container = body
	else:
		container = Node3D.new()
		container.name = node_name
		container.position = pos

	parent.add_child(container)
	if mat == null:
		return container

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	container.add_child(mesh)
	return container


static func build_walled_hall(
	parent: Node3D,
	width: float,
	depth: float,
	wall_height: float = 5.5,
	floor_color: Color = Color(0.24, 0.25, 0.29),
	wall_color: Color = Color(0.30, 0.29, 0.34),
	collision_only: bool = false
) -> Node3D:
	var shell := Node3D.new()
	shell.name = "ModularHallShell"
	parent.add_child(shell)

	var floor_mat: StandardMaterial3D = null if collision_only else MaterialFactory.make_solid(floor_color, 0.85)
	var wall_mat: StandardMaterial3D = null if collision_only else MaterialFactory.make_solid(wall_color, 0.88)
	var trim_mat: StandardMaterial3D = null if collision_only else MaterialFactory.make_solid(Color(0.55, 0.45, 0.24), 0.5, 0.45)

	add_box(shell, "Floor", Vector3(0.0, -0.5, 0.0), Vector3(width, 1.0, depth), floor_mat)
	add_box(shell, "WallNorth", Vector3(0.0, wall_height * 0.5, -depth * 0.5), Vector3(width, wall_height, 1.0), wall_mat)
	add_box(shell, "WallSouth", Vector3(0.0, wall_height * 0.5, depth * 0.5), Vector3(width, wall_height, 1.0), wall_mat)
	add_box(shell, "WallWest", Vector3(-width * 0.5, wall_height * 0.5, 0.0), Vector3(1.0, wall_height, depth), wall_mat)
	add_box(shell, "WallEast", Vector3(width * 0.5, wall_height * 0.5, 0.0), Vector3(1.0, wall_height, depth), wall_mat)

	# Corner pillars & warm wall sconces for landmark readability.
	var half_w := width * 0.5 - 1.2
	var half_d := depth * 0.5 - 1.2
	var sconce_mat := MaterialFactory.make_solid(Color(1.0, 0.78, 0.36), 0.2, 0.0, Color(1.0, 0.72, 0.28), 2.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add_box(shell, "CornerPillar_%d_%d" % [int(sx), int(sz)], Vector3(sx * half_w, wall_height * 0.5, sz * half_d), Vector3(1.1, wall_height, 1.1), trim_mat)
			if not collision_only:
				add_box(shell, "Sconce_%d_%d" % [int(sx), int(sz)], Vector3(sx * (half_w - 0.65), 2.8, sz * (half_d - 0.65)), Vector3(0.35, 0.5, 0.35), sconce_mat, false)

	return shell
