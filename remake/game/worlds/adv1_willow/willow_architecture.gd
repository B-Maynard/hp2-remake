class_name WillowArchitecture
extends RefCounted

## One-to-one architectural & prop builder for `Adv1Willow`, authored from measured
## room dimensions, elevations, walls, pits, arches, fountains, torches, and landmarks
## of `Maps/Adv1Willow.unr` at 0.021 m / UE unit (non-mirrored chirality).
##
## Coordinate mapping:
##   Godot X = UE X * 0.021  (East +X, West -X)
##   Godot Y = (UE Z + 512) * 0.021  (Up +Y, courtyard floor = 0.0 m)
##   Godot Z = UE Y * 0.021  (North +Z, South -Z)

const Finishes = preload("res://presentation/storm/finishes.gd")
const UE_SCALE := 0.021
const UE_GROUND_Z := -512.0


static func ue(x: float, y: float, z: float = UE_GROUND_Z) -> Vector3:
	return Vector3(x * UE_SCALE, (z - UE_GROUND_Z) * UE_SCALE, y * UE_SCALE)


static func ue_size(dx: float, dy: float, dz: float) -> Vector3:
	return Vector3(absf(dx) * UE_SCALE, absf(dz) * UE_SCALE, absf(dy) * UE_SCALE)


static func build_level(root: Node3D) -> Dictionary:
	var env_root := Node3D.new()
	env_root.name = "WillowEnvironment"
	root.add_child(env_root)

	var mats := create_materials()
	var scenery := preload("res://presentation/storm/scenery.gd").new()
	var refs := {
		"env_root": env_root,
		"scenery": scenery,
		"materials": mats,
		"torches": [],
		"wisps": [],
		"rain_drops": [],
		"water_surfaces": [],
	}

	setup_atmosphere(env_root)
	_build_section1_courtyard(env_root, mats)
	_build_section2_alo_chest_and_lumos1(env_root, mats)
	_build_section3_fountain_and_luggage(env_root, mats, refs)
	_build_section4_south_alcove_and_secret1(env_root, mats)
	_build_section5_east_lumos_and_save2(env_root, mats)
	_build_section6_jump_arena(env_root, mats)
	_build_section7_east_corridor_and_stairwell(env_root, mats)
	_build_section8_upper_courtyard_and_exit(env_root, mats, refs)
	for section in env_root.get_children():
		if section.name.begins_with("Section"):
			scenery.section(section, mats)
	_build_distant_hogwarts_silhouettes(env_root, mats, scenery)
	_build_torches(env_root, mats, refs)
	_build_atmosphere_particles(env_root, mats, refs)

	return refs


static func create_materials() -> Dictionary:
	var grass := Finishes.surface("turf", Color("536143"), .94, 0., true)
	var dirt := Finishes.surface("dirt", Color("785137"), .96)
	var slate := Finishes.surface("slate", Color("62606a"), .86)
	var slate_dark := Finishes.surface("slate", Color(0.19, 0.21, 0.24), 0.88)
	var stone_wall := Finishes.surface("wall", Color("746c68"), .88, 0., true)
	var stone_trim := Finishes.surface("stone", Color("968779"), .8)
	var pillar_stone := Finishes.surface("wall", Color(0.36, 0.35, 0.37), 0.82)
	var wood_dark := Finishes.surface("oak", Color(0.26, 0.17, 0.11), 0.85)
	var iron := Finishes.surface("metal", Color(0.18, 0.19, 0.22), 0.45, 0.65)
	var water := Finishes.surface("water", Color("28566b"), .32, .1)
	var flame := MaterialFactory.make_solid(Color(1.0, 0.66, 0.18), 0.1, 0.0, Color(1.0, 0.58, 0.12), 3.4)
	var wisp := MaterialFactory.make_solid(Color(0.70, 0.92, 1.0), 0.1, 0.0, Color(0.55, 0.85, 1.0), 2.2)
	var rain := MaterialFactory.make_solid(Color("7788a7"), .8)
	var moss_bank := Finishes.surface("turf", Color(0.17, 0.25, 0.16), 0.95)
	var illusion := Finishes.surface("wall", Color("627795"), 0.62)
	var secret_ray := MaterialFactory.make_solid(Color(1.0, 0.88, 0.42), 0.1, 0.0, Color(1.0, 0.86, 0.38), 2.2)
	return {
		"grass": grass,
		"dirt": dirt,
		"slate": slate,
		"slate_dark": slate_dark,
		"stone_wall": stone_wall,
		"stone_trim": stone_trim,
		"pillar_stone": pillar_stone,
		"wood_dark": wood_dark,
		"iron": iron,
		"water": water,
		"flame": flame,
		"wisp": wisp,
		"rain": rain,
		"moss_bank": moss_bank,
		"illusion": illusion,
		"secret_ray": secret_ray,
	}


static func clearing(mats: Dictionary, center: Vector3, radius: float) -> ShaderMaterial:
	var lawn := mats.grass.duplicate() as ShaderMaterial
	lawn.set_shader_parameter("clearing", Vector3(center.x, center.z, radius))
	lawn.set_shader_parameter("soil", Finishes.MAPS.grain)
	lawn.set_shader_parameter("earth", Color("75503a"))
	return lawn


static func setup_atmosphere(parent: Node3D) -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "StormNightEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://presentation/opening/night.gdshader")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8799bc")
	env.ambient_light_energy = 0.56
	env.fog_enabled = true
	env.fog_light_color = Color(0.14, 0.18, 0.28)
	env.fog_density = 0.0065
	env.fog_sky_affect = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	world_env.environment = env
	parent.add_child(world_env)


