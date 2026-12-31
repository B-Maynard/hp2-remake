extends Node3D

var art := preload("library.gd").new()
var camera: Camera3D
var player: CutscenePlayer
var lighting: Environment
var clock := 0.0
var cue := -1
var voiced := false
var car: Node3D
var fade: ColorRect


func install(world: Node3D, lens: Camera3D, required: Array) -> bool:
	if not art.prepare(required):
		queue_free()
		return false
	name = "Opening"
	world.add_child(self)
	camera = lens
	player = world.get_node("CutscenePlayer")
	lighting = Environment.new()
	lighting.background_mode = Environment.BG_SKY
	lighting.sky = Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("night.gdshader")
	lighting.sky.sky_material = sky_material
	lighting.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lighting.ambient_light_color = Color("b2c8ff")
	lighting.ambient_light_energy = 0.32
	lighting.tonemap_mode = Environment.TONE_MAPPER_ACES
	lighting.tonemap_white = 5.0
	lighting.tonemap_exposure = 0.81
	lighting.fog_enabled = true
	lighting.fog_sky_affect = 0.012
	lighting.fog_density = 0.007
	lighting.fog_light_color = Color("505e81")
	camera.environment = lighting
	var key: DirectionalLight3D = world.get_node("DirectionalLight3D")
	key.light_energy = 0.47
	key.light_color = Color("c7d9fc")
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 35
	key.shadow_bias = 0.025
	key.shadow_normal_bias = 0.55
	var rim := DirectionalLight3D.new()
	add_child(rim)
	rim.rotation_degrees = Vector3(-28, 158, 0)
	rim.light_color = Color("abcfff")
	rim.light_energy = 0.52
	# Render below the HUD so fades leave subtitles and accessibility settings alone.
	fade = ColorRect.new()
	add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.color = Color.TRANSPARENT
	player.sequence_finished.connect(func(_skipped): fade.hide())
	player.beat_changed.connect(_beat)
	return true


func _beat(_speaker: String, _text: String) -> void:
	if player.active:
		voiced = player.beats[player.beat_index].has("voice")
		cue = player.beat_index
		art.dialogue(player.beats[cue])
		begin()
		_process(0.0)


func _process(delta: float) -> void:
	if not player.active or cue < 0:
		return
	clock += delta
	var beat: Dictionary = player.beats[cue]
	var u := clampf(player.beat_elapsed / float(beat.duration), 0, 1)
	var opacity := 0.0
	if cue == 0:
		opacity = 1.0 - smoothstep(0.0, 0.42, player.beat_elapsed)
	if cue == player.beats.size() - 1:
		opacity = 1.0 - smoothstep(0.0, 0.33, float(beat.duration) - player.beat_elapsed)
	fade.color = Color(0, 0, 0, opacity)
	art.idle(clock)
	frame(u, smoothstep(0, 1, u))
	art.animate(clock, player.beat_elapsed)


func begin() -> void:
	pass


func frame(_progress: float, _ease: float) -> void:
	pass


func shot(eye: Vector3, focus: Vector3, angle := 40.0) -> void:
	# Keep the original lens inside the unobscured frame. At narrow aspect
	# ratios preserve the horizontal extent of the two-shots as well.
	var viewport := camera.get_viewport().get_visible_rect().size
	var bars := 156.0 if SessionManager.settings.get("cinematic_black_bars", true) else 0.0
	var height := maxf(1.0, viewport.y - bars)
	var framing := maxf(viewport.y / height, (16.0 / 9.0) * viewport.y / viewport.x)
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(angle) * 0.5) * framing))
	camera.look_at_from_position(eye, focus)


func light(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	parent.add_child(lamp)
	lamp.position = pos
	lamp.light_color = color
	lamp.light_energy = energy * 0.42
	lamp.omni_range = reach
	return lamp


func saloon(parent: Node3D, rescue := false) -> Node3D:
	var ford := art.place(parent, "Ford", Vector3.ZERO)
	art.place(ford, "Ron", Vector3(-0.385, -0.625, .086), 0, 0.828, true)
	art.place(ford, "Harry", Vector3(0.385, -0.625, .086), 0, 0.828, true)
	if rescue:
		art.place(ford, "Fred", Vector3(0.334, -0.638, -0.652), 10, 0.767, true)
		art.place(ford, "George", Vector3(-0.334, -0.638, -0.652), -13, 0.767, true)
	light(ford, Vector3(0, 0.56, 0.72), Color("ffdfae"), 1.26, 1.7)
	for sign_x in [-1, 1]:
		var beam := SpotLight3D.new()
		ford.add_child(beam)
		beam.position = Vector3(0.81 * sign_x, 0.11, 2.74)
		beam.rotation_degrees = Vector3(-9, 180, 0)
		beam.spot_range = 11
		beam.spot_angle = 21
		beam.light_color = Color("ffe4b4")
		beam.light_energy = 5
	return ford


# UE world X is forward, Y is right and Z is up.
func pc(x: float, y: float, z: float) -> Vector3:
	return .021 * Vector3(y, z, x)


func face(actor: Node3D, point: Vector3):
	var d := point - actor.position
	actor.rotation.y = atan2(d.x, d.z)


func marker(actor: Node3D, x: float, y: float, z: float):
	actor.position = pc(x, y, z)
