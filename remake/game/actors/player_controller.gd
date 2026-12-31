class_name PlayerController
extends CharacterBody3D

## Prototype player rig driven by `remake-core` movement feel (coyote time + jump buffer),
## smooth spring-arm camera with obstruction easing + recenter, and spell targeting preview.

signal target_preview_updated(preview: Dictionary)
signal cast_resolved(resolution: Dictionary)

@export var controls_enabled: bool = true
@export var camera_distance: float = 5.4
@export var camera_height: float = 1.65
@export var step_height := 0.0
@export var auto_climb_enabled: bool = true
@export var auto_context_spell: bool = true

var camera_yaw: float = 0.0
var camera_pitch: float = -0.22
var current_preview: Dictionary = {"target_id": null, "state": "none", "label": ""}
var lumos_remaining: float = 0.0

var _camera_pivot: Node3D = null
var _spring_arm: SpringArm3D = null
var _camera: Camera3D = null
var _wand_tip: Node3D = null
var _lumos_light: OmniLight3D = null
var _lumos_orb: MeshInstance3D = null
var _recenter_active: bool = false
var _last_highlighted_id: String = ""
var _climb_cooldown: float = 0.0


var pc_animation: RefCounted
var action := ""
var action_time := 0.
var cast_time := 0.


func _ready() -> void:
	var local := preload("res://presentation/opening/archive.gd").new(HarryModel.folder)
	if HarryModel.share(local, HarryModel.selected):
		pc_animation = local
		HarryModel.attach(pc_animation, $VisualRoot/Harry, false)
		_animate_pc(0.)
	else:
		# A media-free developer checkout can exercise movement without
		# silently substituting the retired static character.
		var marker := MeshInstance3D.new()
		marker.name = "ControllerBounds"
		marker.mesh = $CollisionShape3D.shape.get_debug_mesh()
		marker.position = $CollisionShape3D.position
		$VisualRoot/Harry.add_child(marker)
	_camera_pivot = get_node_or_null("CameraPivot")
	_spring_arm = get_node_or_null("CameraPivot/SpringArm3D")
	_camera = get_node_or_null("CameraPivot/SpringArm3D/Camera3D")
	_wand_tip = get_node_or_null("VisualRoot/WandTip")
	if _wand_tip != null:
		_lumos_light = OmniLight3D.new()
		_lumos_light.name = "LumosLight"
		_lumos_light.light_color = Color(1.0, 0.96, 0.80)
		_lumos_light.light_energy = 0.85
		_lumos_light.position.z = -0.38
		_lumos_light.omni_range = 10.5
		_lumos_light.visible = false
		_wand_tip.add_child(_lumos_light)

		_lumos_orb = MeshInstance3D.new()
		_lumos_orb.name = "LumosOrb"
		var orb := SphereMesh.new()
		orb.radius = 0.09
		orb.height = 0.18
		_lumos_orb.mesh = orb
		_lumos_orb.material_override = MaterialFactory.make_solid(
			Color(1.0, 0.98, 0.86), 0.1, 0.0, Color(1.0, 0.96, 0.78), 4.0
		)
		_lumos_orb.visible = false
		_wand_tip.add_child(_lumos_orb)
	if _spring_arm != null:
		_spring_arm.spring_length = camera_distance
		_spring_arm.add_excluded_object(get_rid())
		# The first draw can precede the spring arm's first physics update.
		if _camera != null:
			_camera.position.z = camera_distance
	camera_yaw = rotation.y
	_sync_camera_transform()


func _animate_pc(delta: float) -> void:
	var speed := Vector2(velocity.x,velocity.z).length()
	var clip := "idle"
	if cast_time > 0:
		clip = "cast"
	elif not is_on_floor() and absf(velocity.y) > .5:
		clip = "jump" if velocity.y > 0 else "fall"
	elif speed > .12:
		clip = "run" if speed > 3. else "walk"
	var actor := $VisualRoot/Harry
	if clip != action:
		for material: ShaderMaterial in pc_animation.motion[actor][1]:
			material.set_shader_parameter("previous", material.get_shader_parameter("frame"))
		action_time = 0.
		action = clip
	action_time += delta
	cast_time = maxf(0.,cast_time-delta)
	var cycle := clip in ["idle","run","walk","fall"]
	var phase := action_time
	if clip == "cast":
		phase = action_time / .69
	elif clip == "jump":
		phase = action_time / .36
	pc_animation.sample(actor, clip, phase, cycle)
	for material: ShaderMaterial in pc_animation.motion[actor][1]:
		material.set_shader_parameter("transition",smoothstep(0.,.12,action_time))


