extends Node3D

const CLIPS := [
	"idle",
	"walk",
	"run",
	"cast",
	"talk_question",
	"talk_positive",
	"talk_lefthand",
	"talk_remember",
	"talk_flustered",
	"jump",
	"fall"
]
const MODES := ["Textured", "Clay", "Wireframe"]
var arch: RefCounted
var models: Array[Node3D] = []
var lens: Camera3D
var status: Label
var angle := -.28
var height := .9
var scale_view := 2.48
var elapsed := .0
var clip := 0
var mode := 0
var playing := true
# Both cameras follow the same landmarks on the original motion track.
const BACK := 2
const WAIST := 3
const ANKLE := 4
const LANDMARKS := [
	[92, 93, 331, 439], [88, 89, 329, 440], [59, 123, 215, 216],
	[2, 75, 420], [1, 37, 83, 126, 145]
]
const FOCUS := [
	LANDMARKS,
	[[113, 114, 112], [110, 111, 109], [15, 107], [16, 105, 106], [141, 40, 143]],
	[[112, 113, 103], [114, 115, 105], [57, 129], [58, 1, 11], [39, 60, 118]],
	[[237, 110, 109], [238, 112, 111], [61, 92, 2], [38, 64, 95], [121, 139, 25]],
	[[264, 347, 321], [266, 346, 320], [151, 42, 191], [3, 108, 107], [56, 136, 138]],
	[[227, 280, 256], [225, 279, 255], [61, 66, 22], [29, 260, 85], [70, 101, 114]],
	[[227, 283, 256], [225, 282, 255], [57, 67, 60], [25, 260, 82], [74, 99, 114]],
	[[335, 104, 276], [334, 103, 275], [5, 61, 113], [116, 14, 1], [36, 201, 188]],
	[[98, 230, 305], [95, 228, 306], [265, 122, 23, 103], [78, 199, 3], [17, 131, 135]],
	[[364, 181, 432], [362, 178, 433], [40, 145, 146], [82, 14, 5], [53, 281, 304]]
]
# Ginny leans forward during talk_angry. Follow the midpoint between her
# nose bridge and the back of her head as the viewer zooms in.
const FACE_FOCUS := {"Ginny": [423, 235]}
# Face height, full-body centre and orthographic size in metres.
const FRAMING := {
	"Ginny": Vector3(1.49, .86, 2.36),
	"Dobby": Vector3(1.12, .64, 1.76),
	"Draco": Vector3(1.56, .90, 2.48),
	"Fred": Vector3(1.72, .98, 2.62),
	"George": Vector3(1.72, .98, 2.62),
	"Lucius": Vector3(1.90, 1.07, 2.94),
	"Lockhart": Vector3(1.88, 1.05, 2.86),
	"Ron": Vector3(1.56, .90, 2.48),
	"Hermione": Vector3(1.46, .90, 2.48)
}
var framing := Vector3(1.49, .90, 2.48)
var character := 0
var motions: Array = CLIPS
var captions: Array[Label] = []
var missing: Label
var tracking := -1
var original_motion: Image
var preview_aa: int


func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("162436")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("d4e2fc")
	sky.environment.ambient_light_energy = .39
	add_child(sky)
	lens = Camera3D.new()
	add_child(lens)
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.current = true
	_light(Vector3(-34, 39, 0), Color("ffe1bc"), 1.03)
	_light(Vector3(-22, -48, 0), Color("bddcff"), .5)
	_light(Vector3(-25, 163, 0), Color("aacfff"), 1.5)
	_bar(0., 0., 1., .116, Color("101c2b"))
	_bar(0., .895, 1., 1., Color("101c2b"))
	preview_aa = get_viewport().msaa_3d
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_bar(.5, .04, .5, .89)
	_bar(.044, .895, .956, .895)
	status = _caption("", .5, .923, 17, Color("ffcf86"))
	_caption(SessionManager.ui("mesh.help"), .5, .966, 16, Color("cfdae6"))
	var args := OS.get_cmdline_user_args()
	for i in HarryModel.CAST.size():
		if "--" + HarryModel.CAST[i].to_lower() in args:
			show_pair(i)
			return
	show_pair(0)


