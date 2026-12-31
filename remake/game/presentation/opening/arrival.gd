extends "director.gd"

## The local PC yard uses the same stage as the flight. Its axes are
## (lateral, elevation, forward), while gameplay uses (forward, elevation,
## lateral) with the ground plane at zero. Keep one transform for the full
## level, including props, with no extra scale or camera-relative offsets.

const Arch := preload("res://worlds/adv1_willow/willow_architecture.gd")

var tree: Node3D
var ron: Node3D
var harry: Node3D
var driver: Node3D
var yard: Node3D
var gameplay: Array[Node3D] = []
var branch_time := 0.0


func setup(world: Node3D, lens: Camera3D) -> bool:
	if not install(world, lens, ["Wreck", "Harry", "Ron", "Willow", "Adv1Willow"]):
		return false
	yard = art.place(self, "Adv1Willow", Vector3.ZERO)
	yard.transform = Transform3D(
		Basis(Vector3.BACK, Vector3.UP, Vector3.RIGHT), Arch.ue(0, 0, 0)
	)
	# Keep the trigger, mover and collision hierarchies alive. Only one
	# set of static walls, terrain and torches should render.
	var environment := world.get_node("WillowEnvironment")
	Arch.use_playable_stage(environment, yard)
	for section in environment.get_children():
		if section.name.begins_with("Section"):
			for part in section.get_children():
				if part.name not in ["Guard", "Spout", "Basin"] and not "Water" in part.name:
					part.hide()
		elif section.name == "DistantCastleTowers":
			section.hide()
	for torch in environment.get_node("WallTorches").get_children():
		torch.hide()
	for torch in yard.get_children():
		if torch.name.begins_with("HogFrontTorch") and torch.global_position.x < 100.:
			light(self, torch.global_position + Vector3.UP*.8, Color("ff913e"), 12., 8.)
	driver = world.get_node("Player/VisualRoot")
	world.get_node("Player/CameraPivot/SpringArm3D/Camera3D").environment = lighting
	for key in ["Targets", "Collectibles", "WillowExitPortal"]:
		var node := world.get_node_or_null(key) as Node3D
		if node != null:
			gameplay.append(node)

	var spawn_pos := Arch.ue(824, 222, -512)
	var willow_pos := Arch.ue(200, 15, -512)
	var ron_pos := Arch.ue(236, -195, -160)
	var car_pos := Arch.ue(-70, -361, 136)

	var hero_willow := world.get_node_or_null("WhompingWillowHero") as Node3D
	var hero_ron := world.get_node_or_null("TrappedRonHolder") as Node3D
	var hero_car := world.get_node_or_null("CrashedFordAnglia") as Node3D
	if hero_willow != null:
		hero_willow.hide()
	if hero_ron != null:
		hero_ron.get_node("RonPlaceholder").hide()
	if hero_car != null:
		hero_car.get_node("Saloon").hide()

	car = art.place(self, "Wreck", car_pos, 118.0, 0.85)
	# Keep imported props on the same rescue and fly-away transforms.
	if hero_car:
		car.reparent(hero_car, true)
	tree = art.place(self, "Willow", willow_pos, 0.0, 5.2)
	harry = art.place(self, "Harry", spawn_pos, -90.0)
	harry.hide()
	ron = art.place(self, "Ron", ron_pos, 86.0)
	if hero_ron:
		ron.reparent(hero_ron, true)
	light(ron.get_parent(), ron.position + Vector3(1.0, 2.0, 1.2), Color("ffc18a"), 2.5, 6.0)
	light(self, spawn_pos + Vector3(1.5, 2.3, -1.5), Color("ffcb95"), 3.0, 6.0)
	lighting.ambient_light_energy = 0.58
	lighting.tonemap_exposure = 0.98
	player.sequence_finished.connect(_finish)
	return true


func _process(delta: float) -> void:
	branch_time += delta
	if tree:
		art.pose(tree, "holdron", branch_time, true)
		art.pose(ron, "stuckintree", branch_time, true)
		super(delta)


func begin() -> void:
	for node in gameplay:
		node.hide()
	driver.hide()
	harry.show()
	if cue == 1:
		LocalAudio.effect("willow_base_woodmovement")


func frame(u: float, t: float) -> void:
	face(harry, ron.global_position)
	if cue in [0, 2]:
		art.pose(harry, "talk_flustered" if cue == 0 else "talk_positive", u)
	match cue:
		0:
			fade.color = Color(0.87, 0.93, 1.0, fade.color.a)
			shot(
				harry.position + Vector3(-4.2, 1.4, -3.5).lerp(Vector3(-2.4, 1.45, -1.6), t),
				harry.position + Vector3.UP * 1.16,
				39.0
			)
		1, 3:
			var dist := 1.0 - t if cue == 1 else 0.12 - 0.07 * t
			shot(
				ron.global_position + Vector3(2.6 + dist * 7.4, 0.75 - dist * 2.75, 0.35),
				ron.global_position + Vector3.UP * 1.04,
				41.0
			)
		2:
			shot(
				harry.position + Vector3(-1.3 + t * 0.45, 1.73, -1.8),
				harry.position + Vector3.UP * 1.46,
				33.0
			)


func _finish(_skipped: bool) -> void:
	harry.hide()
	driver.show()
	for node in gameplay:
		node.show()