## ---------------------------------------------------------------------------
## SECTION 1: Circular Whomping Willow Courtyard
## UE bounds: X [-1280..1344], Y [-1152..1344], Z = -512 (radius ~1280 UU = 26.9 m)
## ---------------------------------------------------------------------------
static func _build_section1_courtyard(parent: Node3D, mats: Dictionary) -> void:
	var sec := Node3D.new()
	sec.name = "Section1_WillowCourtyard"
	parent.add_child(sec)

	# Main courtyard floor slab covering the full circular basin.
	var lawn := clearing(mats, ue(180, 15), 7.8)
	_add_ue_box(sec, "CourtyardFloor", -1360, 1408, -1280, 1408, -576, -512, lawn)

	# Central worn dirt mound & ring around the Whomping Willow.
	var dirt_ring := MeshInstance3D.new()
	dirt_ring.name = "WillowDirtMound"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 8.4
	cyl.bottom_radius = 10.6
	cyl.height = 0.16
	dirt_ring.mesh = cyl
	dirt_ring.position = ue(180, 15, -512) + Vector3(0.0, 0.04, 0.0)
	dirt_ring.material_override = lawn
	sec.add_child(dirt_ring)

	# Flagstone pathway rings leading from spawn toward the North archway, South alcove & East gate.
	_add_ue_box(sec, "SpawnStonePad", 720, 1020, 120, 340, -514, -508, mats.slate, false)
	_add_ue_box(sec, "NorthArchPath", -420, -220, 960, 1360, -514, -508, mats.slate, false)
	_add_ue_box(sec, "EastGatePath", 1040, 1360, -400, -240, -514, -508, mats.slate, false)
	_add_ue_box(sec, "SouthAlcovePath", -220, 220, -1180, -860, -514, -508, mats.slate, false)

	# Octagonal / 16-segment surrounding courtyard castle walls + mossy earthen embankments!
	# Openings left cleanly for:
	#  - North Archway (X [-448..-192], Y ~ 1280..1350) -> Section 2
	#  - West Overlook Ledge (X [-1280..-928], Y [-128..128], Z = -352) -> Section 3 drop-down
	#  - South Alcove (X [-434..288], Y ~ -1180) -> Section 4
	#  - East RonGate (X = 1344, Y [-384..-256]) -> Section 5
	# North-East wall & embankment (from East side above RonGate up to North Archway).
	_add_ue_box(sec, "Wall_NE_East", 1312, 1408, -256, 720, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "Bank_NE_Corner", 920, 1360, 680, 1260, -512, -224, mats.moss_bank)
	_add_ue_box(sec, "Wall_North_EastHalf", -192, 980, 1260, 1380, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "Wall_North_WestHalf", -1140, -448, 1260, 1380, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "Bank_NW_Corner", -1240, -880, 720, 1280, -512, -224, mats.moss_bank)

	# Archway header & stone buttress pillars at North Archway (X [-448..-192], Y=1312).
	_add_ue_box(sec, "NorthArchLintel", -480, -160, 1260, 1380, -256, -140, mats.stone_trim)
	_add_ue_box(sec, "NorthArchPillarL", -480, -432, 1240, 1396, -512, -120, mats.pillar_stone)
	_add_ue_box(sec, "NorthArchPillarR", -208, -160, 1240, 1396, -512, -120, mats.pillar_stone)

	# West wall separating Courtyard from Luggage corridor (X [-928..-848], Y [128..760]).
	_add_ue_box(sec, "Wall_West_NorthOfLedge", -928, -848, 128, 760, -512, -256, mats.stone_wall)
	# South-West courtyard wall (from South of West Overlook Ledge down to South Alcove).
	_add_ue_box(sec, "Wall_SW_Upper", -1280, -1180, -640, -128, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "Wall_SW_Diag1", -1180, -840, -960, -600, -512, -192, mats.stone_wall)
	_add_ue_box(sec, "Wall_SW_Diag2", -880, -434, -1240, -940, -512, -192, mats.stone_wall)

	# South-East courtyard wall (from South Alcove around to South of RonGate).
	_add_ue_box(sec, "Wall_SE_South", 288, 920, -1240, -1040, -512, -192, mats.stone_wall)
	_add_ue_box(sec, "Wall_SE_Diag", 860, 1344, -1120, -680, -512, -192, mats.stone_wall)
	_add_ue_box(sec, "Wall_SE_East", 1312, 1408, -720, -384, -512, -160, mats.stone_wall)

	# East RonGate frame (X = 1344, Y [-384..-256]).
	_add_ue_box(sec, "EastGateLintel", 1312, 1408, -416, -224, -320, -140, mats.stone_trim)
	_add_ue_box(sec, "EastGatePillarN", 1300, 1420, -256, -216, -512, -120, mats.pillar_stone)
	_add_ue_box(sec, "EastGatePillarS", 1300, 1420, -424, -384, -512, -120, mats.pillar_stone)

	# Stone coping trim along courtyard walls for architectural detail.
	_add_ue_box(sec, "Trim_NorthEast", -192, 980, 1252, 1388, -168, -144, mats.stone_trim, false)
	_add_ue_box(sec, "Trim_NorthWest", -1140, -448, 1252, 1388, -168, -144, mats.stone_trim, false)


