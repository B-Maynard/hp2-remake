extends RefCounted

const Finishes = preload("res://presentation/storm/finishes.gd")

# A stage is a prepared local stream of mesh surfaces, placements and
# animation samples. Original UV seams share a single moving point.
const PAINT = preload("retail.gdshader")
const ATLAS = {
	"windows":
	[
		3,
		3,
		[
			"extwindow_PD",
			"bedroomcloset_PD",
			"drawing_PD",
			"shingles",
			"GreenhouseWall2",
			"FlourishWindow_PD",
			"FlourishDoor_PD",
			"streetcobbled_PD",
			"harrymovietrim"
		]
	],
	# Skip older cast repaints so the reference uses the original embedded maps.
	"fabricHD":
	[
		3,
		3,
		["", "", "", "", "", "", "Ford0", "Ford1", "owlbarn0"]
	],
	"masonry":
	[
		4,
		3,
		[
			"Exteriorbrick_PD",
			"BookShelf1_PD",
			"BookShelf2_PD",
			"WoodFloor_PD",
			"FlourishWdWall2_PD",
			"harrymoviewall",
			"bedroomshag_PD",
			"sidewalk_PD",
			"HogBrick2_WW",
			"Dirt_WW",
			"Forestgrass_WW",
			"Tallpillar_WW"
		]
	]
}
const EDIT_PAINT := {
	"George0": "Fred0",
	"Handoff0": "Ginny0",
	"Handoff1": "Ginny1",
	"Handoff4": "Lucius0",
	"Handoff5": "Lucius1"
}
var surfaces := {}
var animations := {}
var furniture := {}
var textures := {}
var motion := {}
var directory: String


func _init(folder: String):
	directory = folder


func _bytes(f: FileAccess, base: int, span: Array) -> PackedByteArray:
	f.seek(base + int(span[0]))
	return f.get_buffer(int(span[1]))


func _image(name: String, f: FileAccess, base: int, part: Dictionary) -> Texture2D:
	var key: String = (
		{
			"FlourishWdWall1": "FlourishWdWall2_PD",
			"Handoff4": "Lucius0",
			"Handoff5": "Lucius1",
			"Handoff0": "Ginny0",
			"Handoff1": "Ginny1"
		}
		. get(name, name)
	)
	if textures.has(key):
		return textures[key]
	var bitmap := Image.new()
	for file: String in ATLAS:
		var sheet: Array = ATLAS[file]
		var index: int = sheet[2].find(key)
		if index < 0:
			continue
		if not textures.has(file):
			textures[file] = Image.load_from_file(directory.path_join(file + ".png"))
		var master: Image = textures[file]
		if master:
			var w := master.get_width() / int(sheet[0])
			var h := master.get_height() / int(sheet[1])
			bitmap = master.get_region(
				Rect2i(index % int(sheet[0]) * w, index / int(sheet[0]) * h, w, h)
			)
		break
	if bitmap.is_empty():
		if bitmap.load_png_from_buffer(_bytes(f, base, part.map)) != OK:
			return null
	bitmap.generate_mipmaps()
	textures[key] = ImageTexture.create_from_image(bitmap)
	return textures[key]


# The new lips sit lower in the atlas. Centre the crease on the jaw seam,
# taper the correction before the nose and leave the teeth island alone.
func _fit_lips(uv: PackedVector2Array) -> void:
	var size := Vector2(256., 128.)
	for i in uv.size():
		var point := uv[i] * size
		var x := absf(point.x - 127.5)
		var y := absf(point.y - 86.)
		if x >= 36. or y >= 13.:
			continue
		var weight := (1. - smoothstep(21., 36., x)) * (1. - smoothstep(2., 13., y))
		point.y += weight * (2.3 + 1.4 * smoothstep(8., 20., x))
		uv[i] = point / size


