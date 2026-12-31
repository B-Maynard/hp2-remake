extends RefCounted

const KIT = preload("res://presentation/models/storm.glb")
const Finishes = preload("finishes.gd")
const FINISHES := {
	"Lime": "stone", "Ash": "stone", "Bark": "bark", "Oak": "oak",
	"Ivy": "turf", "Moss": "turf", "Sage": "turf", "Lead": "metal",
	"Bronze": "metal", "Blue": "metal", "Brick": "brick", "Roof": "tile",
	"Sea": "fabric", "Wine": "fabric", "Indigo": "fabric",
}
var _parts := {}
var _batches := {}


func _init() -> void:
	var source := KIT.instantiate()
	var surfaces := {}
	for piece in source.get_child(0).get_children():
		var layers := []
		for layer: MeshInstance3D in piece.get_children():
			var finish := layer.name.get_slice("_", 1)
			if not surfaces.has(finish):
				var mat := layer.get_active_material(0) as StandardMaterial3D
				if finish == "Mist":
					var mist := ShaderMaterial.new()
					mist.shader = preload("mist.gdshader")
					mist.set_shader_parameter("vapour", preload("grain.png"))
					surfaces[finish] = mist
				elif FINISHES.has(finish):
					surfaces[finish] = Finishes.surface(FINISHES[finish], mat.albedo_color, mat.roughness, mat.metallic)
				else:
					surfaces[finish] = mat
			layers.append([layer.mesh, surfaces[finish]])
		_parts[String(piece.name)] = layers
	source.free()


func add(piece: String, at := Vector3.ZERO, yaw := 0., size := Vector3.ONE) -> void:
	if not _batches.has(piece):
		_batches[piece] = []
	_batches[piece].append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), at))


# Keep section bounds separate for frustum culling. All placement is visual only.
func flush(parent: Node3D) -> void:
	for key: String in _batches:
		var copies: Array = _batches[key]
		var group := Node3D.new()
		group.name = key
		parent.add_child(group, true)
		for layer: Array in _parts[key]:
			var mesh := MultiMesh.new()
			mesh.transform_format = MultiMesh.TRANSFORM_3D
			mesh.mesh = layer[0]
			mesh.instance_count = copies.size()
			for i in copies.size():
				mesh.set_instance_transform(i, copies[i])
			var draw := MultiMeshInstance3D.new()
			draw.multimesh = mesh
			draw.material_override = layer[1]
			if key in ["Tuft", "Trail", "Cloud", "Town"]:
				draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(draw)
	_batches.clear()


func street(parent: Node3D) -> void:
	add("Rug", Vector3(14.57, 4.036, -18.33))
	# Leave the open window clear for the owl and the departing car.
	# Frame the existing glazed openings along the owl's approach.
	for x in [-5.38, 2.69, 21.51, 32.25, 40.32, 51.07, 59.14]:
		add("Sash", Vector3(x, 6.05, -21.68), PI, Vector3(1.49, 1.35, .8))
	for x in [-3.87, 14.95, 33.76, 52.58]:
		add("Sash", Vector3(x, 2.35, -21.68), PI, Vector3(1.49, 1.35, .8))
	for x in [13.53, 16.04]:
		add("Lantern", Vector3(x, 5.98, -21.51), PI, Vector3.ONE * .62)
	for x in [7.39, 12.77]:
		add("Stacks", Vector3(x, .37, 131.70), PI)
	for z in [126., 128.69]:
		add("Stacks", Vector3(18.47, .37, z), -PI/2)
	for z in [124.32, 129.02]:
		add("Stacks", Vector3(10.76, .37, z), PI/2)
	for z in [123.15, 130.16]:
		add("Lantern", Vector3(5.38, 3.95, z), -PI/2)
	flush(parent)


func willow(trunk: Node3D, crown: Node3D) -> void:
	add("Trunk")
	for i in 9:
		add("Root", Vector3.ZERO, i*TAU/9, Vector3(1. + .19*sin(i*2.), 1., 1.))
	flush(trunk)
	for i in 8:
		var size := Vector3(.96 + .16*sin(i*3.), .92 + .31*cos(i*2.9), 1.)
		var offset := Vector3.UP * (.71*sin(i*4.))
		for part in ["Limb", "Crown"]:
			add(part, offset, i*TAU/8, size)
	flush(crown)