## ---------------------------------------------------------------------------
## SECTION 2: North-West Alohomora Chest Pit & First Lumos Gargoyle
## UE bounds: X [-1152..-192], Y [1312..1920], Z [-640..-512]
## ---------------------------------------------------------------------------
static func _build_section2_alo_chest_and_lumos1(parent: Node3D, mats: Dictionary) -> void:
	var sec := Node3D.new()
	sec.name = "Section2_AloChest_Lumos1"
	parent.add_child(sec)

	# Entry landing north of archway (Y [1344..1440], Z = -512).
	_add_ue_box(sec, "EntryLanding", -448, -192, 1344, 1440, -576, -512, mats.slate)

	# 6 descending stone steps into the chest pit (Y 1440..1664, Z -512 -> -640).
	for i in range(6):
		var y0 := 1440.0 + i * 32.0
		var y1 := y0 + 32.0
		var top_z := -528.0 - i * 16.0
		_add_ue_box(sec, "PitStep_%d" % i, -448, -192, y0, y1, -704, top_z, mats.slate)

	# Sunken chest pit floor (X [-704..-192], Y [1664..1920], Z = -640).
	_add_ue_box(sec, "ChestPitFloor", -704, -192, 1632, 1920, -704, -640, mats.slate_dark)
	# Corner stone plinth accents inside pit.
	_add_ue_box(sec, "PitTrimNE", -224, -192, 1888, 1920, -640, -608, mats.stone_trim)
	_add_ue_box(sec, "PitTrimNW", -448, -416, 1888, 1920, -640, -608, mats.stone_trim)

	# Two climbable low stone walls going West out of the pit (Z -640 -> -576 -> -512).
	# Teaches: "To climb over low walls, I just have to walk into them."
	_add_ue_box(sec, "ClimbLedge1", -768, -704, 1664, 1920, -704, -576, mats.stone_trim)
	_add_ue_box(sec, "Lumos1ChamberFloor", -1056, -768, 1312, 1920, -704, -512, mats.slate)

	# Gargoyle #1 stone plinth alcove on West wall (X [-1152..-1056], Y [1728..1856], Z = -448).
	_add_ue_box(sec, "Gargoyle1Plinth", -1152, -1056, 1728, 1856, -576, -448, mats.stone_trim)

	# Walls enclosing Section 2.
	_add_ue_box(sec, "Sec2_EastWall", -192, -128, 1344, 1968, -704, -160, mats.stone_wall)
	_add_ue_box(sec, "Sec2_NorthWall", -1184, -128, 1920, 1984, -704, -160, mats.stone_wall)
	_add_ue_box(sec, "Sec2_SouthDivider", -768, -448, 1344, 1664, -704, -160, mats.stone_wall)
	_add_ue_box(sec, "Sec2_WestWall_N", -1216, -1152, 1568, 1984, -704, -160, mats.stone_wall)
	_add_ue_box(sec, "Sec2_WestWall_AlcoveS", -1152, -1024, 1568, 1728, -576, -160, mats.stone_wall)
	_add_ue_box(sec, "Sec2_WestWall_AlcoveN", -1152, -1024, 1856, 1920, -576, -160, mats.stone_wall)
	_add_ue_box(sec, "Sec2_SouthWall", -1056, -768, 1248, 1312, -576, -160, mats.stone_wall)

	# Flanking pillars around FirstLumosGargoyleWall at Y = 1568.
	_add_ue_box(sec, "Lumos1PillarE", -800, -768, 1568, 1600, -512, -240, mats.pillar_stone)
	_add_ue_box(sec, "Lumos1PillarW", -1024, -992, 1568, 1600, -512, -240, mats.pillar_stone)
	# Pillars framing West passage at X = -1024.
	_add_ue_box(sec, "WestPassPillarS", -1056, -1024, 1312, 1344, -512, -240, mats.pillar_stone)
	_add_ue_box(sec, "WestPassPillarN", -1056, -1024, 1536, 1568, -512, -240, mats.pillar_stone)


## ---------------------------------------------------------------------------
## SECTION 3: West Save Book #1, Dragon Fountain Courtyard & Flipendo Luggage
## UE bounds: X [-2064..-900], Y [-128..1704], Z [-512..-352]
## ---------------------------------------------------------------------------
static func _build_section3_fountain_and_luggage(parent: Node3D, mats: Dictionary, refs: Dictionary) -> void:
	var sec := Node3D.new()
	sec.name = "Section3_Fountain_Luggage"
	parent.add_child(sec)

	# Connecting passage West from Lumos #1 into Dragon Fountain Courtyard.
	_add_ue_box(sec, "WestPassFloor", -1552, -1024, 1312, 1568, -576, -512, mats.slate)
	_add_ue_box(sec, "WestPassWallN", -1552, -1024, 1568, 1648, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "WestPassWallS", -1552, -1024, 1232, 1312, -512, -160, mats.stone_wall)

	# Dragon Fountain Courtyard floor (X [-2096..-1552], Y [1184..1728], Z = -512).
	_add_ue_box(sec, "FountainYardFloor", -2096, -1552, 1184, 1728, -576, -512, mats.slate)
	_add_ue_box(sec, "FountainYardWallN", -2160, -1552, 1728, 1808, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "FountainYardWallW", -2160, -2096, 800, 1808, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "FountainYardWallE", -1552, -1488, 1016, 1312, -512, -160, mats.stone_wall)

	# Dragon Fountain at (-1936, 1576): rim walls, glowing water pool, center pedestal & 4 dragon heads.
	_add_ue_box(sec, "FountainRimN", -2064, -1808, 1672, 1704, -512, -480, mats.stone_trim)
	_add_ue_box(sec, "FountainRimS", -2064, -1808, 1448, 1480, -512, -480, mats.stone_trim)
	_add_ue_box(sec, "FountainRimW", -2064, -2032, 1480, 1672, -512, -480, mats.stone_trim)
	_add_ue_box(sec, "FountainRimE", -1840, -1808, 1480, 1672, -512, -480, mats.stone_trim)
	var pool := _add_ue_box(sec, "FountainWater", -2032, -1840, 1480, 1672, -512, -492, mats.water, false)
	refs.water_surfaces.append(pool)
	_add_ue_box(sec, "FountainPedestalBase", -1968, -1904, 1544, 1608, -512, -384, mats.pillar_stone)
	_add_ue_box(sec, "FountainPedestalTop", -1957, -1915, 1555, 1597, -384, -368, mats.stone_trim)
	var fountain_light := OmniLight3D.new()
	fountain_light.name = "DragonFountainAccentLight"
	fountain_light.position = ue(-1936, 1576, -290)
	fountain_light.light_color = Color(0.55, 0.80, 1.0)
	fountain_light.light_energy = 1.8
	fountain_light.omni_range = 8.5
	sec.add_child(fountain_light)
	for offset in [Vector2(0, -52), Vector2(52, 0), Vector2(0, 52), Vector2(-52, 0)]:
		refs.scenery.add("Spout", ue(-1936 + offset.x, 1576 + offset.y, -410), atan2(offset.x, offset.y))

	refs.scenery.flush(sec)

	# South-West corridor from Fountain Courtyard down to Luggage corridor.
	_add_ue_box(sec, "SWCorridorVert", -1936, -1728, 832, 1184, -576, -512, mats.slate)
	_add_ue_box(sec, "SWCorridorHoriz", -1936, -1080, 832, 1016, -576, -512, mats.slate)
	_add_ue_box(sec, "SWCorridorDiag", -1240, -960, 528, 860, -576, -512, mats.slate)
	# Corridor walls.
	_add_ue_box(sec, "SWCorridorWallW_Low", -2000, -1936, 768, 1184, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "SWCorridorWallS", -2000, -1240, 768, 832, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "SWCorridorWallN_Mid", -1728, -1120, 1016, 1184, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "SWCorridorWallE_Diag", -960, -880, 528, 920, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "SWCorridorWallW_Luggage", -1344, -1280, -160, 832, -512, -160, mats.stone_wall)

	# Luggage Alcove floor (X [-1280..-880], Y [128..528], Z = -512).
	_add_ue_box(sec, "LuggageAlcoveFloor", -1280, -880, 128, 560, -576, -512, mats.dirt)

	# West Overlook Ledge (X [-1280..-928], Y [-128..128], Z = -352 -> height +3.36 m!).
	# Harry pushes FlipendoLuggage up to Y = 192 (top Z = -448 -> +1.34 m) and climbs up here!
	_add_ue_box(sec, "WestOverlookLedge", -1280, -928, -128, 128, -512, -352, mats.slate)
	_add_ue_box(sec, "WestOverlookTrim", -1280, -928, -128, 128, -358, -350, mats.stone_trim, false)
	# Parapet wall on East side of ledge with an arched lookout opening onto the Willow courtyard.
	_add_ue_box(sec, "WestOverlookParapetN", -928, -896, 68, 128, -352, -160, mats.stone_wall)
	_add_ue_box(sec, "WestOverlookParapetS", -928, -896, -128, -68, -352, -160, mats.stone_wall)
	_add_ue_box(sec, "WestOverlookParapetTop", -928, -896, -128, 128, -160, -120, mats.stone_trim)
	# Stepping drop lip South of West Overlook Ledge so landing into South-West courtyard is clear.
	_add_ue_box(sec, "WestOverlookDropZone", -1200, -768, -424, -128, -576, -512, mats.grass)