func show_pair(index: int):
	var student: String = HarryModel.CAST[index]
	var pair := [student, student + "Edit"]
	var next_archive := preload("archive.gd").new(HarryModel.folder)
	for key in pair:
		if not HarryModel.share(next_archive, key):
			if not missing:
				missing = _caption(SessionManager.ui("mesh.missing"), .5, .5, 26, Color.WHITE)
			missing.show()
			character = index
			set_process(false)
			return
	if missing:
		missing.hide()
	set_process(true)
	for model in models:
		model.queue_free()
	for label in captions:
		label.queue_free()
	models.clear()
	captions.clear()
	character = index
	framing = FRAMING.get(student, Vector3(1.49, .90, 2.48))
	if tracking < 0:
		height = framing.x if scale_view <= 1. else framing.y
		scale_view = .68 if scale_view <= 1. else framing.z
	clip = 0
	elapsed = 0.
	arch = next_archive
	for key in pair:
		var actor := Node3D.new()
		add_child(actor)
		models.append(actor)
		arch.spawn(actor, key, false)
		var left: bool = key == student
		var x := .25 if left else .75
		var texture: Texture2D = arch.motion[actor][1][0].get_shader_parameter("motion")
		if left:
			original_motion = texture.get_image()
			motions = CLIPS if index == 0 else arch.animations[key].keys()
		var layout: Vector2i = arch.motion[actor][1][0].get_shader_parameter("motion_layout")
		var points := layout.x
		var count := 0
		for child: MeshInstance3D in actor.get_children():
			count += child.mesh.surface_get_array_len(0) / 3
			child.material_override.set_shader_parameter("inspect_mode", mode)
			child.material_override.set_shader_parameter("compare_side", -1 if left else 1)
		var label := SessionManager.ui("mesh.original" if left else "mesh.edit")
		captions.append(_caption(label, x, .046, 23, Color("fff0d7")))
		var counts := SessionManager.ui("mesh.counts") % [points, count]
		captions.append(_caption(counts, x, .091, 15, Color("b2cadf")))
	_process(0.)


func _light(angles: Vector3, tint: Color, power: float):
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = angles
	sun.light_color = tint
	sun.light_energy = power


func _bar(x: float, y: float, x2: float, y2: float, color := Color("42536a")):
	var bar := ColorRect.new()
	add_child(bar)
	bar.color = color
	bar.anchor_left = x
	bar.anchor_right = x2
	bar.anchor_top = y
	bar.anchor_bottom = y2
	bar.offset_right = 1
	bar.offset_bottom = 1


func _caption(words: String, x: float, y: float, points: int, tint: Color) -> Label:
	var label := Label.new()
	add_child(label)
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	label.anchor_left = x
	label.anchor_right = x
	label.anchor_top = y
	label.anchor_bottom = y
	label.offset_left = -610 if x == .5 else -280
	label.offset_right = -label.offset_left
	label.offset_top = -16
	label.offset_bottom = 16
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _exit_tree():
	get_viewport().msaa_3d = preview_aa as Viewport.MSAA


func _focus_point(frame: Vector3, indices: Array) -> Vector3:
	var point := Vector3.ZERO
	for index: int in indices:
		var a := original_motion.get_pixel(index, int(frame.x))
		var b := original_motion.get_pixel(index, int(frame.y))
		var pos := a.lerp(b, frame.z)
		point += Vector3(pos.r, pos.g, pos.b)
	return point / float(indices.size())