func _wall(center: Vector3, size: Vector3, index: int) -> void:
	var width := maxf(size.x, size.z)
	var depth := minf(size.x, size.z)
	var yaw := 0. if size.x >= size.z else PI/2
	var top := center + Vector3.UP*size.y*.5
	add("Coping", top, yaw, Vector3(width+.04, 1., depth+.25))
	if width < 3.4:
		return
	var bays := maxi(1, roundi(width / 4.65))
	for side in [yaw, yaw + PI]:
		var normal := Vector3.BACK.rotated(Vector3.UP, side)
		var along := Vector3.RIGHT.rotated(Vector3.UP, side)
		var face := top + normal*depth*.5
		for i in bays:
			var mid := face + along * width*((i+.5)/bays - .5)
			var pier := mid - along*(width/bays*.5 - .45)
			add("Pier", pier - Vector3.UP*size.y, side, Vector3(.9, size.y/4.9, .85))
			if (index+i)%3 == 0:
				add("Lancet", mid - Vector3.UP*3.58, side, Vector3.ONE*.88)
			if (index+i)%2 == 0:
				add("Trail", pier + along*.66 + normal*.14 - Vector3.UP*.21, side)
			if (index+i)%3 != 0:
				add("Lantern", mid - Vector3.UP*2.2, side)
			add("Tuft", mid - Vector3.UP*size.y + normal*.19, side)


func section(sec: Node3D, mats: Dictionary) -> void:
	var index := 0
	for body in sec.get_children():
		if not body is StaticBody3D:
			continue
		var visuals := body.find_children("*", "MeshInstance3D", false, false)
		if visuals.is_empty():
			continue
		var visual := visuals[0] as MeshInstance3D
		if not visual.mesh is BoxMesh:
			continue
		var size: Vector3 = visual.mesh.size
		var pos: Vector3 = body.position
		var top := pos + Vector3.UP*size.y*.5
		var label := String(body.name)
		if visual.material_override == mats.stone_wall:
			_wall(pos, size, index)
			index += 1
		elif "Lintel" in label:
			var yaw := 0. if size.x > size.z else PI/2
			var span := maxf(size.x, size.z)*.40
			for side in [yaw, yaw+PI]:
				var face := Vector3.BACK.rotated(Vector3.UP, side)*minf(size.x, size.z)*.5
				add("Crest", pos + face - Vector3.UP*size.y*.5, side, Vector3(span,size.y*.74,1.))
		elif "Pillar" in label or "Plinth" in label or label.begins_with("Ledge_"):
			add("Coping", top - Vector3.UP*.068, 0., Vector3(size.x+.16,1.,size.z+.08))
		elif label == "FountainPedestalBase":
			add("Basin", top - Vector3.UP*.41)
		elif "Bank_" in label:
			for i in 18:
				add("Tuft", top + Vector3(.46*size.x*sin(i*4.7), 0., .46*size.z*cos(i*3.7)), i*.75, Vector3.ONE*2.)
	if sec.name.begins_with("Section1_"):
		for i in 83:
			var angle := TAU*i/110
			var radius := 6.8 + 1.45*sin(i*4.3)
			add("Tuft", Vector3(4.2+cos(angle)*radius,.11,.32+sin(angle)*radius), angle, Vector3.ONE*(.78 + .35*cos(i)))
	elif sec.name == "ModularHallShell":
		for i in 53:
			var angle := TAU*i/53
			var radius := 3.2 + .9*sin(i*1.77)
			add("Tuft", Vector3(cos(angle)*radius,0.,-5.5+sin(angle)*radius), angle)
	flush(sec)


func wreck_fork(parent: Node3D, anchor: Vector3, imported: bool) -> void:
	# The fork ends under the rear axle and stays fixed as the other branches sway.
	var fork := MeshInstance3D.new()
	fork.name = "WreckFork"
	fork.mesh = _parts.Limb[0][0]
	fork.position = anchor + Vector3.UP*6.7
	fork.rotation.y = 2.22
	fork.scale = Vector3(1.46, 1.85, 1.1)
	fork.material_override = Finishes.surface("bark", Color("363231") if imported else Color("674532"))
	parent.add_child(fork)


func root_spike() -> MeshInstance3D:
	var spike := MeshInstance3D.new()
	spike.mesh = _parts.Spike[0][0]
	spike.material_override = Finishes.surface("bark", Color("764532"))
	return spike


static func sky(camera: Camera3D, airborne: bool) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://presentation/opening/night.gdshader")
	sky_mat.set_shader_parameter("airborne", airborne)
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a6bdde")
	env.ambient_light_energy = .56
	env.fog_enabled = true
	env.fog_density = .009
	env.fog_light_color = Color("445885")
	env.fog_sky_affect = .025
	camera.environment = env