func activate_camera() -> void:
	if _camera != null:
		_camera.current = true
		if controls_enabled:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_facing_yaw(yaw: float) -> void:
	rotation.y = yaw
	camera_yaw = yaw
	_sync_camera_transform()


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or get_tree().paused:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := float(SessionManager.settings.get("mouse_sensitivity", 0.22)) * 0.01
		var invert := -1.0 if bool(SessionManager.settings.get("invert_y", false)) else 1.0
		camera_yaw -= event.relative.x * sens
		camera_pitch = clampf(camera_pitch - event.relative.y * sens * invert, -0.95, 0.55)
		_recenter_active = false
		_sync_camera_transform()
	elif event.is_action_pressed("cast_spell"):
		cast_current_spell()
	elif event.is_action_pressed("cycle_spell"):
		SessionManager.cycle_spell()
	elif event.is_action_pressed("camera_recenter"):
		_recenter_active = true


func _physics_process(delta: float) -> void:
	if not controls_enabled or get_tree().paused:
		return

	# Right-stick camera orbit for gamepads.
	var look_x := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var look_y := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(look_x) > 0.2:
		camera_yaw -= look_x * 2.2 * delta
		_recenter_active = false
	if absf(look_y) > 0.2:
		var invert := -1.0 if bool(SessionManager.settings.get("invert_y", false)) else 1.0
		camera_pitch = clampf(camera_pitch - look_y * 1.8 * delta * invert, -0.95, 0.55)
		_recenter_active = false

	if _recenter_active:
		camera_yaw = lerp_angle(camera_yaw, rotation.y, clampf(delta * 10.0, 0.0, 1.0))
		camera_pitch = lerpf(camera_pitch, -0.22, clampf(delta * 10.0, 0.0, 1.0))
		if absf(angle_difference(camera_yaw, rotation.y)) < 0.02:
			_recenter_active = false

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var forward := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw)).normalized()
	var right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw)).normalized()
	var wish_dir := (right * input_vec.x + forward * (-input_vec.y))
	if wish_dir.length() > 1.0:
		wish_dir = wish_dir.normalized()

	if lumos_remaining > 0.0:
		lumos_remaining = maxf(0.0, lumos_remaining - delta)
		if lumos_remaining == 0.0:
			set_lumos_active(false)
	if _climb_cooldown > 0.0:
		_climb_cooldown = maxf(0.0, _climb_cooldown - delta)

	var jump_pressed := Input.is_action_just_pressed("jump")
	step_movement_with_wish(delta, wish_dir.x, wish_dir.z, jump_pressed)
	_sync_camera_transform()
	update_target_preview(delta)


func is_lumos_active() -> bool:
	return lumos_remaining > 0.0


func activate_lumos(duration: float = 24.0) -> void:
	lumos_remaining = maxf(lumos_remaining, duration)
	set_lumos_active(true)


func set_lumos_active(active: bool) -> void:
	if not active:
		lumos_remaining = 0.0
	if _lumos_light != null:
		_lumos_light.visible = active
	if _lumos_orb != null:
		_lumos_orb.visible = active


# Use the full controller shape for short curbs. Do not vault through a
# low ceiling, or snap to a wall that has no walkable surface behind it.
func _try_step(direction: Vector3) -> bool:
	if step_height <= 0.0 or not is_on_floor() or velocity.y > 0.1:
		return false
	var rise := Vector3.UP * step_height
	var advance := direction.normalized() * 0.38
	var raised := global_transform.translated(rise)
	if test_move(global_transform, rise) or test_move(raised, advance):
		return false
	var hit := KinematicCollision3D.new()
	if not test_move(raised.translated(advance), -rise, hit):
		return false
	if hit.get_normal().y < 0.72 or hit.get_travel().y + step_height < 0.02:
		return false
	global_position += rise + advance + hit.get_travel()
	return true


