extends Node

# Also run with HP2_REMAKE_OPENING_DIR pointing at a local library to check
# surface selection, rescue visibility and fly-away parenting on the PC path.
const Finishes = preload("res://presentation/storm/finishes.gd")


func _ready() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("TEST_FAIL: " + message)
	get_tree().quit(1)


func _run() -> void:
	for tile: Texture2D in Finishes.MAPS.values():
		if tile.get_size() != Vector2(512, 512) or not tile.get_image().has_mipmaps():
			_fail("Missing surface detail or mip chain for " + tile.resource_path)
			return
	SessionManager.start_new_game(1)
	await get_tree().scene_changed
	var street := get_tree().current_scene
	var local := street.has_node("Opening")
	if local:
		var set_node: Node3D = street.get_node("Opening/PrivetDr")
		var boards: MeshInstance3D = set_node.get_node("WoodFloor_PD")
		var mat := boards.get_active_material(0) as ShaderMaterial
		if mat.get_shader_parameter("surface_map") != Finishes.MAPS.oak or not set_node.has_node("Stacks"):
			_fail("Bookshop boards or stacked bindings are missing")
			return
	elif not street.has_node("PrivetDiorama/Gable"):
		_fail("Missing standalone roof")
		return

	street.skip_cutscene()
	await get_tree().scene_changed
	var flight := get_tree().current_scene
	var silhouette := "Opening/FlyingFordCutScene/FF_GenericLand" if local else "FlightDiorama/Turret"
	if not flight.has_node(silhouette):
		_fail("Missing flight scenery")
		return
	flight.skip_cutscene()
	await get_tree().scene_changed
	var yard := get_tree().current_scene
	yard.skip_arrival_cutscene()
	if local:
		var stage := yard.get_node("Opening/Adv1Willow") as Node3D
		var arch := preload("res://worlds/adv1_willow/willow_architecture.gd")
		var position := Vector3(222, -512, 824) * arch.UE_SCALE
		var fallback := yard.get_node("WillowEnvironment/Section1_WillowCourtyard/CourtyardFloor") as Node3D
		if not stage.is_visible_in_tree() or fallback.is_visible_in_tree() or not stage.to_global(position).is_equal_approx(arch.ue(824,222)):
			_fail("PC courtyard missing, doubled or misaligned")
			return
	var sections := 0
	for section in yard.get_node("WillowEnvironment").get_children():
		if section.name.begins_with("Section"):
			sections += 1
			if not section.has_node("Coping") or not section.has_node("Pier"):
				_fail("Missing architectural detailing in " + section.name)
				return
	if sections != 8:
		_fail("Expected eight dressed areas")
		return
	var holder := yard.get_node("TrappedRonHolder")
	var ron := holder.get_node("Ron" if local else "RonPlaceholder") as Node3D
	var car := yard.get_node("CrashedFordAnglia/" + ("Wreck" if local else "Saloon")) as Node3D
	if not ron.is_visible_in_tree() or not car.is_visible_in_tree():
		_fail("Missing trapped figure or wreck")
		return
	if local:
		var before := HarryModel.selected
		var after := HarryModel.BASE if before == HarryModel.EDIT else HarryModel.EDIT
		if not HarryModel.select(after) or not HarryModel.select(before):
			_fail("Scenery prevented live cast switching")
			return
	var start := car.global_position
	yard.free_ron_from_willow()
	yard._process(.2)
	if ron.is_visible_in_tree() or car.global_position.distance_to(start) < 1.:
		_fail("Rescue did not move the car and release Ron")
		return
	for i in 65:
		yard._process(.1)
	if car.is_visible_in_tree():
		_fail("Wreck stayed behind after fly-away")
		return
	print("TEST_PASS: opening scenery, 8 sections, rescue, local library=", local)
	get_tree().quit()
