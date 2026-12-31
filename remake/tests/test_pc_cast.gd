extends Node

const HANDOFF_PAINT := {
	"Handoff0": "Ginny0", "Handoff1": "Ginny1",
	"Handoff4": "Lucius0", "Handoff5": "Lucius1"
}

# Optional integration test for the supplied opening library.
func _ready() -> void:
	call_deferred("_run")


func _fail(reason: String) -> void:
	push_error("TEST_FAIL: " + reason)
	get_tree().quit(1)


func _run() -> void:
	var library := preload("res://presentation/opening/library.gd").new()
	var cast := HarryModel.CAST + ["Handoff"]
	if not library.prepare(cast):
		_fail("Missing PC character library")
		return
	var stage := Node3D.new()
	add_child(stage)
	var actors := []
	var samples := {}
	for student in cast:
		var actor := library.place(stage, student, Vector3.ZERO, 0., 1., student in ["Ron", "Fred", "George"])
		actors.append(actor)
		library.pose(actor, "givebook" if student == "Handoff" else "idle", .37)
		samples[student] = actor.get_child(0).material_override.get_shader_parameter("frame")
	for variant in [HarryModel.EDIT, HarryModel.BASE, HarryModel.EDIT, HarryModel.BASE]:
		if not HarryModel.select(variant):
			_fail("Could not switch the entire cast")
			return
		var shared_maps := {}
		for actor: Node3D in actors:
			var student: String = actor.get_meta("pc_character")
			for surface: MeshInstance3D in actor.get_children():
				var mat := surface.material_override as ShaderMaterial
				var reference := surface.mesh.surface_get_material(0) as ShaderMaterial
				for field in ["motion", "motion_layout", "paint"]:
					if mat.get_shader_parameter(field) != reference.get_shader_parameter(field):
						_fail(student + " mismatched " + field)
						return
				var key := HarryModel.variant(student, variant)
				var expected := false
				for part: Array in HarryModel.source.surfaces[key]:
					if part[0] == surface.name and part[1] == surface.mesh:
						expected = true
						break
				if not expected:
					_fail(key + " wrong mesh for " + str(surface.name))
					return
				if student == "Lucius" or str(surface.name) in ["Ginny0", "Ginny1"]:
					var sheet: Texture2D = mat.get_shader_parameter("paint")
					var size := 1254 if variant == HarryModel.EDIT else 256
					if not sheet or sheet.get_size() != Vector2(size, size):
						_fail(key + " wrong paint resolution")
						return
					shared_maps[str(surface.name)] = sheet
				if str(surface.name) in HANDOFF_PAINT:
					var shared: String = HANDOFF_PAINT[str(surface.name)]
					if mat.get_shader_parameter("paint") != shared_maps.get(shared):
						_fail(key + " lost shared paint for " + shared)
						return
				# These UVs use a new strip outside the original square sheet.
				if variant == HarryModel.EDIT and str(surface.name) in ["Draco1", "Fred1", "George1"]:
					var paint: Texture2D = mat.get_shader_parameter("paint")
					if paint == null or paint.get_width() != 1881 or paint.get_height() != 1254:
						_fail(key + " missing the matching uniform atlas")
						return
				if mat.get_shader_parameter("frame") != samples[student]:
					_fail(student + " animation jumped")
					return
				if mat.get_shader_parameter("seated") != (student in ["Ron", "Fred", "George"]):
					_fail(student + " seating changed")
					return
	var view := preload("res://presentation/opening/compare.gd").new()
	add_child(view)
	var next := InputEventKey.new()
	next.pressed = true
	next.keycode = KEY_TAB
	for step in HarryModel.CAST.size() + 1:
		var index := step % HarryModel.CAST.size()
		if view.character != index or view.models.size() != 2:
			_fail("Could not load comparison pair")
			return
		for i in view.motions.size():
			view.clip = i
			view._process(.13)
			var left: ShaderMaterial = view.arch.motion[view.models[0]][1][0]
			var right: ShaderMaterial = view.arch.motion[view.models[1]][1][0]
			if left.get_shader_parameter("frame") != right.get_shader_parameter("frame"):
				_fail("Comparison playback out of sync")
				return
		view._input(next)
		await get_tree().process_frame
	print("TEST_PASS: all PC pairs, live cast switching and clip playback")
	get_tree().quit()