func _try_ledge_climb(wish_x: float, wish_z: float) -> bool:
	if not auto_climb_enabled or _climb_cooldown > 0.0 or not is_inside_tree():
		return false
	var wish := Vector3(wish_x, 0.0, wish_z)
	if wish.length() < 0.25:
		return false
	var dir := wish.normalized()
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return false

	# Check for an obstacle right in front of Harry's waist/shins.
	var low_origin := global_position + Vector3(0.0, 0.55, 0.0)
	var wall_query := PhysicsRayQueryParameters3D.create(low_origin, low_origin + dir * 0.72)
	wall_query.exclude = [get_rid()]
	var wall_hit := space_state.intersect_ray(wall_query)
	if wall_hit.is_empty():
		return false

	# Probe downward slightly beyond the wall face to find a walkable top surface (0.45m..2.25m high).
	var probe_xz: Vector3 = Vector3(wall_hit.position.x, 0.0, wall_hit.position.z) + dir * 0.42
	var top_start := Vector3(probe_xz.x, global_position.y + 2.35, probe_xz.z)
	var top_end := Vector3(probe_xz.x, global_position.y + 0.35, probe_xz.z)
	var down_query := PhysicsRayQueryParameters3D.create(top_start, top_end)
	down_query.exclude = [get_rid()]
	var top_hit := space_state.intersect_ray(down_query)
	if top_hit.is_empty():
		return false
	if top_hit.normal.y < 0.72:
		return false
	var climb_height: float = top_hit.position.y - global_position.y
	if climb_height < 0.42 or climb_height > 2.25:
		return false

	# Ensure headroom on top of the ledge is clear before vaulting up.
	var clear_from: Vector3 = top_hit.position + Vector3(0.0, 0.25, 0.0)
	var clear_to: Vector3 = top_hit.position + Vector3(0.0, 1.65, 0.0)
	var head_query := PhysicsRayQueryParameters3D.create(clear_from, clear_to)
	head_query.exclude = [get_rid()]
	if not space_state.intersect_ray(head_query).is_empty():
		return false

	global_position = Vector3(probe_xz.x, top_hit.position.y + 0.05, probe_xz.z)
	velocity.y = 0.0
	_climb_cooldown = 0.26
	LocalAudio.effect("hry_jump01")
	return true


func step_movement_with_wish(delta: float, wish_x: float, wish_z: float, jump_pressed: bool) -> Dictionary:
	var result := {"vx": velocity.x, "vy": velocity.y, "vz": velocity.z, "jumped": false}
	if SessionManager.bridge != null:
		var raw: String = SessionManager.bridge.step_movement_json(
			delta,
			wish_x,
			wish_z,
			is_on_floor(),
			jump_pressed,
			velocity
		)
		var parsed = JSON.parse_string(raw)
		if parsed is Dictionary:
			result = parsed

	velocity = Vector3(float(result.get("vx", 0.0)), float(result.get("vy", 0.0)), float(result.get("vz", 0.0)))
	if result.get("jumped", false):
		LocalAudio.effect("hry_jump01")
	move_and_slide()
	if is_on_wall() and Vector2(wish_x, wish_z).length() > 0.25:
		if not _try_step(Vector3(wish_x, 0.0, wish_z)):
			_try_ledge_climb(wish_x, wish_z)
	if pc_animation:
		_animate_pc(delta)

	if Vector2(wish_x, wish_z).length() > 0.15:
		var desired_yaw := atan2(-wish_x, -wish_z)
		rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(delta * 12.0, 0.0, 1.0))

	return result


func _sync_camera_transform() -> void:
	if _camera_pivot == null:
		return
	_camera_pivot.global_position = global_position + Vector3(0.0, camera_height, 0.0)
	_camera_pivot.global_rotation = Vector3(camera_pitch, camera_yaw, 0.0)


func gather_target_candidates() -> Array:
	var candidates: Array = []
	var origin := _wand_tip.global_position if _wand_tip != null else (global_position + Vector3(0.0, 1.25, 0.0))
	var aim_forward := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw)).normalized()
	if _camera != null:
		aim_forward = (-_camera.global_transform.basis.z).normalized()
	var space_state := get_world_3d().direct_space_state

	for node in get_tree().get_nodes_in_group("spell_targets"):
		if not (node is SpellTarget):
			continue
		var target := node as SpellTarget
		var center := target.get_target_center()
		var to_target := center - origin
		var dist := to_target.length()
		if dist < 0.05:
			continue
		var dir := to_target / dist
		var aim_dot := aim_forward.dot(dir)

		var occluded := false
		if space_state != null:
			var query := PhysicsRayQueryParameters3D.create(origin, center)
			query.exclude = [get_rid(), target.get_rid()]
			var hit := space_state.intersect_ray(query)
			if not hit.is_empty():
				occluded = true

		var horiz := Vector3(center.x - global_position.x, 0.0, center.z - global_position.z)
		var hlen := horiz.length()
		var push_x := horiz.x / hlen if hlen > 0.01 else aim_forward.x
		var push_z := horiz.z / hlen if hlen > 0.01 else aim_forward.z

		candidates.append({
			"id": target.stable_id,
			"kind": target.target_kind,
			"distance": dist,
			"aim_dot": aim_dot,
			"occluded": occluded,
			"push_dir_x": push_x,
			"push_dir_z": push_z,
		})
	return candidates


