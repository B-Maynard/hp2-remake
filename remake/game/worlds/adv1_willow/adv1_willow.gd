extends Node3D

## One-to-one remake of `Adv1Willow` (Whomping Willow opening adventure),
## following the measured layout and gameplay progression of `Maps/Adv1Willow.unr`:
## 1. Circular Whomping Willow Courtyard (arrival crash, sweeping roots, Ron trapped, Ford Anglia)
## 2. North-West Alohomora Chest Pit (ChestWood4), climbable low walls & Gargoyle #1 (Lumos wall)
## 3. West Save Book #1, Dragon Fountain (Flipendo bonus beans), Flipendo Luggage & West Overlook Ledge
## 4. South Courtyard Alcove (Chocolate Frog Chest, Secret Area #1 + ChestWood5) & Freeing Ron (RonGate)
## 5. East Antechamber Gargoyle #2 -> LumosLedge -> Save Book #2 Platform
## 6. Circular Jump & Flipendo Block Arena (6 perimeter beans, Chocolate Frog, pushable tall block)
## 7. East Corridor Gargoyle #3 -> LumosDoor01 -> Flipendo Wall Button -> 16-step Rising Staircase
## 8. Upper Courtyard: Secret Area #2 (ChestWood2), Gate1, Wizard Card Courtyard (Hesper Starkey), Gate2 & Exit

const Arch := preload("res://worlds/adv1_willow/willow_architecture.gd")
const BeanPickupScript := preload("res://actors/bean_pickup.gd")
const SpellTargetScript := preload("res://actors/spell_target.gd")

@onready var player: PlayerController = $Player
@onready var arrival_camera: Camera3D = $ArrivalCamera
@onready var cutscene: CutscenePlayer = $CutscenePlayer
@onready var hud: GameHud = $GameHud
@onready var targets_root: Node3D = $Targets
@onready var collectibles_root: Node3D = $Collectibles
@onready var movers_root: Node3D = $Movers
@onready var save_books_root: Node3D = $SaveBooks
@onready var exit_portal: PortalTrigger = $WillowExitPortal

var control_state: String = "walking"
var _env_refs: Dictionary = {}
var _mats: Dictionary = {}
var _scenery: RefCounted
var _elapsed: float = 0.0

# Hero landmarks & animated actors.
var _willow_root: Node3D = null
var _willow_canopy: Node3D = null
var _willow_ron_holder: Node3D = null
var _crashed_car: Node3D = null
var _car_flying_away: bool = false
var _car_flight_t: float = 0.0
var _dragon_statue: Node3D = null

# Whomping Root hazards (3 radial root lines with timed slam cycles).
var _root_hazards: Array[Dictionary] = []
var _root_hit_cooldown: float = 0.0

# Interactive movers & doors.
var _lumos_wall_1: StaticBody3D = null
var _lumos_wall_1_sparkles: Node3D = null
var _lumos_ledge: StaticBody3D = null
var _lumos_ledge_sparkles: Node3D = null
var _lumos_wall_2: StaticBody3D = null
var _lumos_wall_2_sparkles: Node3D = null
var _luggage_target: SpellTarget = null
var _secret1_door: StaticBody3D = null
var _secret1_rays: Node3D = null
var _secret2_gate: StaticBody3D = null
var _ron_gate: StaticBody3D = null
var _gate1: StaticBody3D = null
var _gate2: StaticBody3D = null
var _stair_button_mesh: Node3D = null
var _stair_steps: Array[Dictionary] = []
var _stair_ramp_body: StaticBody3D = null
var _stairs_animating: bool = false
var _stairs_timer: float = 0.0

# Spell targets indexed by stable_id.
var _targets: Dictionary = {}
var _chest_lids: Dictionary = {}
var _gargoyle_eyes: Dictionary = {}
var _save_books: Array[Dictionary] = []
var _frogs: Array[Dictionary] = []
var _wizard_card_node: Node3D = null
var _near_book := ""
var _passages: Array[Dictionary] = []

# One-shot area hint triggers.
var _area_hints: Array[Dictionary] = []


func _ready() -> void:
	player.step_height = 0.38
	_env_refs = Arch.build_level(self)
	_mats = _env_refs.materials
	_scenery = _env_refs.scenery

	_build_hero_willow_and_car()
	_build_whomping_roots()
	_build_interactive_movers_and_doors()
	_build_passages()
	_build_spell_targets()
	_build_collectibles_and_card()
	_build_save_books()
	_build_area_hints()

	# Optional local PC opening cast integration (only activates if external opening-v9 library is installed).
	var arrival_script := preload("res://presentation/opening/arrival.gd").new()
	var imported := arrival_script.setup(self, arrival_camera)
	_scenery.wreck_fork(self, _willow_root.position, imported)
	# The PC end trigger sits in Gate 2. Its remote level-change actor
	# is behind a solid wall and has no doorway of its own.
	for part in exit_portal.get_children():
		if part is GeometryInstance3D:
			part.hide()

	player.target_preview_updated.connect(hud.set_target_preview)
	player.cast_resolved.connect(hud.show_cast_result)
	hud.resume_requested.connect(_toggle_pause)
	hud.save_requested.connect(save_checkpoint)
	hud.return_to_title_requested.connect(func(): SessionManager.return_to_title())
	hud.quit_requested.connect(func(): get_tree().quit())

	_restore_persisted_world_state()

	if SessionManager.pending_restore_transform and SessionManager.bridge != null and SessionManager.bridge.has_saved_transform():
		player.global_position = SessionManager.bridge.get_saved_position()
		for book in _save_books:
			if player.position.distance_to(book.pos) < 1.75:
				_near_book = book.id
		player.set_facing_yaw(SessionManager.bridge.get_saved_yaw())
		SessionManager.pending_restore_transform = false
		_enter_walking_state()
	elif SessionManager.has_flag("willow_arrival_done"):
		player.global_position = Arch.ue(824, 222, -512) + Vector3(0.0, 0.05, 0.0)
		player.set_facing_yaw(PI * 0.5)
		_enter_walking_state()
	else:
		player.global_position = Arch.ue(824, 222, -512) + Vector3(0.0, 0.05, 0.0)
		player.set_facing_yaw(PI * 0.5)
		_start_arrival_cutscene()