## ---------------------------------------------------------------------------
## SECTION 4: South Alcove (Chocolate Frog Chest & Secret Area #1)
## UE bounds: X [-582..434], Y [-1712..-986], Z = -512
## ---------------------------------------------------------------------------
static func _build_section4_south_alcove_and_secret1(parent: Node3D, mats: Dictionary) -> void:
	var sec := Node3D.new()
	sec.name = "Section4_SouthAlcove_Secret1"
	parent.add_child(sec)

	# South Alcove grass floor extending from courtyard down to Secret01door.
	_add_ue_box(sec, "SouthAlcoveFloor", -448, 320, -1344, -986, -576, -512, mats.grass)
	# Secret Area #1 hidden stone vault behind Secret01door (X [-128..128], Y [-1712..-1344], Z = -512).
	_add_ue_box(sec, "Secret1Floor", -128, 128, -1712, -1344, -576, -512, mats.slate)
	_add_ue_box(sec, "Secret1WallW", -192, -128, -1776, -1280, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "Secret1WallE", 128, 192, -1776, -1280, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "Secret1WallS", -192, 192, -1776, -1712, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "Secret1Lintel", -160, 160, -1360, -1312, -288, -160, mats.stone_trim)

	# Alcove perimeter walls enclosing Chocolate Frog chest on the West side (-216, -1218).
	_add_ue_box(sec, "SouthAlcoveWallW", -480, -434, -1344, -1040, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "SouthAlcoveWallSW", -480, -128, -1360, -1280, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "SouthAlcoveWallSE", 128, 352, -1360, -1280, -512, -160, mats.stone_wall)
	_add_ue_box(sec, "SouthAlcoveWallE", 288, 352, -1344, -1040, -512, -160, mats.stone_wall)


## ---------------------------------------------------------------------------
## SECTION 5: East Lumos Ledge & Save Book #2
## UE bounds: X [1344..1856], Y [-1056..-192], Z [-512..-352]
## ---------------------------------------------------------------------------
static func _build_section5_east_lumos_and_save2(parent: Node3D, mats: Dictionary) -> void:
	var sec := Node3D.new()
	sec.name = "Section5_EastLumos_Save2"
	parent.add_child(sec)

	# Entry passage through RonGate (X [1312..1408], Y [-384..-256], Z = -512).
	_add_ue_box(sec, "RonGatePassFloor", 1312, 1408, -384, -256, -576, -512, mats.grass)
	# East Antechamber floor (X [1408..1664], Y [-704..-192], Z = -512).
	_add_ue_box(sec, "EastAntechamberFloor", 1408, 1664, -704, -192, -576, -512, mats.grass)
	# Gargoyle #2 East niche plinth (X [1664..1792], Y [-384..-256], Z = -448).
	_add_ue_box(sec, "Gargoyle2NicheFloor", 1664, 1696, -384, -256, -576, -512, mats.grass)
	_add_ue_box(sec, "Gargoyle2Plinth", 1696, 1792, -384, -256, -576, -448, mats.stone_trim)

	# Elevated Save Book #2 Platform (X [1408..1664], Y [-1056..-704], Z = -352 -> height +3.36 m!).
	# Reached via LumosLedge (Z = -448 -> +1.34 m) materialized by Gargoyle #2!
	_add_ue_box(sec, "Save2Platform", 1408, 1664, -1056, -704, -512, -352, mats.slate)
	_add_ue_box(sec, "Save2PlatformTrim", 1408, 1664, -720, -704, -360, -350, mats.stone_trim, false)

	# Walls enclosing Section 5.
	_add_ue_box(sec, "Sec5_NorthWall", 1344, 1728, -192, -128, -512, -112, mats.stone_wall)
	_add_ue_box(sec, "Sec5_EastWall_N", 1664, 1728, -256, -128, -512, -112, mats.stone_wall)
	_add_ue_box(sec, "Sec5_EastWall_AlcoveBack", 1792, 1856, -448, -192, -512, -112, mats.stone_wall)
	_add_ue_box(sec, "Sec5_EastWall_S", 1664, 1728, -1056, -384, -512, -112, mats.stone_wall)
	_add_ue_box(sec, "Sec5_WestWall_S", 1344, 1408, -1056, -384, -512, -112, mats.stone_wall)
	# Framing pillars at entry to Jump Arena (Y = -960).
	_add_ue_box(sec, "ArenaEntryPillarW", 1408, 1440, -960, -928, -352, -112, mats.pillar_stone)
	_add_ue_box(sec, "ArenaEntryPillarE", 1632, 1664, -960, -928, -352, -112, mats.pillar_stone)


