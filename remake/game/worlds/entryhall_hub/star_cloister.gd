extends RefCounted

## The GLB is a library of independent parts with shared meshes and materials.
const KIT = preload("res://presentation/models/star_cloister.glb")
const BAY := 5.8
const HALF_SPAN := 14.5
const HOUSES := [Color("de2342"), Color("10ac69"), Color("286ae4"), Color("ffae21")]
const BADGES := ["Lion", "Serpent", "Eagle", "Badger"]


static func _library() -> Node:
	var source := KIT.instantiate()
	var finishes := {}
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var finish := mesh.name.get_slice("_", 1)
		var scale := Vector3.ONE * 1.14
		var strength := 0.36
		if finish in ["Oak", "Walnut"]:
			# Vertical planks and horizontal beams need separate grain directions.
			var plank := mesh.name.begins_with("Gateway")
			scale = Vector3(3.5, 0.27, 1) if plank else Vector3(0.27, 3.5, 1)
			strength = 0.26
			if plank:
				finish += "_plank"
		elif finish in ["Velvet", "Hem", "Brocade"]:
			scale = Vector3(4.0, 4.0, 1)
			strength = 0.18
		elif finish not in ["Ash", "Dusk", "Clay", "Chalk", "Slate", "Pewter", "Flint", "Pearl"]:
			continue
		# Blend projection axes as the vault curves from horizontal to vertical.
		# Keep the softer stone finish local to the roof, including its ribs.
		var vault := mesh.name.begins_with("Vault_")
		if vault:
			finish += "_vault"
			strength = 0.13
			scale = Vector3.ONE * 0.7
		if not finishes.has(finish):
			var mat := mesh.get_active_material(0).duplicate() as StandardMaterial3D
			mat.albedo_texture = preload("res://presentation/materials/stone_grain.tres")
			mat.normal_enabled = true
			mat.normal_texture = preload("res://presentation/materials/stone_normal.tres")
			mat.normal_scale = strength
			mat.uv1_scale = scale
			if vault:
				mat.uv1_triplanar = true
				mat.uv1_world_triplanar = true
				mat.uv1_triplanar_sharpness = 2.0
				mat.roughness = 0.85
			finishes[finish] = mat
		mesh.material_override = finishes[finish]
	return source


static func _place(source: Node, piece: String, parent: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	var model := source.get_child(0).get_node(piece).duplicate() as Node3D
	model.position = pos
	model.rotation.y = yaw
	parent.add_child(model, true)
	return model


static func _tint(piece: Node3D, surface: String, color: Color, energy: float) -> void:
	var mesh: MeshInstance3D = piece.get_node(surface)
	mesh.material_override = MaterialFactory.make_solid(color, 0.3, 0.15, color, energy)


static func _install_doors(source: Node, portals: Node3D) -> void:
	for portal: PortalTrigger in portals.get_children():
		if portal.doorway != null:
			continue
		var door := source.get_child(0).get_node("Gateway").duplicate() as Node3D
		# The south triggers face out. Their detection volumes stay unchanged.
		if portal.position.z > 13.0:
			door.rotation.y = PI
		door.position = door.basis.z * -0.25
		_tint(door, "Gateway_Honey", portal.accent_color, 1.7)
		var pennon := _place(source, "Pennon", door, Vector3(0, 6.32, -0.47))
		pennon.scale.y = 0.70
		_tint(pennon, "Pennon_Velvet", portal.accent_color.darkened(0.36), 0.0)
		portal.doorway = door


static func _wall(source: Node, shell: Node3D, yaw: float, count: int, windows: Array) -> void:
	var wall := Node3D.new()
	wall.rotation.y = yaw
	wall.position = -wall.basis.z * (HALF_SPAN + 0.06)
	shell.add_child(wall)
	var span := 2.0 * HALF_SPAN / count
	for i in count:
		var pos := Vector3((i + 0.5) * span - HALF_SPAN, 0, 0)
		var bay := _place(source, "Ashlar", wall, pos)
		bay.scale.x = span / BAY
		if i in windows:
			_place(source, "Window", wall, pos)
		if i == 0:
			continue
		var joint := pos - Vector3.RIGHT * span * 0.5
		_place(source, "Pier", wall, joint)
		# Keep the two sconces above the canopy finials on the counter wall.
		var lift := 1.47 if yaw == 0.0 and absf(joint.x) < BAY else 0.0
		var lamp := _place(source, "Lamp", wall, joint + Vector3(0, lift, 0.43))
		var glow := OmniLight3D.new()
		glow.position = Vector3(0, 2.85, 0.65)
		glow.light_color = Color("ffaf63")
		glow.light_energy = 2.45
		glow.omni_range = 5.8
		lamp.add_child(glow)


static func _roof(source: Node, shell: Node3D) -> void:
	# Five bays by four, matching the spacing of the piers on each wall.
	var span := HALF_SPAN / 2
	for z in 4:
		var center := (z - 1.5) * span
		for x in range(-2, 3):
			var vault := _place(source, "Vault", shell, Vector3(x * BAY, 7, center))
			vault.rotation.x = PI
			vault.scale.z = span / BAY
		if z > 0:
			_place(source, "Beam", shell, Vector3(0, 7, center - span / 2))
	for x in [-1, 1]:
		for z in [-1, 1]:
			var pos := Vector3(x * BAY, 5.15, z * span)
			_place(source, "Wheel", shell, pos)
			_place(source, "Candles", shell, pos)
			var light := OmniLight3D.new()
			light.position = pos - Vector3.UP * 0.8
			light.light_color = Color("ffc17e")
			light.light_energy = 3.6
			light.omni_range = 8.0
			shell.add_child(light)


static func furnish(shell: Node3D, portals: Node3D) -> void:
	var source := _library()
	_install_doors(source, portals)
	for x in range(-2, 3):
		for z in range(-2, 3):
			var pos := Vector3(x * BAY, 0, z * BAY)
			_place(source, "Paving", shell, pos, (x + z) * PI / 2)
	_roof(source, shell)
	_wall(source, shell, 0, 5, [0, 4])
	_wall(source, shell, PI, 5, [0, 3, 4])
	_wall(source, shell, PI / 2, 4, [0, 3])
	_wall(source, shell, -PI / 2, 4, [0, 3])
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_place(source, "Pier", shell, Vector3(sx * 13.8, 0, sz * 13.8))
	_place(source, "Runner", shell, Vector3.ZERO)
	_place(source, "Dais", shell, Vector3(0, 0, -10.5))
	_place(source, "Mosaic", shell, Vector3(0, 1.2, -10.5))
	_counters(source, shell)
	source.free()


static func _counters(source: Node, shell: Node3D) -> void:
	var crystal := ShaderMaterial.new()
	crystal.shader = preload("res://presentation/materials/blown_glass.gdshader")
	# Center each pair in the clear wall between the embossed door frames.
	var offsets := [-4.23, -2.07, 2.07, 4.23]
	for i in HOUSES.size():
		var glass := _place(source, "Hourglass", shell, Vector3(offsets[i], 0, -13.4))
		var vessel: MeshInstance3D = glass.get_node("Hourglass_Crystal")
		vessel.material_override = crystal
		vessel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var color: Color = HOUSES[i]
		_tint(glass, "Hourglass_Enamel", color.darkened(0.43), 0.06)
		_tint(glass, "Hourglass_Heart", color.darkened(0.22), 0.23)
		_tint(glass, "Hourglass_Jewels", color, 0.42)
		_tint(glass, "Hourglass_Flash", color.lightened(0.38), 0.56)
		_place(source, BADGES[i], glass, Vector3.ZERO)