## ---------------------------------------------------------------------------
## HERO LANDMARKS: Whomping Willow, Trapped Ron, Crashed Ford Anglia
## ---------------------------------------------------------------------------
func _build_hero_willow_and_car() -> void:
	_willow_root = Node3D.new()
	_willow_root.name = "WhompingWillowHero"
	_willow_root.position = Arch.ue(200, 15, -512)
	add_child(_willow_root)

	# Solid gnarled trunk with collision so Harry walks around it.
	var trunk_body := StaticBody3D.new()
	trunk_body.name = "WillowTrunkBody"
	var trunk_col := CollisionShape3D.new()
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 2.0
	trunk_shape.height = 12.0
	trunk_col.shape = trunk_shape
	trunk_col.position = Vector3(0.0, 6.0, 0.0)
	trunk_body.add_child(trunk_col)
	_willow_root.add_child(trunk_body)

	# Animated swaying upper boughs & willow canopy.
	_willow_canopy = Node3D.new()
	_willow_canopy.name = "WillowCanopy"
	_willow_canopy.position = Vector3(0.0, 9.6, 0.0)
	_willow_root.add_child(_willow_canopy)

	_scenery.willow(_willow_root, _willow_canopy)

	# Holding branch & Ron placeholder (at exact UE Ron0 position (236, -195, -160)).
	_willow_ron_holder = Node3D.new()
	_willow_ron_holder.name = "TrappedRonHolder"
	_willow_ron_holder.position = Arch.ue(236, -195, -160)
	add_child(_willow_ron_holder)

	_scenery.add("Grip")
	_scenery.flush(_willow_ron_holder)

	# Placeholder Ron figure (red hair + Hogwarts robe) visible when external PC models are off.
	var ron_fig := Node3D.new()
	ron_fig.name = "RonPlaceholder"
	var robe := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.20
	rcyl.bottom_radius = 0.30
	rcyl.height = 1.25
	robe.mesh = rcyl
	robe.position = Vector3(0.0, 0.62, 0.0)
	robe.material_override = MaterialFactory.make_solid(Color(0.14, 0.14, 0.18), 0.85)
	ron_fig.add_child(robe)
	var head := MeshInstance3D.new()
	var hsp := SphereMesh.new()
	hsp.radius = 0.19
	hsp.height = 0.38
	head.mesh = hsp
	head.position = Vector3(0.0, 1.44, 0.0)
	head.material_override = MaterialFactory.make_solid(Color(0.88, 0.72, 0.60), 0.7)
	ron_fig.add_child(head)
	var hair := MeshInstance3D.new()
	var hair_sp := SphereMesh.new()
	hair_sp.radius = 0.21
	hair_sp.height = 0.26
	hair.mesh = hair_sp
	hair.position = Vector3(0.0, 1.54, -0.02)
	hair.material_override = MaterialFactory.make_solid(Color(0.76, 0.30, 0.10), 0.8)
	ron_fig.add_child(hair)
	_willow_ron_holder.add_child(ron_fig)

	# Crashed turquoise Ford Anglia wedged high in the Willow boughs at UE (-70, -361, 136).
	_crashed_car = Node3D.new()
	_crashed_car.name = "CrashedFordAnglia"
	_crashed_car.position = Arch.ue(-70, -361, 136)
	_crashed_car.rotation_degrees = Vector3(14.0, -32.0, -18.0)
	add_child(_crashed_car)

	_scenery.add("Saloon")
	_scenery.flush(_crashed_car)


## ---------------------------------------------------------------------------
## WHOMPING ROOT HAZARDS (3 radial root lines from GenericColObj placement)
## ---------------------------------------------------------------------------
func _build_whomping_roots() -> void:
	var roots_node := Node3D.new()
	roots_node.name = "WhompingRoots"
	add_child(roots_node)

	var root_specs := [
		# Root 1 (North line separating East spawn from NW arch): X ~ 20, Y = 515..1120
		{"name": "Root1_North", "points": [Vector2(27, 515), Vector2(20, 818), Vector2(16, 1120)], "phase": 0.0},
		# Root 2 (South-West line): (-362,-390) .. (-763,-836)
		{"name": "Root2_SW", "points": [Vector2(-362, -390), Vector2(-565, -600), Vector2(-763, -836)], "phase": 1.6},
		# Root 3 (South-East line): (361,-403) .. (793,-799)
		{"name": "Root3_SE", "points": [Vector2(361, -403), Vector2(570, -613), Vector2(793, -799)], "phase": 3.1},
	]

	for spec in root_specs:
		var pts: Array = spec.points
		for idx in range(pts.size()):
			var pt: Vector2 = pts[idx]
			var root_holder := Node3D.new()
			root_holder.name = "%s_%d" % [spec.name, idx]
			root_holder.position = Arch.ue(pt.x, pt.y, -512)
			roots_node.add_child(root_holder)

			var mesh: MeshInstance3D = _scenery.root_spike()
			mesh.rotation.y = idx*2.4 + spec.phase
			root_holder.add_child(mesh)

			_root_hazards.append({
				"node": root_holder,
				"mesh": mesh,
				"mat": mesh.material_override,
				"phase": float(spec.phase) + float(idx) * 0.45,
				"active": false,
			})


## ---------------------------------------------------------------------------
## INTERACTIVE MOVERS, ILLUSION WALLS, GATES & 16-STEP RISING STAIRCASE
## ---------------------------------------------------------------------------
func _build_interactive_movers_and_doors() -> void:
	# 1. Section 2: FirstLumosGargoyleWall (Mover38) at X [-1024..-768], Y = 1552, Z [-512..-256]
	_lumos_wall_1 = _make_mover_box(
		"FirstLumosGargoyleWall",
		Arch.ue(-896, 1552, -384),
		Arch.ue_size(256, 32, 256),
		_mats.illusion
	)
	_lumos_wall_1_sparkles = _make_lumos_sparkles(Arch.ue(-896, 1584, -420))

	# 2. Section 3: Rotating Dragon Statue on Fountain Pedestal (-1936, 1576, -368)
	_dragon_statue = Node3D.new()
	_dragon_statue.name = "DragonFountainStatue"
	_dragon_statue.position = Arch.ue(-1936, 1576, -368)
	movers_root.add_child(_dragon_statue)
	_scenery.add("Warden", Vector3.ZERO, 0., Vector3.ONE*1.32)
	_scenery.add("Spout", Vector3(0.,1.74,.16), 0., Vector3.ONE*1.22)
	_scenery.flush(_dragon_statue)

	# 3. Section 3: FlipendoLuggage (Mover41) is built directly as the solid `willow_flipendo_luggage` SpellTarget.

	# 4. Section 4: Secret01door (Mover13) at UE (0, -1344, -400) + Golden Secret Light Rays!
	_secret1_door = _make_mover_box(
		"Secret01Door",
		Arch.ue(0, -1344, -400),
		Arch.ue_size(256, 44, 224),
		_mats.stone_wall
	)
	_secret1_rays = Node3D.new()
	_secret1_rays.name = "SecretLightRays1"
	_secret1_rays.position = Arch.ue(8, -1290, -410)
	movers_root.add_child(_secret1_rays)
	for i in range(3):
		var ray := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(0.14, 2.8, 0.14)
		ray.mesh = rbox
		ray.position = Vector3((i - 1) * 0.75, 0.0, 0.0)
		ray.rotation_degrees = Vector3(12.0, 0.0, (i - 1) * 8.0)
		ray.material_override = _mats.secret_ray
		_secret1_rays.add_child(ray)

	# 5. Section 4 -> 5: RonGate (Mover17) at UE (1344, -320, -416) — iron portcullis unlocked when Ron is freed!
	_ron_gate = _make_iron_gate("RonGate", Arch.ue(1344, -320, -416), Arch.ue_size(14, 128, 192))

	# 6. Section 5: LumosLedge (Mover24) at UE (1536, -672, -480 -> top at -448 = +1.34m)!
	# Starts hidden/disabled until Lumos is cast on Gargoyle #2.
	_lumos_ledge = _make_mover_box(
		"LumosLedge",
		Arch.ue(1536, -672, -480),
		Arch.ue_size(256, 64, 64),
		_mats.illusion
	)
	_set_solid_enabled(_lumos_ledge, false)
	_lumos_ledge_sparkles = _make_lumos_sparkles(Arch.ue(1536, -672, -455))

	# 7. Section 7: LumosDoor01 (Mover1) at UE (2752, -2256, -428) + Sparkles!
	_lumos_wall_2 = _make_mover_box(
		"LumosDoor01",
		Arch.ue(2752, -2256, -428),
		Arch.ue_size(128, 32, 168),
		_mats.illusion
	)
	_lumos_wall_2_sparkles = _make_lumos_sparkles(Arch.ue(2752, -2224, -430))

	# 8. Section 7: Flipendo Wall Button visual (Mover23) at UE (2752, -2816, -400).
	_stair_button_mesh = Node3D.new()
	_stair_button_mesh.name = "StairButtonVisual"
	_stair_button_mesh.position = Arch.ue(2752, -2816, -400)
	movers_root.add_child(_stair_button_mesh)
	var btn_box := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Arch.ue_size(64, 48, 64)
	btn_box.mesh = bb
	btn_box.material_override = MaterialFactory.make_solid(Color(0.28, 0.72, 0.92), 0.35, 0.2, Color(0.25, 0.78, 1.0), 0.65)
	_stair_button_mesh.add_child(btn_box)

	# 9. Section 7: 16 Sequential Rising Stone Steps (Mover2..Mover34, X = 2608 -> 2128, Y = -2688)!
	for i in range(16):
		var step_x := 2608.0 - float(i) * 32.0
		var rise_ue := float(i + 1) * 16.0
		var base_pos := Arch.ue(step_x, -2688, -640)
		var target_pos := Arch.ue(step_x, -2688, -640.0 + rise_ue)
		var step_body := _make_mover_box(
			"RisingStep_%02d" % i,
			base_pos,
			Arch.ue_size(32, 256, 256),
			_mats.stone_trim if (i % 2 == 0) else _mats.slate
		)
		_stair_steps.append({
			"body": step_body,
			"base": base_pos,
			"target": target_pos,
			"duration": 0.45 + float(i) * 0.10,
		})

	# Smooth walkable ramp collider over the 16 rising steps (enabled once stairs rise).
	_stair_ramp_body = StaticBody3D.new()
	_stair_ramp_body.name = "RisingStairsRampCollider"
	var start_pt := Arch.ue(2624, -2688, -512)
	var end_pt := Arch.ue(2112, -2688, -256)
	var mid_pt := (start_pt + end_pt) * 0.5
	var run_len := absf(end_pt.x - start_pt.x)
	var rise_len := absf(end_pt.y - start_pt.y)
	var slope_len := sqrt(run_len * run_len + rise_len * rise_len)
	var slope_angle := atan2(rise_len, run_len)
	_stair_ramp_body.position = mid_pt - Vector3(0.0, 0.20, 0.0)
	_stair_ramp_body.rotation.z = -slope_angle
	var rcol := CollisionShape3D.new()
	rcol.name = "CollisionShape3D"
	var rshape := BoxShape3D.new()
	rshape.size = Vector3(slope_len + 0.4, 0.36, Arch.UE_SCALE * 256.0)
	rcol.shape = rshape
	_stair_ramp_body.add_child(rcol)
	movers_root.add_child(_stair_ramp_body)
	_set_solid_enabled(_stair_ramp_body, false)

	# 10. Section 8: Secret02 Alohomora Gate (Mover19), Gate1 (Mover4), Gate2 (Mover3).
	_secret2_gate = _make_iron_gate("Secret02Gate", Arch.ue(1536, -2948, -172), Arch.ue_size(128, 14, 168))
	_gate1 = _make_iron_gate("Gate1", Arch.ue(1344, -2688, -172), Arch.ue_size(14, 128, 168))
	_gate2 = _make_iron_gate("Gate2", Arch.ue(192, -2944, -172), Arch.ue_size(14, 128, 168))