func _maybe_auto_match_utility_spell(candidates: Array) -> void:
	if not auto_context_spell or SessionManager.bridge == null:
		return
	var current_id: String = SessionManager.bridge.get_equipped_spell_id()
	if current_id not in ["flipendo", "alohomora", "lumos"]:
		return
	var best_kind := ""
	var best_score := -1.0
	for c in candidates:
		if bool(c.get("occluded", false)):
			continue
		var dist := float(c.get("distance", 99.0))
		var dot := float(c.get("aim_dot", -1.0))
		if dist > 14.0 or dot < 0.65:
			continue
		var kind := str(c.get("kind", ""))
		if kind not in ["pushable_block", "switch", "lock", "gargoyle"]:
			continue
		var score := dot * 1.4 + (1.0 - dist / 14.0) * 0.6
		if score > best_score:
			best_score = score
			best_kind = kind
	var desired := ""
	match best_kind:
		"lock":
			desired = "alohomora"
		"gargoyle":
			desired = "lumos"
		"pushable_block", "switch":
			desired = "flipendo"
	if desired != "" and desired != current_id:
		if SessionManager.bridge.equip_spell_by_id(desired):
			SessionManager.hud_state_changed.emit()


func update_target_preview(delta: float) -> Dictionary:
	if SessionManager.bridge == null:
		return current_preview
	var candidates := gather_target_candidates()
	_maybe_auto_match_utility_spell(candidates)
	var raw: String = SessionManager.bridge.preview_target_json(JSON.stringify(candidates), delta)
	var parsed = JSON.parse_string(raw)
	if parsed is Dictionary:
		current_preview = parsed
	_update_target_highlights(str(current_preview.get("target_id", "")) if current_preview.get("state", "none") == "ready" else "")
	target_preview_updated.emit(current_preview)
	return current_preview


func cast_current_spell() -> Dictionary:
	if SessionManager.bridge == null:
		return {"outcome": "no_target", "message": "Bridge unavailable"}
	var candidates := gather_target_candidates()
	_maybe_auto_match_utility_spell(candidates)
	cast_time = .69
	var equipped_spell := SessionManager.get_equipped_spell()
	var raw: String = SessionManager.bridge.cast_spell_json(JSON.stringify(candidates))
	var parsed = JSON.parse_string(raw)
	var res: Dictionary = parsed if parsed is Dictionary else {"outcome": "no_target"}

	var outcome := str(res.get("outcome", ""))
	var tid := str(res.get("target_id", ""))
	if tid != "" and outcome in ["pushed", "triggered", "unlocked", "illuminated", "cleared", "severed", "energized"]:
		var impulse := Vector3(
			float(res.get("impulse_x", 0.0)),
			float(res.get("impulse_y", 0.0)),
			float(res.get("impulse_z", 0.0))
		)
		for node in get_tree().get_nodes_in_group("spell_targets"):
			if node is SpellTarget and node.stable_id == tid:
				if outcome == "pushed":
					node.apply_spell_impulse(impulse)
				else:
					node.apply_spell_outcome(outcome, equipped_spell)
					if outcome == "illuminated":
						activate_lumos(24.0)
					elif outcome == "energized" and global_position.distance_to(node.global_position) <= 4.5:
						velocity.y = maxf(velocity.y, impulse.y)
				_spawn_spell_flash(node.get_target_center(), equipped_spell)
				break

	LocalAudio.effect("cast_" + equipped_spell.to_lower())
	cast_resolved.emit(res)
	return res


func _update_target_highlights(active_id: String) -> void:
	if active_id == _last_highlighted_id:
		return
	_last_highlighted_id = active_id
	for node in get_tree().get_nodes_in_group("spell_targets"):
		if node is SpellTarget:
			node.set_target_highlight(node.stable_id == active_id and active_id != "")


func _spawn_spell_flash(target_pos: Vector3, spell_name: String = "Flipendo") -> void:
	if not is_inside_tree():
		return
	var color := Color(0.25, 0.85, 1.0)
	match spell_name.to_lower():
		"alohomora":
			color = Color(1.0, 0.84, 0.28)
		"lumos":
			color = Color(1.0, 0.98, 0.84)
		"skurge":
			color = Color(0.32, 0.96, 0.48)
		"diffindo":
			color = Color(0.95, 0.36, 0.36)
		"spongify":
			color = Color(0.88, 0.45, 1.0)
	var bolt := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	bolt.mesh = sphere
	bolt.material_override = MaterialFactory.make_solid(
		color,
		0.1,
		0.0,
		color,
		2.8
	)
	get_tree().current_scene.add_child(bolt)
	bolt.global_position = target_pos
	var tween := create_tween()
	tween.tween_property(bolt, "scale", Vector3(2.2, 2.2, 2.2), 0.16)
	tween.tween_callback(bolt.queue_free)