# Private playtest packages group the six nonzero half-float bytes
# by channel and store changes from the preceding frame. Reassemble
# the original RGBAH buffer before uploading it. A zero alpha lane
# is reserved in the stage format. Loose authoring files stay unchanged.
static func _unpack_motion(block: PackedByteArray, width: int, rows: int) -> PackedByteArray:
	var count := width * (rows / 3)
	var raw := block.decompress(count * 24, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != count * 24:
		return PackedByteArray()
	var result := PackedInt64Array()
	result.resize(count * 3)
	for plane in 3:
		var src := plane * 8 * count
		var first := plane * count
		for offset: int in range(count):
			var i := src + offset
			var value := (
				raw[i] | (raw[i + count] << 8) | (raw[i + 2 * count] << 16)
				| (raw[i + 3 * count] << 24) | (raw[i + 4 * count] << 32) | (raw[i + 5 * count] << 40)
			)
			if offset >= width:
				# Add unsigned 16-bit deltas independently. Empty lanes absorb
				# the carry so that one component cannot affect another.
				var prev := result[first + offset - width]
				const XZ := 0xffff0000ffff
				const Y := 0xffff0000
				var xz := ((prev & XZ) + (value & XZ)) & XZ
				value = xz | ((prev + (value & Y)) & Y)
			result[first + offset] = value
	return result.to_byte_array()


func read(key: String) -> bool:
	if surfaces.has(key):
		return true
	var f := FileAccess.open(directory.path_join(key + ".stage"), FileAccess.READ)
	if not f:
		return false
	var size := f.get_32()
	if size > f.get_length() - 4:
		return false
	var desc = JSON.parse_string(f.get_buffer(size).get_string_from_utf8())
	if not desc is Dictionary or not desc.has("parts"):
		return false
	var base := f.get_position()
	var clip_map: Dictionary = desc.clips
	animations[key] = clip_map
	furniture[key] = desc.props
	var components := []
	var anim_texture: ImageTexture
	var layout := Vector2i.ZERO
	if not clip_map.is_empty():
		# Preserve the linear order of the three planes (position, normal,
		# jaw). A single pose can now be wider than a GPU texture.
		var points := int(desc.size[0])
		var rows := int(desc.size[1])
		if points <= 0 or rows <= 0 or rows % 3 or points > (8192 * 8192) / rows:
			return false
		var data: PackedByteArray
		if desc.has("motion_delta_v1"):
			var length := int(desc.motion_delta_v1)
			if length <= 0 or length > f.get_length() - base or int(desc.motion[0]) != 0:
				return false
			data = _unpack_motion(f.get_buffer(length), points, rows)
			# All other spans retain their unpacked offsets.
			base += length - points * rows * 8
		else:
			data = _bytes(f, base, desc.motion)
		if data.size() != points * rows * 8:
			return false
		layout = Vector2i(points, rows / 3)
		var width := mini(points, 8192)
		var height := ceili(float(rows * points) / width)
		if height > 8192:
			return false
		data.resize(width * height * 8)
		var img := Image.create_from_data(width, height, false, Image.FORMAT_RGBAH, data)
		if not img:
			return false
		anim_texture = ImageTexture.create_from_image(img)
	for part: Dictionary in desc.parts:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _bytes(f, base, part.xyz).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = _bytes(f, base, part.normal).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = _bytes(f, base, part.uv).to_vector2_array()
		if anim_texture:
			a[Mesh.ARRAY_TEX_UV2] = _bytes(f, base, part.lookup).to_vector2_array()
		var mat := ShaderMaterial.new()
		mat.shader = PAINT
		# Both variants have the same surface names. Keep the optional
		# repaints separate from the shared PC texture cache in either load order.
		var map: Texture2D
		if key.ends_with("Edit") and part.name != "Harry3":
			var paint_name: String = EDIT_PAINT.get(part.name, part.name) + ".hd.png"
			var path := directory.path_join(paint_name)
			map = textures.get(paint_name)
			if not map and FileAccess.file_exists(path):
				var image := Image.load_from_file(path)
				if image and not image.is_empty():
					image.generate_mipmaps()
					map = ImageTexture.create_from_image(image)
					textures[paint_name] = map
			if map and part.name == "Harry2":
				_fit_lips(a[Mesh.ARRAY_TEX_UV])
		if not map:
			map = _image(part.name, f, base, part)
		if not map:
			return false
		var geometry := ArrayMesh.new()
		geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mat.set_shader_parameter("paint", map)
		mat.set_shader_parameter("masked", part.mask)
		if anim_texture:
			mat.set_shader_parameter("animated", true)
			mat.set_shader_parameter("motion", anim_texture)
			mat.set_shader_parameter("motion_layout", layout)
		else:
			mat.set_shader_parameter("relief", .008)
		var label: String = part.name.to_lower()
		var finish := Finishes.set_finish(key, label)
		if finish != "":
			Finishes.apply(mat, finish, true)
			if finish == "metal":
				mat.set_shader_parameter("enamel", true)
		if "window" in label or "lamp" in label or "torch" in label:
			mat.set_shader_parameter("glow", .88 if "window" in label else .42)
		elif label.begins_with("ff_"):
			mat.set_shader_parameter("glow", .46)
		else:
			mat.set_shader_parameter("glow", .13 if anim_texture else .085)
		geometry.surface_set_material(0, mat)
		components.append([part.name, geometry])
	surfaces[key] = components
	for item: Array in desc.props:
		if not read(item[0]):
			return false
	return true


func spawn(node: Node3D, key: String, sit: bool):
	var materials := []
	for entry: Array in surfaces[key]:
		var child := MeshInstance3D.new()
		child.name = entry[0]
		child.mesh = entry[1]
		if not animations[key].is_empty():
			var mat := child.mesh.surface_get_material(0).duplicate() as ShaderMaterial
			mat.set_shader_parameter("seated", sit)
			child.material_override = mat
			materials.append(mat)
			child.extra_cull_margin = 2.5
		node.add_child(child)
	if not materials.is_empty():
		motion[node] = [animations[key], materials, float(node.get_index()) * .35]
	for item: Array in furniture[key]:
		var child := Node3D.new()
		child.name = item[0]
		node.add_child(child, true)
		spawn(child, item[0], false)
		child.position = Vector3(item[1], item[2], item[3])
		child.rotation_degrees.y = item[4]
		child.scale *= float(item[5])


func sample(node: Node3D, clip: String, progress: float, loop := false):
	var data: Array = motion[node]
	var span: Array = data[0][clip]
	var phase: float = (
		fposmod(progress / span[2], 1.) * span[1]
		if loop
		else clampf(progress, 0., 1.) * (span[1] - 1.)
	)
	var index := int(phase)
	var next := index + 1
	if next >= int(span[1]):
		next = 0 if loop else index
	var value := Vector3(span[0] + index, span[0] + next, phase - index)
	for mat: ShaderMaterial in data[1]:
		mat.set_shader_parameter("frame", value)