## ---------------------------------------------------------------------------
## SECTION 6: Circular Jump & Flipendo Block Arena
## UE bounds: X [960..2368], Y [-2112..-960], Z [-512..-352]
## ---------------------------------------------------------------------------
static func _build_section6_jump_arena(parent: Node3D, mats: Dictionary) -> void:
	var sec := Node3D.new()
	sec.name = "Section6_JumpArena"
	parent.add_child(sec)

	# Sunken arena pit floor (X [960..2112], Y [-2112..-960], Z = -512).
	_add_ue_box(sec, "ArenaPitFloor", 960, 2112, -2112, -960, -576, -512, mats.slate_dark)
	# Center mossy inner square around the Flipendo push-block (X [1216..1856], Y [-1856..-1216]).
	_add_ue_box(sec, "ArenaCenterGrass", 1216, 1856, -1856, -1216, -514, -509, mats.grass, false)

	# Raised Perimeter Jumping Ledges (all at exact UE Z = -352 -> Y = +3.36 m!):
	# 1. North Entry Ledge (connects from Save2Platform): X [1408..1664], Y [-1056..-960]
	_add_ue_box(sec, "Ledge_North", 1408, 1664, -1080, -960, -512, -352, mats.slate)
	# 2. North-West Ledge: X [1038..1287], Y [-1287..-1038] (gap ~2.5m from North Ledge)
	_add_ue_box(sec, "Ledge_NW", 1038, 1287, -1287, -1038, -512, -352, mats.slate)
	# 3. West Ledge: X [960..1088], Y [-1664..-1408]
	_add_ue_box(sec, "Ledge_West", 960, 1088, -1664, -1408, -512, -352, mats.slate)
	# 4. South-West Ledge: X [1038..1287], Y [-2034..-1785]
	_add_ue_box(sec, "Ledge_SW", 1038, 1287, -2034, -1785, -512, -352, mats.slate)
	# 5. South Ledge (Chocolate Frog): X [1408..1664], Y [-2112..-1984]
	_add_ue_box(sec, "Ledge_South", 1408, 1664, -2112, -1984, -512, -352, mats.slate)
	# 6. East Exit Ledge (target of Flipendo push-block!): X [2016..2368], Y [-1664..-1408]
	_add_ue_box(sec, "Ledge_EastExit", 2016, 2368, -1664, -1408, -512, -352, mats.slate)
	_add_ue_box(sec, "Ledge_EastTrim", 2016, 2036, -1664, -1408, -360, -350, mats.stone_trim, false)

	# Low curb trim plinths along pit wall edges (Z = -480) for rich architectural layering.
	_add_ue_box(sec, "Curb_West", 1088, 1136, -1664, -1408, -512, -484, mats.stone_trim)
	_add_ue_box(sec, "Curb_South", 1408, 1664, -1984, -1936, -512, -484, mats.stone_trim)

	# High castle stone walls enclosing the Jump Arena.
	_add_ue_box(sec, "ArenaWall_N_W", 896, 1408, -960, -896, -512, -80, mats.stone_wall)
	_add_ue_box(sec, "ArenaWall_N_E", 1664, 2176, -960, -896, -512, -80, mats.stone_wall)
	_add_ue_box(sec, "ArenaWall_W", 896, 960, -2176, -896, -512, -80, mats.stone_wall)
	_add_ue_box(sec, "ArenaWall_S", 896, 2176, -2176, -2112, -512, -80, mats.stone_wall)
	_add_ue_box(sec, "ArenaWall_E_N", 2112, 2176, -1408, -896, -512, -80, mats.stone_wall)
	_add_ue_box(sec, "ArenaWall_E_S", 2112, 2176, -2176, -1664, -512, -80, mats.stone_wall)
	# Archway pillars framing the East Exit Ledge into Section 7.
	_add_ue_box(sec, "EastExitPillarN", 2112, 2144, -1440, -1408, -352, -110, mats.pillar_stone)
	_add_ue_box(sec, "EastExitPillarS", 2112, 2144, -1664, -1632, -352, -110, mats.pillar_stone)
	_add_ue_box(sec, "EastExitWallN", 2112, 2368, -1408, -1344, -512, -80, mats.stone_wall)
	_add_ue_box(sec, "EastExitWallS", 2112, 2368, -1728, -1664, -512, -80, mats.stone_wall)