# Close the return path only once Harry has fully crossed each threshold.
# A save inside the next section must restore the same portcullises.
func _build_passages() -> void:
	_passage("Block01", Arch.ue(-320, 1392, -416), Arch.ue_size(256, 14, 192), Arch.ue(-320, 1510, -560))
	_passage("Block02", Arch.ue(-1360, 1440, -416), Arch.ue_size(14, 128, 192), Arch.ue(-1575, 1452))
	_passage("LuggageAreaBacktrackBlocker", Arch.ue(-1116, 756, -416), Arch.ue_size(232, 14, 192), Arch.ue(-961, 612), -PI / 4.0)
	_passage("Block04", Arch.ue(1392, -320, -416), Arch.ue_size(14, 128, 192), Arch.ue(1535, -345))
	_passage("Block03", Arch.ue(1536, -944, -256), Arch.ue_size(256, 14, 192), Arch.ue(1537, -1184, -304), 0.0, 480.0 * Arch.UE_SCALE)


func _passage(id: String, center: Vector3, size: Vector3, trigger: Vector3, angle := 0.0, radius := 1.9) -> void:
	var gate := _make_iron_gate(id, center, size)
	gate.rotation.y = angle
	var flag := "willow_closed_" + id
	var closed := SessionManager.has_flag(flag)
	_set_solid_enabled(gate, closed)
	if not closed:
		_passages.append({"gate": gate, "flag": flag, "trigger": trigger, "radius": radius})


func _close_passages(pos: Vector3) -> void:
	for i in range(_passages.size() - 1, -1, -1):
		var passage := _passages[i]
		var offset: Vector3 = pos - passage.trigger
		if absf(offset.y) > 4.0 or Vector2(offset.x, offset.z).length() > passage.radius:
			continue
		# Trigger8 covers the jump to either side of the arena, including the
		# approach to the book. Wait for the capsule to clear the bars.
		if passage.gate.name == &"Block03" and pos.z > passage.gate.position.z - 0.9:
			continue
		_passages.remove_at(i)
		SessionManager.set_flag_once(passage.flag)
		_set_solid_enabled(passage.gate, true)