func _input(e: InputEvent):
	if not is_processing() and not (e is InputEventKey and e.keycode in [KEY_TAB, KEY_ESCAPE]):
		return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		angle += e.relative.x * .009
		height = clampf(
			height + e.relative.y * scale_view / get_viewport().get_visible_rect().size.y, -.5, 2.4
		)
	if (
		e is InputEventMouseButton
		and e.pressed
		and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	):
		scale_view = clampf(
			scale_view * (.88 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.14), .20, 3.6
		)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_TAB:
				show_pair((character + 1) % HarryModel.CAST.size())
			KEY_ESCAPE:
				SessionManager.transition_to_visit("Startup")
			KEY_SPACE:
				playing = not playing
			KEY_H:
				tracking = {0: 1, 1: -1}.get(tracking, 0)
				angle = [1.17, -1.17, -.28][tracking if tracking >= 0 else 2]
				height = 0. if tracking >= 0 else framing.y
				scale_view = .415 if tracking >= 0 else framing.z
			KEY_B:
				tracking = -1 if tracking == BACK else BACK
				angle = PI if tracking == BACK else -.28
				height = 0. if tracking == BACK else framing.y
				var back_size := 1.04 if HarryModel.CAST[character] == "Lucius" else .78
				scale_view = back_size if tracking == BACK else framing.z
			KEY_C:
				tracking = {WAIST: ANKLE, ANKLE: -1}.get(tracking, WAIST)
				angle = .64 if tracking == ANKLE else -.28
				height = 0. if tracking >= 0 else framing.y
				scale_view = {WAIST: .62, ANKLE: .44}.get(tracking, framing.z)
			KEY_F:
				var close := scale_view > 1. or tracking >= 0
				tracking = -1
				angle = -.28
				scale_view = .68 if close else framing.z
				height = framing.x if close else framing.y
			KEY_LEFT, KEY_RIGHT:
				clip = posmod(clip + (1 if e.keycode == KEY_RIGHT else -1), motions.size())
				elapsed = 0.
			KEY_1, KEY_2, KEY_3:
				mode = e.keycode - KEY_1
				for node in models:
					for mat: ShaderMaterial in arch.motion[node][1]:
						mat.set_shader_parameter("inspect_mode", mode)


func _process(delta: float):
	if playing:
		elapsed += delta
	var bounds := get_viewport().get_visible_rect().size
	# In palm view keep the camera from looking through the far shoulder
	# or head when a casting pose raises the hand.
	lens.near = 3.80 if tracking in [0, 1] else .05
	lens.size = scale_view
	var centre := height
	# Leave space for Dobby’s vertical movement and raised hands.
	if tracking < 0 and is_equal_approx(scale_view, framing.z):
		var extra: float = {"appear": .28, "dissapear": .76, "wave": .23}.get(motions[clip], 0.)
		lens.size += extra * 1.32
		centre += extra * .5
	lens.position = Vector3(0, centre + lens.size * .006, 4.)
	var focus := Vector3.ZERO
	for i in models.size():
		var actor := models[i]
		actor.rotation.y = angle
		arch.sample(actor, motions[clip], elapsed, true)
		if i == 0:
			var frame: Vector3 = arch.motion[actor][1][0].get_shader_parameter("frame")
			var student: String = HarryModel.CAST[character]
			if tracking >= 0:
				focus = _focus_point(frame, FOCUS[character][tracking])
			elif student in FACE_FOCUS and scale_view < 1.:
				focus = _focus_point(frame, FACE_FOCUS[student])
				focus.y -= framing.x
				focus *= 1. - smoothstep(.68, 1., scale_view)
		actor.position = (
			Vector3((float(i) - .5) * .5 * lens.size * bounds.x / bounds.y, 0, 0)
			- actor.basis * focus
		)
	status.text = (
		"%s     /     %s     /     %s     /     %s"
		% [
			HarryModel.CAST[character],
			SessionManager.ui("mesh." + MODES[mode]),
			SessionManager.ui("mesh." + motions[clip]),
			SessionManager.ui("mesh.playing") if playing else SessionManager.ui("mesh.paused")
		]
	)