## ---------------------------------------------------------------------------
## SECTION 7: East Corridor, Gargoyle #3, Lumos Illusion Wall & Rising Staircase
## UE bounds: X [2112..2880], Y [-2912..-1408], Z [-512..-256]
## ---------------------------------------------------------------------------
static func _build_section7_east_corridor_and_stairwell(parent: Node3D, mats: Dictionary) -> void:
	var sec := Node3D.new()
	sec.name = "Section7_EastCorridor_Stairs"
	parent.add_child(sec)

	# Drop-down landing East of EastExitLedge (X [2368..2880], Y [-1664..-1408], Z = -512).
	_add_ue_box(sec, "EastDropLanding", 2368, 2880, -1664, -1408, -576, -512, mats.grass)
	# North-South mossy corridor down to LumosDoor01 (X [2624..2880], Y [-2256..-1664], Z = -512).
	_add_ue_box(sec, "EastCorridorNorth", 2624, 2880, -2256, -1664, -576, -512, mats.grass)
	# Gargoyle #3 West niche plinth (X [2496..2592], Y [-1856..-1728], Z = -448).
	_add_ue_box(sec, "Gargoyle3Floor", 2592, 2624, -1856, -1728, -576, -512, mats.grass)
	_add_ue_box(sec, "Gargoyle3Plinth", 2496, 2592, -1856, -1728, -576, -448, mats.stone_trim)

	# South corridor past LumosDoor01 to Flipendo Stair Button (X [2624..2880], Y [-2816..-2256], Z = -512).
	_add_ue_box(sec, "EastCorridorSouth", 2624, 2880, -2816, -2256, -576, -512, mats.slate)
	# Stairwell floor under the rising stairs (X [2112..2624], Y [-2816..-2560], Z = -512).
	_add_ue_box(sec, "StairwellPitFloor", 2112, 2624, -2816, -2560, -576, -512, mats.slate_dark)
	# Button alcove shelf on South wall (X [2720..2784], Y [-2912..-2816], Z = -432).
	_add_ue_box(sec, "ButtonAlcovePlinth", 2704, 2800, -2912, -2816, -512, -432, mats.stone_trim)

	# Walls enclosing Section 7.
	_add_ue_box(sec, "Sec7_NorthWall", 2368, 2944, -1408, -1344, -512, -120, mats.stone_wall)
	_add_ue_box(sec, "Sec7_EastWall", 2880, 2944, -2880, -1344, -512, -120, mats.stone_wall)
	_add_ue_box(sec, "Sec7_SouthWall", 2112, 2944, -2944, -2816, -512, -120, mats.stone_wall)
	_add_ue_box(sec, "Sec7_WestWall_Upper", 2560, 2624, -1728, -1664, -512, -120, mats.stone_wall)
	_add_ue_box(sec, "Sec7_WestWall_GargBack", 2432, 2496, -1920, -1664, -512, -120, mats.stone_wall)
	_add_ue_box(sec, "Sec7_WestWall_Mid", 2560, 2624, -2560, -1856, -512, -120, mats.stone_wall)
	_add_ue_box(sec, "Sec7_StairWallN", 2112, 2624, -2560, -2496, -512, -64, mats.stone_wall)

	# Partition wall framing LumosDoor01 at Y = -2256 (door opening X [2688..2816]).
	_add_ue_box(sec, "LumosDoor2FrameW", 2624, 2688, -2288, -2224, -512, -240, mats.pillar_stone)
	_add_ue_box(sec, "LumosDoor2FrameE", 2816, 2880, -2288, -2224, -512, -240, mats.pillar_stone)
	_add_ue_box(sec, "LumosDoor2Lintel", 2624, 2880, -2288, -2224, -344, -240, mats.stone_trim)


## ---------------------------------------------------------------------------
## SECTION 8: Upper Courtyard, Secret Area #2, Bronze Wizard Card & Exit
## UE bounds: X [-128..2112], Y [-3712..-2496], Z = -256 (+5.38 m!)
## ---------------------------------------------------------------------------
static func _build_section8_upper_courtyard_and_exit(parent: Node3D, mats: Dictionary, refs: Dictionary) -> void:
	var sec := Node3D.new()
	sec.name = "Section8_UpperCourtyard_Exit"
	parent.add_child(sec)

	# Upper Hall at top of Rising Staircase (X [1344..2112], Y [-2816..-2560], Z = -256).
	_add_ue_box(sec, "UpperHallFloor", 1344, 2112, -2816, -2560, -512, -256, mats.slate)
	_add_ue_box(sec, "UpperHallWallN", 1344, 2112, -2560, -2496, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "UpperHallWallS_E", 1600, 2112, -2880, -2816, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "UpperHallWallS_W", 1344, 1472, -2880, -2816, -256, 32, mats.stone_wall)

	# Secret Area #2 South Branch (X [1408..1664], Y [-3456..-2816], Z = -256).
	_add_ue_box(sec, "Secret2Floor", 1408, 1664, -3456, -2816, -512, -256, mats.slate_dark)
	_add_ue_box(sec, "Secret2WallE", 1664, 1728, -3520, -2816, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "Secret2WallW", 1344, 1408, -3520, -2816, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "Secret2WallS", 1344, 1728, -3520, -3456, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "Secret2Lintel", 1408, 1664, -2964, -2932, -88, 32, mats.stone_trim)

	# Gate1 archway framing (X = 1344, Y [-2752..-2624]).
	_add_ue_box(sec, "Gate1WallN", 1280, 1344, -2624, -2496, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "Gate1WallS", 1280, 1344, -2880, -2752, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "Gate1Lintel", 1280, 1344, -2752, -2624, -88, 32, mats.stone_trim)

	# Wizard Card Courtyard (X [512..1344], Y [-3136..-2496], Z = -256).
	_add_ue_box(sec, "CardCourtyardFloor", 512, 1344, -3136, -2496, -512, -256, mats.slate)
	# Center subtle dais around Bronze Wizard Card Hesper Starkey (769, -2818).
	_add_ue_box(sec, "CardDais", 704, 832, -2880, -2752, -256, -240, mats.stone_trim)

	# North & South Dragonhead water basins in the Wizard Card Courtyard!
	for side_name in ["North", "South"]:
		var is_north: bool = side_name == "North"
		var by0 := -2656.0 if is_north else -3136.0
		var by1 := -2496.0 if is_north else -2976.0
		_add_ue_box(sec, "CardBasinRimW_" + side_name, 640, 672, by0, by1, -256, -224, mats.stone_trim)
		_add_ue_box(sec, "CardBasinRimE_" + side_name, 864, 896, by0, by1, -256, -224, mats.stone_trim)
		var front_y0 := -2688.0 if is_north else -2976.0
		var front_y1 := -2656.0 if is_north else -2944.0
		_add_ue_box(sec, "CardBasinRimF_" + side_name, 640, 896, front_y0, front_y1, -256, -224, mats.stone_trim)
		var pool := _add_ue_box(sec, "CardBasinWater_" + side_name, 672, 864, by0, by1, -256, -236, mats.water, false)
		refs.water_surfaces.append(pool)
		var dh_y := -2546.0 if is_north else -3087.0
		var dh_yaw := PI if is_north else 0.0
		refs.scenery.add("Spout", ue(768, dh_y, -146), dh_yaw)

	# Two Suit-of-Armor Knights standing guard on stone plinths!
	_add_ue_box(sec, "KnightPlinthW", 512, 576, -2720, -2656, -256, -224, mats.pillar_stone)
	refs.scenery.add("Guard", ue(544, -2687, -224), 0.4)
	_add_ue_box(sec, "KnightPlinthE", 960, 1024, -2976, -2912, -256, -224, mats.pillar_stone)
	refs.scenery.add("Guard", ue(994, -2946, -224), PI + 0.3)

	# Wizard Card Courtyard walls.
	refs.scenery.flush(sec)
	_add_ue_box(sec, "CardYardWallN", 512, 1280, -2496, -2432, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "CardYardWallS", 512, 1280, -3200, -3136, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "CardYardWallW_N", 448, 512, -2816, -2432, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "CardYardWallW_S", 448, 512, -3200, -3072, -256, 32, mats.stone_wall)

	# West Connector & Gate2 archway (X [128..512], Y [-3072..-2816], Z = -256).
	_add_ue_box(sec, "WestGate2Floor", 128, 512, -3072, -2816, -512, -256, mats.slate)
	_add_ue_box(sec, "WestGate2WallN", 128, 512, -2816, -2752, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "WestGate2WallS", 128, 512, -3136, -3072, -256, 32, mats.stone_wall)
	_add_ue_box(sec, "Gate2Lintel", 160, 224, -3072, -2816, -88, 32, mats.stone_trim)

	# Exit Courtyard (X [-128..128], Y [-3648..-2624], Z = -256).
	_add_ue_box(sec, "ExitCourtyardFloor", -128, 128, -3648, -2624, -512, -256, mats.slate)
	_add_ue_box(sec, "ExitCourtyardWallW", -192, -128, -3712, -2560, -256, 64, mats.stone_wall)
	_add_ue_box(sec, "ExitCourtyardWallE_N", 128, 192, -2816, -2560, -256, 64, mats.stone_wall)
	_add_ue_box(sec, "ExitCourtyardWallE_S", 128, 192, -3712, -3072, -256, 64, mats.stone_wall)
	_add_ue_box(sec, "ExitCourtyardWallS", -192, 192, -3712, -3648, -256, 64, mats.stone_wall)
	# Grand Hogwarts Exit Archway on North end of Exit Courtyard (X [-128..128], Y = -2624).
	_add_ue_box(sec, "ExitArchPillarW", -128, -64, -2688, -2608, -256, 64, mats.pillar_stone)
	_add_ue_box(sec, "ExitArchPillarE", 64, 128, -2688, -2608, -256, 64, mats.pillar_stone)
	_add_ue_box(sec, "ExitArchLintel", -128, 128, -2688, -2608, -64, 64, mats.stone_trim)