func _make_mover_box(node_name: String, pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	body.add_child(mesh)
	movers_root.add_child(body)
	return body


func _make_iron_gate(node_name: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var frame := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(size.x, 0.16, size.z)
	frame.mesh = fbox
	frame.position = Vector3(0.0, size.y * 0.45, 0.0)
	frame.material_override = _mats.iron
	body.add_child(frame)

	var span := maxf(size.x, size.z)
	var bars := 6
	for i in range(bars):
		var frac := (float(i) / float(bars - 1)) - 0.5
		var bar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.045
		cyl.bottom_radius = 0.045
		cyl.height = size.y
		bar.mesh = cyl
		if size.x >= size.z:
			bar.position = Vector3(frac * (span - 0.25), 0.0, 0.0)
		else:
			bar.position = Vector3(0.0, 0.0, frac * (span - 0.25))
		bar.material_override = _mats.iron
		body.add_child(bar)

	movers_root.add_child(body)
	return body


func _make_lumos_sparkles(pos: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	movers_root.add_child(holder)
	for i in range(5):
		var sp := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.045
		mesh.height = 0.09
		sp.mesh = mesh
		sp.position = Vector3(cos(i * 1.25) * 0.85, (i - 2) * 0.35, sin(i * 1.25) * 0.45)
		sp.material_override = _mats.wisp
		holder.add_child(sp)
	return holder


func _set_solid_enabled(body: StaticBody3D, enabled: bool) -> void:
	if body == null:
		return
	body.visible = enabled
	var col := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null:
		col.set_deferred("disabled", not enabled)


## ---------------------------------------------------------------------------
## SPELL TARGETS (Alohomora Chests/Secrets, Lumos Gargoyles, Flipendo Switches/Block)
## ---------------------------------------------------------------------------
func _build_spell_targets() -> void:
	# Section 2: ChestWood4 (Alohomora Chest Pit -> 4 beans)
	_spawn_chest("willow_alo_chest_01", Arch.ue(-319, 1855, -640), PI)
	# Section 2: Gargoyle #1 (gargoyle4)
	_spawn_gargoyle("willow_gargoyle_01", Arch.ue(-1102, 1792, -448), PI * 0.5)
	# Section 3: Dragon Fountain Flipendo target
	_spawn_spell_switch("willow_dragon_fountain", Arch.ue(-1936, 1576, -340), Vector3(1.4, 1.4, 1.4), "switch", false)
	# Section 3: Flipendo Luggage (solid trunk + SpellTarget combined so wand ray never self-occludes!)
	_luggage_target = SpellTargetScript.new()
	_luggage_target.name = "willow_flipendo_luggage"
	_luggage_target.stable_id = "willow_flipendo_luggage"
	_luggage_target.target_kind = "switch"
	var lug_size := Arch.ue_size(64, 128, 64)
	_luggage_target.box_size = lug_size
	_luggage_target.custom_visual = true
	_luggage_target.position = Arch.ue(-976, 448, -512)
	_luggage_target.spell_activated.connect(_on_spell_target_activated)
	targets_root.add_child(_luggage_target)
	var lug_mesh := MeshInstance3D.new()
	var lbox := BoxMesh.new()
	lbox.size = lug_size
	lug_mesh.mesh = lbox
	lug_mesh.position = Vector3(0.0, lug_size.y * 0.5, 0.0)
	lug_mesh.material_override = _mats.wood_dark
	_luggage_target.add_child(lug_mesh)
	_scenery.add("Coffer", Vector3.ZERO, PI/2, Vector3(lug_size.z/1.24, lug_size.y/.62, lug_size.x/.78))
	_scenery.flush(_luggage_target)
	var strap_mat := MaterialFactory.make_solid(Color(0.78, 0.62, 0.24), 0.35, 0.65, Color(0.28, 0.82, 1.0), 0.45)
	var strap := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Arch.ue_size(68, 130, 14)
	strap.mesh = sbox
	strap.position = Vector3(0.0, lug_size.y * 0.5, 0.0)
	strap.material_override = strap_mat
	_luggage_target.add_child(strap)
	_luggage_target.register_highlight_material(strap_mat)
	_targets["willow_flipendo_luggage"] = _luggage_target
	# Section 4: ChestWood6 (Chocolate Frog Chest)
	_spawn_chest("willow_frog_chest", Arch.ue(-216, -1218, -512), 0.0)
	# Section 4: Secret Area #1 Alohomora Door lock + ChestWood5 inside
	_spawn_spell_switch("willow_secret_01_lock", Arch.ue(3, -1290, -416), Vector3(2.2, 2.2, 0.8), "lock", true)
	_spawn_chest("willow_secret_01_chest", Arch.ue(-3, -1640, -512), 0.0)
	# Section 4: SaveRon sensitive branch knot on the Whomping Willow (Flipendo!)
	var knot := _spawn_spell_switch("willow_save_ron_knot", Arch.ue(202, -168, -310), Vector3(1.5, 1.5, 1.5), "switch", true)
	var knot_mat := MaterialFactory.make_solid(Color(0.24, 0.92, 0.72), 0.25, 0.1, Color(0.24, 1.0, 0.78), 1.4)
	var knot_sphere := MeshInstance3D.new()
	var ksp := SphereMesh.new()
	ksp.radius = 0.65
	ksp.height = 1.30
	knot_sphere.mesh = ksp
	knot_sphere.position = Vector3(0.0, 0.75, 0.0)
	knot_sphere.material_override = knot_mat
	knot.add_child(knot_sphere)
	knot.register_highlight_material(knot_mat)
	# Section 5: Gargoyle #2 (gargoyle3)
	_spawn_gargoyle("willow_gargoyle_02", Arch.ue(1760, -321, -448), -PI * 0.5)
	# Section 6: Tall Flipendo Pushable Block (GridMover1) in center of Jump Arena!
	var jump_block := SpellTargetScript.new()
	jump_block.name = "JumpArenaBlock"
	jump_block.stable_id = "willow_jump_block"
	jump_block.target_kind = "pushable_block"
	jump_block.box_size = Vector3(1.5, 2.0, 1.5)
	jump_block.slide_friction = 6.2
	jump_block.position = Arch.ue(1536, -1536, -512) + Vector3(0.0, 0.02, 0.0)
	# GridMover1 slides along the raised track. Free physics can strand it
	# in the channel below the track or knock it behind a side platform.
	jump_block.spell_activated.connect(_on_spell_target_activated)
	targets_root.add_child(jump_block)
	jump_block.set_physics_process(false)
	# Leave the luminous target band and sliding body under SpellTarget control.
	var block_body: MeshInstance3D = jump_block.get_node("VisualRoot/BodyMesh")
	block_body.material_override = _mats.stone_trim
	_scenery.add("Coping", Vector3.UP*1.94, 0., Vector3(1.56, .86, 1.5))
	_scenery.add("Coffer", Vector3.ZERO, 0., Vector3(1.22, 3.14, 1.93))
	_scenery.flush(jump_block)
	_targets[jump_block.stable_id] = jump_block
	# Section 7: Gargoyle #3 (gargoyle2)
	_spawn_gargoyle("willow_gargoyle_03", Arch.ue(2531, -1790, -448), PI * 0.5)
	# Section 7: Flipendo Wall Button for 16-step Rising Staircase (Mover23)
	_spawn_spell_switch("willow_stair_button", Arch.ue(2752, -2800, -412), Vector3(1.5, 1.5, 1.2), "switch", false)
	# Section 8: Secret Area #2 Alohomora Gate lock + ChestWood2 inside
	_spawn_spell_switch("willow_secret_02_lock", Arch.ue(1537, -2920, -210), Vector3(2.2, 2.2, 0.9), "lock", true)
	_spawn_chest("willow_secret_02_chest", Arch.ue(1538, -3326, -256), 0.0)


func _spawn_chest(sid: String, pos: Vector3, yaw: float) -> SpellTarget:
	var t := SpellTargetScript.new()
	t.name = sid
	t.stable_id = sid
	t.target_kind = "lock"
	t.box_size = Vector3(1.3, 0.95, 0.85)
	t.custom_visual = true
	t.position = pos
	t.rotation.y = yaw
	t.spell_activated.connect(_on_spell_target_activated)
	targets_root.add_child(t)

	var base := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(1.24, 0.62, 0.78)
	base.mesh = bbox
	base.position = Vector3(0.0, 0.31, 0.0)
	base.material_override = _mats.wood_dark
	t.add_child(base)

	var lid_pivot := Node3D.new()
	lid_pivot.position = Vector3(0.0, 0.62, -0.39)
	t.add_child(lid_pivot)
	_scenery.add("Coffer")
	_scenery.flush(t)
	_scenery.add("Lid", Vector3(0.,0.,.39))
	_scenery.flush(lid_pivot)

	var lock_mat := MaterialFactory.make_solid(Color(0.86, 0.68, 0.24), 0.3, 0.6, Color(1.0, 0.82, 0.28), 0.55)
	var clasp := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.24, 0.26, 0.08)
	clasp.mesh = cbox
	clasp.position = Vector3(0.0, 0.58, 0.42)
	clasp.material_override = lock_mat
	t.add_child(clasp)
	t.register_highlight_material(lock_mat)

	_chest_lids[sid] = lid_pivot
	_targets[sid] = t
	return t


func _spawn_gargoyle(sid: String, pos: Vector3, yaw: float) -> SpellTarget:
	var t := SpellTargetScript.new()
	t.name = sid
	t.stable_id = sid
	t.target_kind = "gargoyle"
	t.box_size = Vector3(1.1, 1.8, 1.1)
	t.custom_visual = true
	t.position = pos
	t.rotation.y = yaw
	t.spell_activated.connect(_on_spell_target_activated)
	targets_root.add_child(t)

	_scenery.add("Warden")
	_scenery.flush(t)

	var eye_mat := MaterialFactory.make_solid(Color(0.85, 0.92, 1.0), 0.15, 0.0, Color(0.95, 0.94, 0.70), 0.8)
	var orb := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.22
	sp.height = 0.44
	orb.mesh = sp
	orb.position = Vector3(0.0, 1.52, 0.18)
	orb.material_override = eye_mat
	t.add_child(orb)
	t.register_highlight_material(eye_mat)

	_gargoyle_eyes[sid] = eye_mat
	_targets[sid] = t
	return t


func _spawn_spell_switch(sid: String, pos: Vector3, size: Vector3, kind: String, show_emblem: bool) -> SpellTarget:
	var t := SpellTargetScript.new()
	t.name = sid
	t.stable_id = sid
	t.target_kind = kind
	t.box_size = size
	t.custom_visual = true
	t.position = pos - Vector3(0.0, size.y * 0.5, 0.0)
	# The backing door or wall owns collision. The aiming volume must not block a cleared passage.
	t.collision_layer = 0
	t.collision_mask = 0
	t.spell_activated.connect(_on_spell_target_activated)
	targets_root.add_child(t)

	if show_emblem:
		var col := Color(1.0, 0.82, 0.28) if kind == "lock" else Color(0.28, 0.84, 1.0)
		var em_mat := MaterialFactory.make_solid(col, 0.25, 0.2, col, 0.7)
		var emblem := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.28
		sp.height = 0.56
		emblem.mesh = sp
		emblem.position = Vector3(0.0, size.y * 0.5, 0.0)
		emblem.material_override = em_mat
		t.add_child(emblem)
		t.register_highlight_material(em_mat)

	_targets[sid] = t
	return t


## ---------------------------------------------------------------------------
## COLLECTIBLES: Loose Jelly Beans, Chocolate Frogs & Bronze Wizard Card (Hesper Starkey)
## ---------------------------------------------------------------------------
func _build_collectibles_and_card() -> void:
	# Exact playable Jelly Bean coordinates from Adv1Willow.unr!
	var bean_specs := [
		["Bean01", "willow_bean_01", Arch.ue(961, 1866, -482), Color(0.95, 0.30, 0.38)],
		["Bean02", "willow_bean_02", Arch.ue(546, 1936, -482), Color(0.32, 0.88, 0.45)],
		["Bean03", "willow_bean_03", Arch.ue(1010, 1779, -482), Color(0.96, 0.80, 0.22)],
		# Jump Arena perimeter ledges (Z = -352 -> -336 floating):
		["ArenaBean01", "willow_arena_bean_01", Arch.ue(1120, -1200, -336), Color(0.28, 0.88, 0.42)],
		["ArenaBean02", "willow_arena_bean_02", Arch.ue(1199, -1120, -336), Color(0.66, 0.34, 0.92)],
		["ArenaBean03", "willow_arena_bean_03", Arch.ue(1007, -1473, -336), Color(0.24, 0.62, 0.98)],
		["ArenaBean04", "willow_arena_bean_04", Arch.ue(1008, -1600, -336), Color(0.98, 0.62, 0.24)],
		["ArenaBean05", "willow_arena_bean_05", Arch.ue(1120, -1872, -336), Color(0.94, 0.24, 0.30)],
		["ArenaBean06", "willow_arena_bean_06", Arch.ue(1200, -1952, -336), Color(0.54, 0.92, 0.36)],
	]
	for spec in bean_specs:
		var bean := BeanPickupScript.new()
		bean.name = spec[0]
		bean.stable_id = spec[1]
		bean.bean_value = 1
		bean.tint = spec[3]
		bean.position = spec[2] + Vector3(0.0, 0.55, 0.0)
		collectibles_root.add_child(bean)

	# Loose Chocolate Frog on Jump Arena South Ledge (UE 1536, -2063, -330).
	_spawn_chocolate_frog("willow_arena_frog_01", Arch.ue(1536, -2063, -352) + Vector3(0.0, 0.45, 0.0))

	# Bronze Wizard Card #45: Hesper Starkey (WCStarkey1 at UE 769, -2818, -232)!
	if not SessionManager.has_flag("willow_card_starkey_collected"):
		_wizard_card_node = Node3D.new()
		_wizard_card_node.name = "WizardCard_HesperStarkey"
		_wizard_card_node.position = Arch.ue(769, -2818, -232)
		collectibles_root.add_child(_wizard_card_node)

		var card_mesh := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(0.62, 0.86, 0.08)
		card_mesh.mesh = cbox
		card_mesh.material_override = MaterialFactory.make_solid(
			Color(0.84, 0.54, 0.22), 0.25, 0.78, Color(0.95, 0.62, 0.24), 0.9
		)
		_wizard_card_node.add_child(card_mesh)

		var card_light := OmniLight3D.new()
		card_light.light_color = Color(1.0, 0.78, 0.35)
		card_light.light_energy = 2.2
		card_light.omni_range = 6.5
		_wizard_card_node.add_child(card_light)


func _spawn_chocolate_frog(sid: String, pos: Vector3) -> void:
	if SessionManager.has_collected(sid):
		return
	var frog := Node3D.new()
	frog.name = sid
	frog.position = pos
	collectibles_root.add_child(frog)

	var body := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.24
	sp.height = 0.30
	body.mesh = sp
	body.material_override = MaterialFactory.make_solid(Color(0.32, 0.17, 0.08), 0.4, 0.1, Color(0.45, 0.26, 0.10), 0.4)
	frog.add_child(body)
	_frogs.append({"id": sid, "node": frog, "origin": pos, "collected": false})


## ---------------------------------------------------------------------------
## SAVE BOOKS (SavePoint0 West Courtyard & SavePoint1 East Platform)
## ---------------------------------------------------------------------------
func _build_save_books() -> void:
	var specs := [
		["SaveBook01", "willow_save_book_01", Arch.ue(-1621, 1443, -512)],
		["SaveBook02", "willow_save_book_02", Arch.ue(1540, -783, -352)],
	]
	for spec in specs:
		var holder := Node3D.new()
		holder.name = spec[0]
		holder.position = spec[2]
		save_books_root.add_child(holder)

		var lectern := MeshInstance3D.new()
		var lcyl := CylinderMesh.new()
		lcyl.top_radius = 0.26
		lcyl.bottom_radius = 0.38
		lcyl.height = 1.05
		lectern.mesh = lcyl
		lectern.position = Vector3(0.0, 0.52, 0.0)
		lectern.material_override = _mats.stone_trim
		holder.add_child(lectern)

		var book := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(0.56, 0.12, 0.42)
		book.mesh = bbox
		book.position = Vector3(0.0, 1.32, 0.0)
		book.rotation_degrees = Vector3(18.0, 0.0, 0.0)
		book.material_override = MaterialFactory.make_solid(
			Color(0.92, 0.78, 0.34), 0.28, 0.4, Color(1.0, 0.86, 0.38), 1.0
		)
		holder.add_child(book)

		var glow := OmniLight3D.new()
		glow.position = Vector3(0.0, 1.5, 0.0)
		glow.light_color = Color(1.0, 0.88, 0.50)
		glow.light_energy = 0.55
		glow.omni_range = 5.5
		holder.add_child(glow)

		_save_books.append({"id": spec[1], "node": holder, "book": book, "pos": spec[2]})


func _build_area_hints() -> void:
	_area_hints = [
		{"flag": "willow_hint_alo", "pos": Arch.ue(-319, 1580, -576), "radius": 3.8, "key": "willow.hint.alohomora"},
		{"flag": "willow_hint_climb", "pos": Arch.ue(-640, 1792, -640), "radius": 3.2, "key": "willow.hint.climb"},
		{"flag": "willow_hint_lumos1", "pos": Arch.ue(-940, 1760, -512), "radius": 3.6, "key": "willow.hint.lumos"},
		{"flag": "willow_hint_luggage", "pos": Arch.ue(-976, 560, -512), "radius": 3.8, "key": "willow.hint.luggage"},
		{"flag": "willow_hint_save_ron", "pos": Arch.ue(560, -400, -512), "radius": 7.5, "key": "willow.hint.save_ron"},
		{"flag": "willow_hint_jump_arena", "pos": Arch.ue(1536, -1040, -352), "radius": 3.6, "key": "willow.hint.jump_arena"},
		{"flag": "willow_hint_stair_btn", "pos": Arch.ue(2752, -2520, -512), "radius": 4.2, "key": "willow.hint.stair_button"},
	]


## ---------------------------------------------------------------------------
## SPELL TARGET HANDLERS & PUBLIC GAMEPLAY ACTIONS (also callable by tests)
## ---------------------------------------------------------------------------
func _on_spell_target_activated(outcome: String, _spell: String, target: SpellTarget) -> void:
	match target.stable_id:
		"willow_jump_block":
			if outcome == "pushed":
				_advance_grid_block(target)
		"willow_alo_chest_01":
			if outcome == "unlocked":
				open_chest("willow_alo_chest_01", 4, false)
		"willow_gargoyle_01":
			if outcome == "illuminated":
				activate_gargoyle(1)
		"willow_dragon_fountain":
			if outcome == "triggered":
				activate_dragon_fountain()
		"willow_flipendo_luggage":
			if outcome == "triggered":
				push_flipendo_luggage()
		"willow_frog_chest":
			if outcome == "unlocked":
				open_chest("willow_frog_chest", 0, true)
		"willow_secret_01_lock":
			if outcome == "unlocked":
				open_secret_1()
		"willow_secret_01_chest":
			if outcome == "unlocked":
				open_chest("willow_secret_01_chest", 4, false)
		"willow_save_ron_knot":
			if outcome == "triggered":
				free_ron_from_willow()
		"willow_gargoyle_02":
			if outcome == "illuminated":
				activate_gargoyle(2)
		"willow_gargoyle_03":
			if outcome == "illuminated":
				activate_gargoyle(3)
		"willow_stair_button":
			if outcome == "triggered":
				raise_magic_stairs()
		"willow_secret_02_lock":
			if outcome == "unlocked":
				open_secret_2()
		"willow_secret_02_chest":
			if outcome == "unlocked":
				open_chest("willow_secret_02_chest", 4, false)


const GRID_STOPS := [1680, 1824, 1968]


func _advance_grid_block(block: SpellTarget) -> void:
	block.velocity = Vector3.ZERO
	for stop in GRID_STOPS:
		if not SessionManager.set_flag_once("willow_grid_%d" % stop):
			continue
		var dest := Arch.ue(stop, -1536, -512)
		block.set_target_active(false)
		var slide := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		slide.tween_property(block, "position", dest, 0.55).set_trans(Tween.TRANS_SINE)
		if stop != GRID_STOPS.back():
			slide.tween_callback(block.set_target_active.bind(true))
		return


func open_chest(chest_id: String, bean_count: int, grants_frog: bool) -> bool:
	var flag := "opened_" + chest_id
	var first_time := SessionManager.set_flag_once(flag)
	var lid: Node3D = _chest_lids.get(chest_id, null)
	if lid != null:
		lid.rotation_degrees.x = -105.0
	var target: SpellTarget = _targets.get(chest_id, null)
	if target != null:
		target.set_target_active(false)
	if first_time:
		if bean_count > 0:
			SessionManager.collect_unique_item(chest_id + "_beans", bean_count)
			hud.show_cast_feedback(SessionManager.ui("willow.chest_beans") % bean_count)
		if grants_frog:
			_heal_player(25)
			hud.show_cast_feedback(SessionManager.ui("willow.chocolate_frog"))
		hud.refresh_status()
	return first_time


func activate_gargoyle(index: int) -> void:
	player.activate_lumos(26.0)
	var sid := "willow_gargoyle_%02d" % index
	var eye_mat: StandardMaterial3D = _gargoyle_eyes.get(sid, null)
	if eye_mat != null:
		eye_mat.emission_energy_multiplier = 3.2
	if index == 1:
		dispel_lumos_wall_1()
	elif index == 2:
		reveal_lumos_ledge()
	elif index == 3:
		dispel_lumos_wall_2()


func dispel_lumos_wall_1() -> bool:
	var first := SessionManager.set_flag_once("willow_lumos_wall_1_open")
	_set_solid_enabled(_lumos_wall_1, false)
	if _lumos_wall_1_sparkles != null:
		_lumos_wall_1_sparkles.visible = false
	if first:
		hud.show_cast_feedback(SessionManager.ui("willow.lumos_dispel"))
	return first


func activate_dragon_fountain() -> bool:
	var first := SessionManager.set_flag_once("willow_fountain_activated")
	if _dragon_statue != null:
		var tw := create_tween()
		tw.tween_property(_dragon_statue, "rotation:y", _dragon_statue.rotation.y + PI * 0.5, 0.85)
	if first:
		SessionManager.collect_unique_item("willow_fountain_beans", 2)
		hud.show_cast_feedback(SessionManager.ui("willow.fountain_beans"))
		hud.refresh_status()
	return first


func push_flipendo_luggage() -> bool:
	var first := SessionManager.set_flag_once("willow_luggage_pushed")
	var dest := Arch.ue(-976, 192, -512)
	if _luggage_target != null:
		if first:
			var tw := create_tween()
			tw.tween_property(_luggage_target, "position", dest, 0.75)
		else:
			_luggage_target.position = dest
		_luggage_target.set_target_active(false)
	if first:
		hud.show_cast_feedback(SessionManager.ui("willow.luggage_pushed"))
	return first


func open_secret_1() -> bool:
	var first := SessionManager.set_flag_once("willow_secret_01_open")
	if _secret1_door != null:
		_set_solid_enabled(_secret1_door, false)
	if _secret1_rays != null:
		_secret1_rays.visible = false
	var target: SpellTarget = _targets.get("willow_secret_01_lock", null)
	if target != null:
		target.set_target_active(false)
		target.hide()
	if first:
		hud.show_cast_feedback(SessionManager.ui("willow.secret_found"))
	return first


func free_ron_from_willow() -> bool:
	var first := SessionManager.set_flag_once("willow_ron_freed")
	SessionManager.set_flag_once("willow_gate_unlocked")
	var target: SpellTarget = _targets.get("willow_save_ron_knot", null)
	if target != null:
		target.set_target_active(false)
		target.hide()
	if _willow_ron_holder != null:
		_willow_ron_holder.visible = false
	if _ron_gate != null:
		_set_solid_enabled(_ron_gate, false)
	if first:
		_car_flying_away = true
		_car_flight_t = 0.0
		LocalAudio.effect("willow_base_woodmovement")
		hud.show_cast_feedback(SessionManager.ui("willow.ron_freed"))
	elif _crashed_car != null:
		_crashed_car.visible = false
	return first


func reveal_lumos_ledge() -> bool:
	var first := SessionManager.set_flag_once("willow_lumos_ledge_revealed")
	_set_solid_enabled(_lumos_ledge, true)
	if _lumos_ledge_sparkles != null:
		_lumos_ledge_sparkles.visible = false
	if first:
		hud.show_cast_feedback(SessionManager.ui("willow.lumos_ledge"))
	return first


func dispel_lumos_wall_2() -> bool:
	var first := SessionManager.set_flag_once("willow_lumos_wall_2_open")
	_set_solid_enabled(_lumos_wall_2, false)
	if _lumos_wall_2_sparkles != null:
		_lumos_wall_2_sparkles.visible = false
	if first:
		hud.show_cast_feedback(SessionManager.ui("willow.lumos_dispel"))
	return first


func raise_magic_stairs() -> bool:
	var first := SessionManager.set_flag_once("willow_stairs_raised")
	var target: SpellTarget = _targets.get("willow_stair_button", null)
	if target != null:
		target.set_target_active(false)
		target.hide()
	if _stair_button_mesh != null:
		_stair_button_mesh.position = Arch.ue(2752, -2864, -400)
	if first:
		_stairs_animating = true
		_stairs_timer = 0.0
		hud.show_cast_feedback(SessionManager.ui("willow.stairs_raised"))
	else:
		for step in _stair_steps:
			step.body.position = step.target
		_finish_stairs()
	return first


func _finish_stairs() -> void:
	# The moving steps support Harry until they settle. Use only the smooth
	# ramp afterwards so he cannot snag on the edges between steps.
	_set_solid_enabled(_stair_ramp_body, true)
	for step in _stair_steps:
		step.body.get_node("CollisionShape3D").set_deferred("disabled", true)


func open_secret_2() -> bool:
	var first := SessionManager.set_flag_once("willow_secret_02_open")
	_set_solid_enabled(_secret2_gate, false)
	var target: SpellTarget = _targets.get("willow_secret_02_lock", null)
	if target != null:
		target.set_target_active(false)
		target.hide()
	if first:
		hud.show_cast_feedback(SessionManager.ui("willow.secret_found"))
	return first


func open_upper_gate(index: int) -> bool:
	var flag := "willow_upper_gate_%d_open" % index
	var first := SessionManager.set_flag_once(flag)
	var gate := _gate1 if index == 1 else _gate2
	_set_solid_enabled(gate, false)
	return first


func collect_wizard_card() -> bool:
	var first := SessionManager.set_flag_once("willow_card_starkey_collected")
	if _wizard_card_node != null:
		_wizard_card_node.visible = false
	if first and SessionManager.bridge != null:
		SessionManager.bridge.collect_wizard_card("bronze", "card_bronze_hesper_starkey")
		hud.show_cast_feedback(SessionManager.ui("willow.card_starkey"))
		hud.refresh_status()
	return first


func _heal_player(amount: int) -> void:
	if SessionManager.bridge == null:
		return
	# Restore stamina cleanly via bridge respawn/heal semantics when injured.
	if SessionManager.get_health() < SessionManager.get_max_health():
		var missing := SessionManager.get_max_health() - SessionManager.get_health()
		var heal_delta := mini(amount, missing)
		if heal_delta > 0:
			SessionManager.bridge.respawn_player()
			var remain_dmg := missing - heal_delta
			if remain_dmg > 0:
				SessionManager.bridge.damage_player_json(remain_dmg)


func _restore_persisted_world_state() -> void:
	var block: SpellTarget = _targets.willow_jump_block
	for stop in GRID_STOPS:
		if SessionManager.has_flag("willow_grid_%d" % stop):
			block.position = Arch.ue(stop, -1536, -512)
			block.set_target_active(stop != GRID_STOPS.back())
	if SessionManager.has_flag("opened_willow_alo_chest_01"):
		open_chest("willow_alo_chest_01", 0, false)
	if SessionManager.has_flag("willow_lumos_wall_1_open"):
		dispel_lumos_wall_1()
	if SessionManager.has_flag("willow_fountain_activated") and _dragon_statue != null:
		_dragon_statue.rotation.y += PI * 0.5
	if SessionManager.has_flag("willow_luggage_pushed"):
		push_flipendo_luggage()
	if SessionManager.has_flag("opened_willow_frog_chest"):
		open_chest("willow_frog_chest", 0, false)
	if SessionManager.has_flag("willow_secret_01_open"):
		open_secret_1()
	if SessionManager.has_flag("opened_willow_secret_01_chest"):
		open_chest("willow_secret_01_chest", 0, false)
	if SessionManager.has_flag("willow_ron_freed"):
		free_ron_from_willow()
	if SessionManager.has_flag("willow_lumos_ledge_revealed"):
		reveal_lumos_ledge()
	if SessionManager.has_flag("willow_lumos_wall_2_open"):
		dispel_lumos_wall_2()
	if SessionManager.has_flag("willow_stairs_raised"):
		raise_magic_stairs()
	if SessionManager.has_flag("willow_secret_02_open"):
		open_secret_2()
	if SessionManager.has_flag("opened_willow_secret_02_chest"):
		open_chest("willow_secret_02_chest", 0, false)
	if SessionManager.has_flag("willow_upper_gate_1_open"):
		open_upper_gate(1)
	if SessionManager.has_flag("willow_upper_gate_2_open"):
		open_upper_gate(2)
	if SessionManager.has_flag("willow_card_starkey_collected") and _wizard_card_node != null:
		_wizard_card_node.visible = false


## ---------------------------------------------------------------------------
## ARRIVAL CUTSCENE, SAVE, PAUSE & PER-FRAME ANIMATION
## ---------------------------------------------------------------------------
func _start_arrival_cutscene() -> void:
	control_state = "cutscene"
	player.controls_enabled = false
	arrival_camera.current = true
	hud.set_cutscene_mode(true)
	SessionManager.record_event("willow_state:cutscene")
	cutscene.beat_changed.connect(hud.set_subtitle)
	cutscene.sequence_finished.connect(_on_arrival_finished)
	LocalAudio.effect("anglia_crash_short")
	cutscene.start_sequence(SessionManager.get_dialogue_beats("willow_arrival"))


func skip_arrival_cutscene() -> void:
	cutscene.skip()


func _on_arrival_finished(was_skipped: bool) -> void:
	if was_skipped:
		LocalAudio.stop_effects()
	SessionManager.record_event("willow_arrival_finished:skipped=%s" % str(was_skipped))
	SessionManager.set_flag_once("willow_arrival_done")
	_enter_walking_state()


func _enter_walking_state() -> void:
	control_state = "walking"
	hud.set_cutscene_mode(false)
	hud.set_subtitle("", "")
	player.controls_enabled = true
	player.activate_camera()
	SessionManager.record_event("willow_state:walking")


func save_checkpoint() -> Dictionary:
	return SessionManager.save_game("Adv1Willow", player.global_position, player.rotation.y)


func _toggle_pause() -> void:
	if control_state != "walking":
		return
	var paused := not get_tree().paused
	get_tree().paused = paused
	hud.set_pause_visible(paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_elapsed += delta

	# Sway Whomping Willow canopy & trapped Ron.
	if _willow_canopy != null:
		_willow_canopy.rotation.y = sin(_elapsed * 0.95) * 0.24
		_willow_canopy.rotation.z = cos(_elapsed * 1.3) * 0.08
	if _willow_ron_holder != null and _willow_ron_holder.visible:
		_willow_ron_holder.position.y = Arch.ue(236, -195, -160).y + sin(_elapsed * 2.1) * 0.28

	# Crashed Ford Anglia flying off after freeing Ron.
	if _car_flying_away and _crashed_car != null:
		_car_flight_t += delta
		_crashed_car.position += Vector3(-5.5, 4.2, -6.8) * delta
		_crashed_car.rotation.y += delta * 0.35
		if _car_flight_t > 6.5:
			_car_flying_away = false
			_crashed_car.visible = false

	# Animate 16-step rising staircase smoothly.
	if _stairs_animating:
		_stairs_timer += delta
		var all_done := true
		for step in _stair_steps:
			var t := clampf(_stairs_timer / float(step.duration), 0.0, 1.0)
			step.body.position = (step.base as Vector3).lerp(step.target as Vector3, smoothstep(0.0, 1.0, t))
			if t < 1.0:
				all_done = false
		if all_done:
			_stairs_animating = false
			_finish_stairs()

	# Animate torches, wisps & rain.
	for torch in _env_refs.get("torches", []):
		var ph: float = torch.phase
		var fl: MeshInstance3D = torch.flame
		fl.scale = Vector3(1.0, 0.92 + sin(_elapsed * 9.5 + ph) * 0.18, 1.0)
		var lamp: OmniLight3D = torch.light
		if lamp != null:
			lamp.light_energy = 2.4 + sin(_elapsed * 7.8 + ph) * 0.35
	for w in _env_refs.get("wisps", []):
		var orig: Vector3 = w.origin
		var ph: float = w.phase
		w.node.position = orig + Vector3(cos(_elapsed * 0.9 + ph) * 0.9, sin(_elapsed * 1.4 + ph) * 0.45, sin(_elapsed * 0.8 + ph) * 0.9)
	for drop in _env_refs.get("rain_drops", []):
		var d: Node3D = drop.node
		d.position.y -= 18.0 * delta
		if d.position.y < 0.2:
			d.position.y = float(drop.y_max)

	# Spin Save Books, Chocolate Frogs & Bronze Wizard Card.
	for sb in _save_books:
		sb.book.rotation.y += delta * 1.2
		sb.book.position.y = 1.32 + sin(_elapsed * 2.5) * 0.08
	for f in _frogs:
		if not f.collected and is_instance_valid(f.node):
			f.node.position.y = (f.origin as Vector3).y + absf(sin(_elapsed * 4.2)) * 0.32
	if _wizard_card_node != null and _wizard_card_node.visible:
		_wizard_card_node.rotation.y += delta * 1.8

	# Update Whomping Root timed slam cycles & proximity checks during walking.
	_update_whomping_roots(delta)
	if control_state == "walking":
		_check_proximity_triggers(delta)


func _update_whomping_roots(delta: float) -> void:
	if _root_hit_cooldown > 0.0:
		_root_hit_cooldown = maxf(0.0, _root_hit_cooldown - delta)
	var ron_freed := SessionManager.has_flag("willow_ron_freed")
	for r in _root_hazards:
		var holder: Node3D = r.node
		var mat: ShaderMaterial = r.mat
		if ron_freed:
			mat.set_shader_parameter("flare", 0.)
			holder.position.y = lerpf(holder.position.y, -2.6, clampf(delta * 4.0, 0.0, 1.0))
			r.active = false
			continue
		var cycle := fmod(_elapsed + float(r.phase), 4.4)
		var target_y := -2.8
		var glow := 0.0
		var active := false
		if cycle < 1.1:
			# Telegraphing rumble right before eruption.
			target_y = -2.2 + sin(_elapsed * 28.0) * 0.12
			glow = 1.2
		elif cycle < 2.5:
			# Erupted & whipping!
			target_y = 0.0
			glow = 2.0
			active = true
		holder.position.y = lerpf(holder.position.y, target_y, clampf(delta * 9.0, 0.0, 1.0))
		mat.set_shader_parameter("flare", glow)
		r.active = active

		if active and control_state == "walking" and _root_hit_cooldown <= 0.0:
			var d := Vector2(player.global_position.x - holder.position.x, player.global_position.z - holder.position.z).length()
			if d < 1.35 and absf(player.global_position.y - holder.position.y) < 2.2:
				_root_hit_cooldown = 1.25
				if SessionManager.bridge != null:
					var dmg_res: Dictionary = JSON.parse_string(SessionManager.bridge.damage_player_json(15))
					hud.refresh_status()
					hud.show_cast_feedback(SessionManager.ui("willow.root_hit"))
					if str(dmg_res.get("outcome", "")) == "defeated":
						SessionManager.bridge.respawn_player()
						# A closed north passage must never strand a returning player.
						var spawn := Arch.ue(824, 222)
						if SessionManager.has_flag("willow_closed_Block01"):
							spawn = Arch.ue(-996, -300)
						player.global_position = spawn + Vector3.UP * 0.05
						player.velocity = Vector3.ZERO
						hud.refresh_status()


func _check_proximity_triggers(_delta: float) -> void:
	var ppos := player.global_position
	_close_passages(ppos)

	# A book saves on entry. Standing still must not overwrite the backup.
	var nearby := ""
	for book in _save_books:
		if ppos.distance_to(book.pos) < 1.75:
			nearby = book.id
			break
	if nearby != _near_book:
		_near_book = nearby
		if not nearby.is_empty():
			save_checkpoint()

	# 2. Lumos proximity reveals if Harry approaches with Lumos active.
	if player.is_lumos_active():
		if not SessionManager.has_flag("willow_lumos_wall_1_open") and ppos.distance_to(Arch.ue(-896, 1552, -512)) < 4.8:
			dispel_lumos_wall_1()
		if not SessionManager.has_flag("willow_lumos_ledge_revealed") and ppos.distance_to(Arch.ue(1536, -672, -512)) < 4.8:
			reveal_lumos_ledge()
		if not SessionManager.has_flag("willow_lumos_wall_2_open") and ppos.distance_to(Arch.ue(2752, -2256, -512)) < 4.8:
			dispel_lumos_wall_2()

	# 3. Auto-opening Upper Courtyard Gates (Gate1 & Gate2).
	if not SessionManager.has_flag("willow_upper_gate_1_open") and ppos.distance_to(Arch.ue(1344, -2688, -256)) < 3.6:
		open_upper_gate(1)
	if not SessionManager.has_flag("willow_upper_gate_2_open") and ppos.distance_to(Arch.ue(192, -2944, -256)) < 3.6:
		open_upper_gate(2)

	# 4. Loose Chocolate Frogs.
	for f in _frogs:
		if not f.collected and is_instance_valid(f.node) and ppos.distance_to(f.origin) < 1.35:
			f.collected = true
			SessionManager.collect_unique_item(f.id, 0)
			_heal_player(25)
			hud.show_cast_feedback(SessionManager.ui("willow.chocolate_frog"))
			hud.refresh_status()
			f.node.queue_free()

	# 5. Bronze Wizard Card (Hesper Starkey).
	if _wizard_card_node != null and _wizard_card_node.visible:
		if ppos.distance_to(_wizard_card_node.position) < 1.85:
			collect_wizard_card()

	# 6. Contextual one-time tutorial guidance hints.
	for h in _area_hints:
		if not SessionManager.has_flag(h.flag) and ppos.distance_to(h.pos) < float(h.radius):
			SessionManager.set_flag_once(h.flag)
			hud.show_cast_feedback(SessionManager.ui(h.key))


func _unhandled_input(event: InputEvent) -> void:
	if control_state != "walking":
		return
	if event.is_action_pressed("pause_game"):
		_toggle_pause()
	elif event.is_action_pressed("quick_save") and not get_tree().paused:
		save_checkpoint()
