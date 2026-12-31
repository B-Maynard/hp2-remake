extends Node


func _ready() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("TEST_FAIL: " + message)
	get_tree().quit(1)


func _run() -> void:
	SessionManager.transition_to_visit("Adv1Willow")
	await get_tree().scene_changed
	var scene := get_tree().current_scene
	scene.skip_arrival_cutscene()
	var player: PlayerController = scene.get_node("Player")
	var model := player.get_node_or_null("VisualRoot/Harry")
	if model == null or not model.find_children("*", "CollisionObject3D", true, false).is_empty():
		_fail("Player visual must be present and free of extra physics bodies")
		return
	var pc := model.is_in_group("pc_harry")
	if OS.get_environment("HP2_EXPECT_PC_HARRY") == "1" and not pc:
		_fail("Missing animated PC model")
		return
	if pc:
		if not _check_variants(model, player):
			return
	elif not model.has_node("ControllerBounds") or model.get_child_count() != 1:
		_fail("Media-free mode must use the controller marker")
		return
	var capsule: CapsuleShape3D = player.get_node("CollisionShape3D").shape
	if not is_equal_approx(capsule.radius, 0.35) or not is_equal_approx(capsule.height, 1.75):
		_fail("Player collision changed")
		return
	var tip: Marker3D = player.get_node("VisualRoot/WandTip")
	if not tip.position.is_equal_approx(Vector3(.34, 1.12, -.68)):
		_fail("Spell origin changed")
		return
	var bounds := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var local := player.global_transform.affine_inverse() * mesh.global_transform
		var box := local * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	if pc and (absf(bounds.position.y) > 0.008 or absf(bounds.end.y - capsule.height) > 0.05):
		_fail("Player mesh does not fit the rig vertically")
		return
	LocalAudio.change_visit("")
	# The audio thread runs in real time even under accelerated headless tests.
	var drain_until := Time.get_ticks_msec() + 650
	while Time.get_ticks_msec() < drain_until:
		await get_tree().process_frame
	print(
		(
			"TEST_PASS: %s, bounds %s, spell origin stable"
			% [HarryModel.selected if pc else "controller marker", bounds]
		)
	)
	get_tree().quit()


func _check_variants(model: Node3D, player: PlayerController) -> bool:
	var initial: String = HarryModel.selected
	var skins := {}
	for key in [HarryModel.BASE, HarryModel.EDIT, HarryModel.BASE, HarryModel.EDIT, initial]:
		if not HarryModel.select(key) or model.get_child_count() != 4:
			_fail("PC switch changed the number of mesh surfaces")
			return false
		var points := 494 if key == HarryModel.BASE else 18449
		var tris := 0
		var maps: Array = []
		for surface: MeshInstance3D in model.get_children():
			tris += surface.mesh.surface_get_array_len(0) / 3
			var mat := surface.material_override as ShaderMaterial
			if not mat or mat.get_shader_parameter("motion_layout") != Vector2i(points, 366):
				_fail("Wrong pose layout on " + str(surface.name))
				return false
			var motion: Texture2D = mat.get_shader_parameter("motion")
			if (
				motion.get_width() != mini(points, 8192)
				or motion.get_height() != ceili(float(points * 366 * 3) / motion.get_width())
				or motion != surface.mesh.surface_get_material(0).get_shader_parameter("motion")
			):
				_fail("Wrong motion buffer on " + str(surface.name))
				return false
			var paint: Texture2D = mat.get_shader_parameter("paint")
			var path := HarryModel.folder.path_join(str(surface.name) + ".hd.png")
			var hd: bool = (
				key == HarryModel.EDIT and surface.name != &"Harry3" and FileAccess.file_exists(path)
			)
			if not paint or (paint.get_width() > 256) != hd:
				_fail("Wrong texture resolution on %s/%s" % [key, surface.name])
				return false
			if paint != surface.mesh.surface_get_material(0).get_shader_parameter("paint"):
				_fail("Live texture did not follow the selected mesh")
				return false
			maps.append(paint)
		if tris != (954 if key == HarryModel.BASE else 36346) or skins.get(key, maps) != maps:
			_fail("Unexpected PC triangle count or unstable texture binding")
			return false
		skins[key] = maps
		for clip in ["idle", "walk", "run", "jump", "cast"]:
			var anim = player.pc_animation
			anim.sample(model, clip, .5)
			var frame: Vector3 = anim.motion[model][1][0].get_shader_parameter("frame")
			var span: Array = anim.motion[model][0][clip]
			if frame.x < span[0] or frame.x >= span[0] + span[1]:
				_fail("Out-of-bounds pose " + clip)
				return false
	return true