static func _build_distant_hogwarts_silhouettes(parent: Node3D, mats: Dictionary, scenery: RefCounted) -> void:
	var bg := Node3D.new()
	bg.name = "DistantCastleTowers"
	parent.add_child(bg)
	var tower_specs := [
		[Vector3(-42.0, 12.0, -96.0), 5.5, 34.0],
		[Vector3(-12.0, 14.0, -104.0), 7.0, 42.0],
		[Vector3(16.0, 11.0, -94.0), 5.0, 32.0],
		[Vector3(56.0, 10.0, -76.0), 6.0, 30.0],
		[Vector3(-54.0, 10.0, 48.0), 6.5, 30.0],
		[Vector3(48.0, 12.0, 32.0), 5.5, 34.0],
	]
	for i in range(tower_specs.size()):
		var spec: Array = tower_specs[i]
		var tower := MeshInstance3D.new()
		tower.name = "CastleTower_%d" % i
		var cyl := CylinderMesh.new()
		cyl.top_radius = float(spec[1]) * 0.88
		cyl.bottom_radius = float(spec[1])
		cyl.height = float(spec[2])
		tower.mesh = cyl
		tower.position = spec[0]
		tower.material_override = mats.slate_dark
		bg.add_child(tower)

		var size := float(spec[1])*.75
		scenery.add("Turret", tower.position + Vector3.UP*float(spec[2])*.5, 0., Vector3.ONE*size)
	scenery.flush(bg)


static func _build_torches(parent: Node3D, mats: Dictionary, refs: Dictionary) -> void:
	var torch_root := Node3D.new()
	torch_root.name = "WallTorches"
	parent.add_child(torch_root)

	# Exact measured torch clusters across all 8 sections of Adv1Willow.unr!
	var torch_ue_positions := [
		Vector3(-448, 1257, -360),
		Vector3(-191, 1258, -360),
		Vector3(-319, 1899, -418),
		Vector3(-558, 1685, -412),
		Vector3(-842, 1332, -360),
		Vector3(-1914, 932, -360),
		Vector3(-1157, 951, -360),
		Vector3(-1088, 644, -360),
		Vector3(-1259, 223, -318),
		Vector3(-1259, -227, -286),
		Vector3(-109, -1555, -384),
		Vector3(109, -1556, -384),
		Vector3(1259, -192, -372),
		Vector3(1259, -447, -372),
		Vector3(1429, -809, -200),
		Vector3(1644, -816, -200),
		Vector3(980, -1536, -172),
		Vector3(1144, -1144, -172),
		Vector3(1145, -1930, -172),
		Vector3(1536, -2091, -172),
		Vector3(1934, -1152, -172),
		Vector3(1944, -1914, -172),
		Vector3(2301, -1641, -172),
		Vector3(2303, -1429, -172),
		Vector3(2646, -2016, -388),
		Vector3(2860, -1790, -388),
		Vector3(2645, -2432, -388),
		Vector3(2859, -2688, -388),
		Vector3(1429, -3207, -126),
		Vector3(1644, -3210, -126),
		Vector3(769, -2516, -40),
		Vector3(778, -3116, -50),
	]

	for i in range(torch_ue_positions.size()):
		var p: Vector3 = torch_ue_positions[i]
		var holder := Node3D.new()
		holder.name = "Torch_%02d" % i
		holder.position = ue(p.x, p.y, p.z)
		torch_root.add_child(holder)

		var sconce := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.04
		cyl.height = 0.65
		sconce.mesh = cyl
		sconce.material_override = mats.iron
		holder.add_child(sconce)

		var flame := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.14
		sp.height = 0.34
		flame.mesh = sp
		flame.position = Vector3(0.0, 0.42, 0.0)
		flame.material_override = mats.flame
		holder.add_child(flame)

		# Place warm OmniLight3D on every other torch to keep lighting vibrant & performant.
		var lamp: OmniLight3D = null
		if i % 2 == 0:
			lamp = OmniLight3D.new()
			lamp.position = Vector3(0.0, 0.55, 0.0)
			lamp.light_color = Color(1.0, 0.62, 0.25)
			lamp.light_energy = 2.6
			lamp.omni_range = 10.5
			holder.add_child(lamp)
		refs.torches.append({"flame": flame, "light": lamp, "phase": float(i) * 0.87})


