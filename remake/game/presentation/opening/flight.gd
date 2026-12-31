extends "director.gd"

var jet: Node3D
var terrain: Node3D
var grounds: Node3D
var willow: Node3D
var stage: int


func setup(world: Node3D, lens: Camera3D) -> bool:
	if not install(
		world,
		lens,
		["Ford", "Harry", "Ron", "Boeing747", "FlyingFordCutScene", "Adv1Willow", "Willow"]
	):
		return false
	car = saloon(self)
	jet = art.place(self, "Boeing747", Vector3.ZERO, -136, 4.)
	terrain = art.place(self, "FlyingFordCutScene", Vector3.ZERO)
	grounds = art.place(self, "Adv1Willow", Vector3.ZERO)
	willow = art.place(grounds, "Willow", pc(11728, 49, -512), 0, 6.9)
	camera.far = 1600.
	return true


func begin() -> void:
	stage = cue if voiced else [0, 5, 10][cue]
	jet.visible = stage == 4
	grounds.visible = stage == 10
	terrain.visible = stage != 4 and not grounds.visible
	lighting.sky.sky_material.set_shader_parameter("airborne", stage == 4)
	if stage == 4:
		LocalAudio.effect("anglia_jet_fly-by")
	elif stage == 6:
		LocalAudio.effect("thunder1")
	elif stage == 7:
		LocalAudio.set_ambience("anglia_stalled_loop")
		LocalAudio.effect("anglia_stalling")
	elif stage == 10:
		LocalAudio.effect("anglia_incoming")


func frame(u: float, t: float):
	var harry := car.get_node("Harry") as Node3D
	var ron := car.get_node("Ron") as Node3D
	var brace := smoothstep(.2, .61, u) if stage in [3, 10] else 0.
	harry.rotation.y = -.44 * sin(u * PI) if stage in [1, 2, 8] else 0.
	harry.rotation.x = .095 * brace
	ron.rotation.y = .43 * sin(u * PI) if stage in [1, 2, 8] else 0.
	ron.rotation.x = .07 * sin(PI * u) if stage == 7 else -.04 * brace
	art.pose(car, "flyingeratic" if stage >= 7 else "flying", clock, true)
	lighting.tonemap_exposure = .95
	lighting.ambient_light_energy = .63
	lighting.fog_density = .0041
	var wobble := .11 if stage >= 7 else .04
	car.rotation = Vector3(.018 * sin(clock * 2.), .045 * cos(clock), wobble * sin(clock * 2.5))
	# Move the aerial scenery past the car along the PC route.
	var route := pc(-19082, 27327, -1858).bezier_interpolate(
		pc(-17956, 23582, -819), pc(-17175, 20814, -659), pc(-16430, 17420, -426), u
	)
	if stage > 0:
		route = pc(-15046, 12780, -661).bezier_interpolate(
			pc(-9237, 5965, 254),
			pc(-8083, -4632, -931),
			pc(4131, -14450, -661),
			(stage - 1 + u) / 9.
		)
	terrain.position = -route
	car.position = Vector3(0, .11 * sin(clock * 1.4), 0)
	match stage:
		0:
			shot(Vector3(-7. + t * 10., 8.6 - 4.1 * t, 11. - t * 5.), car.position, 39)
		1, 2, 3, 7, 8, 9:
			if stage == 3:
				lighting.fog_density = .002 + t * .053
			var side := 1 if stage in [2, 8] else -1
			# Track the bonnet through turbulence without rolling the horizon.
			var cabin := car.transform
			shot(
				cabin * Vector3(side * (.48 - .24 * t), .692, 3.54),
				cabin * Vector3(.0, .545, .09),
				19
			)
		4:
			jet.position = Vector3(32 - 65 * u, 8 + u * 2, 48 - 46 * u)
			car.rotation.z -= .67 * sin(PI * u)
			shot(Vector3(-4.5, .55, -7.35), Vector3(0, 2.35, 0), 57)
		5, 6:
			if stage == 6:
				lighting.tonemap_exposure += 2.8 * exp(-abs(u - .24) * 44)
			shot(Vector3(4. - t * 2, 3.8, -7.), Vector3(0, -.8, 1), 42)
		10:
			art.pose(willow, "holdcar", clock, true)
			car.position = pc(12517, 2144, 1067).bezier_interpolate(
				pc(12100, 1500, 850), pc(11806, 827, 439), pc(11655, 25, -63), u
			)
			face(car, willow.position)
			car.rotation.x = .36 + t * .14
			car.rotation.z += .42 * t
			shot(
				car.position + pc(202, 277, 232 + 177 * (1. - t)),
				car.position.lerp(willow.position + Vector3.UP * 8., .095),
				53
			)
			fade.color = Color(.87, .93, 1., smoothstep(.86, .99, u))