static func _build_atmosphere_particles(parent: Node3D, mats: Dictionary, refs: Dictionary) -> void:
	var fx := Node3D.new()
	fx.name = "AtmosphereEffects"
	parent.add_child(fx)

	# Glowing floating Willow Wisps across the courtyard & corridors.
	var wisp_centers := [
		ue(420, 480, -400), ue(-180, 680, -380), ue(-650, 260, -410),
		ue(520, -420, -390), ue(-1760, 1480, -390), ue(1536, -1536, -340),
		ue(2740, -1960, -380), ue(768, -2818, -160),
	]
	for i in range(wisp_centers.size()):
		var orb := MeshInstance3D.new()
		orb.name = "WillowWisp_%d" % i
		var sp := SphereMesh.new()
		sp.radius = 0.11
		sp.height = 0.22
		orb.mesh = sp
		orb.position = wisp_centers[i]
		orb.material_override = mats.wisp
		fx.add_child(orb)
		refs.wisps.append({"node": orb, "origin": wisp_centers[i], "phase": float(i) * 1.13})

	# Subtle animated rain streaks above the courtyard.
	var rain_box := BoxMesh.new()
	rain_box.size = Vector3(0.014, .69, 0.014)
	for i in range(28):
		var drop := MeshInstance3D.new()
		drop.mesh = rain_box
		drop.material_override = mats.rain
		var angle := float(i) * 2.39996
		var rad := 3.5 + fmod(float(i) * 3.7, 22.0)
		var base_pos := ue(200, 0, -512) + Vector3(cos(angle) * rad, 3.0 + fmod(float(i) * 1.9, 12.0), sin(angle) * rad)
		drop.position = base_pos
		fx.add_child(drop)
		refs.rain_drops.append({"node": drop, "x": base_pos.x, "z": base_pos.z, "y_max": 16.0})


static func _add_ue_box(
	parent: Node3D,
	node_name: String,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	z0: float,
	z1: float,
	mat: Material,
	add_collision: bool = true
) -> Node3D:
	var center := ue((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var size := ue_size(x1 - x0, y1 - y0, z1 - z0)
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat

	if not add_collision:
		mesh_inst.name = node_name
		mesh_inst.position = center
		parent.add_child(mesh_inst)
		return mesh_inst

	var body := StaticBody3D.new()
	body.name = node_name
	body.position = center
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.add_child(mesh_inst)
	parent.add_child(body)
	return body

# These movers were also baked into the private stage in their closed
# positions. Keep the adjacent floors, lintels and sides of the doorway.
static func _baked_mover(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var lo := a.min(b).min(c)
	var hi := a.max(b).max(c)
	if hi.y < 0.001:
		return false
	if lo.x >= -1024.1 and hi.x <= -767.9 and lo.z >= 1535.9 and hi.z <= 1568.1:
		return hi.y > lo.y and hi.y <= 256.1
	if lo.x >= 2687.9 and hi.x <= 2816.1 and lo.z >= -2272.1 and hi.z <= -2239.9:
		return hi.y > lo.y and hi.y <= 168.1
	return lo.x >= 1407.9 and hi.x <= 1664.1 and lo.z >= -704.1 and hi.z <= -639.9 and hi.y <= 64.1


## The PC map contains its own floor slopes, wall openings, stairs and ledges.
## Collide against those same triangles, excluding the film set across the map.
## Moving puzzle pieces and triggers are siblings of the static environment.
static func use_playable_stage(environment: Node3D, yard: Node3D) -> void:
	var faces := PackedVector3Array()
	for part in yard.get_children():
		if not part is MeshInstance3D:
			continue
		var material := part.mesh.surface_get_material(0) as ShaderMaterial
		if material.get_shader_parameter("masked"):
			continue
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = (yard.transform * part.transform) * arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		for i in range(0, vertices.size(), 3):
			if vertices[i].x > 5000.0 * UE_SCALE:
				continue
			if _baked_mover(vertices[i] / UE_SCALE, vertices[i+1] / UE_SCALE, vertices[i+2] / UE_SCALE):
				continue
			for j in range(i, i + 3):
				indices.push_back(j)
				faces.push_back(vertices[j])
		if indices.is_empty():
			part.hide()
		elif indices.size() != vertices.size():
			arrays[Mesh.ARRAY_INDEX] = indices
			var playable := ArrayMesh.new()
			playable.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			playable.surface_set_material(0, material)
			part.mesh = playable
	if faces.is_empty():
		return
	for proxy in environment.find_children("*", "StaticBody3D", true, false):
		proxy.collision_layer = 0
		proxy.collision_mask = 0
	var terrain := StaticBody3D.new()
	terrain.name = "PlayableMap"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	terrain.add_child(collision)
	environment.add_child(terrain)
