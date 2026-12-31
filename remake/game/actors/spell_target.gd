class_name SpellTarget
extends CharacterBody3D

## Reusable spell-interactive object (pushable Flipendo block, switch, Alohomora lock/chest,
## Lumos gargoyle, spell obstacle, or fixed obstacle).

signal spell_activated(outcome: String, spell: String, target: SpellTarget)

@export var stable_id: String = ""
@export_enum("pushable_block", "fixed_obstacle", "switch", "lock", "gargoyle", "ectoplasm", "vine_rope", "spongify_pad") var target_kind: String = "pushable_block"
@export var box_size: Vector3 = Vector3(1.2, 1.2, 1.2)
@export var slide_friction: float = 7.5
@export var gravity: float = 22.0
@export var custom_visual: bool = false
@export var target_active: bool = true

var initial_transform: Transform3D
var highlight_active: bool = false
var flash_timer: float = 0.0
var resolved_cleared: bool = false
var energized: bool = false
var _crest_mat: StandardMaterial3D = null


func _ready() -> void:
	initial_transform = global_transform
	if target_active:
		add_to_group("spell_targets")
	_ensure_geometry()


func set_target_active(active: bool) -> void:
	target_active = active
	if active:
		if not is_in_group("spell_targets"):
			add_to_group("spell_targets")
	else:
		if is_in_group("spell_targets"):
			remove_from_group("spell_targets")
		set_target_highlight(false)


func register_highlight_material(mat: StandardMaterial3D) -> void:
	_crest_mat = mat


func _ensure_geometry() -> void:
	if get_node_or_null("CollisionShape3D") == null:
		var shape := BoxShape3D.new()
		shape.size = box_size
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		col.shape = shape
		col.position = Vector3(0.0, box_size.y * 0.5, 0.0)
		add_child(col)

	if custom_visual:
		return

	if get_node_or_null("VisualRoot") == null:
		var root := Node3D.new()
		root.name = "VisualRoot"
		add_child(root)

		var mesh_inst := MeshInstance3D.new()
		mesh_inst.name = "BodyMesh"
		var box := BoxMesh.new()
		box.size = box_size
		mesh_inst.mesh = box
		mesh_inst.position = Vector3(0.0, box_size.y * 0.5, 0.0)

		if target_kind == "pushable_block":
			mesh_inst.material_override = MaterialFactory.make_solid(Color(0.46, 0.44, 0.42), 0.78)
			root.add_child(mesh_inst)

			var crest := MeshInstance3D.new()
			crest.name = "CrestBand"
			var band := BoxMesh.new()
			band.size = Vector3(box_size.x + 0.04, box_size.y * 0.22, box_size.z + 0.04)
			crest.mesh = band
			crest.position = Vector3(0.0, box_size.y * 0.5, 0.0)
			_crest_mat = MaterialFactory.make_solid(
				Color(0.20, 0.78, 0.96),
				0.35,
				0.1,
				Color(0.20, 0.78, 0.96),
				0.55
			)
			crest.material_override = _crest_mat
			root.add_child(crest)
		elif target_kind == "switch":
			_crest_mat = MaterialFactory.make_solid(
				Color(0.84, 0.68, 0.24),
				0.4,
				0.4,
				Color(0.95, 0.78, 0.25),
				0.35
			)
			mesh_inst.material_override = _crest_mat
			root.add_child(mesh_inst)
		elif target_kind == "lock":
			_crest_mat = MaterialFactory.make_solid(
				Color(0.86, 0.66, 0.22),
				0.35,
				0.55,
				Color(1.0, 0.80, 0.28),
				0.55
			)
			mesh_inst.material_override = _crest_mat
			root.add_child(mesh_inst)
		elif target_kind == "gargoyle":
			_crest_mat = MaterialFactory.make_solid(
				Color(0.46, 0.50, 0.58),
				0.65,
				0.15,
				Color(0.96, 0.90, 0.65),
				0.40
			)
			mesh_inst.material_override = _crest_mat
			root.add_child(mesh_inst)
		elif target_kind == "ectoplasm":
			_crest_mat = MaterialFactory.make_solid(Color(0.24, 0.92, 0.42), 0.25, 0.1, Color(0.22, 0.95, 0.42), 0.75)
			mesh_inst.material_override = _crest_mat
			root.add_child(mesh_inst)
		elif target_kind == "vine_rope":
			_crest_mat = MaterialFactory.make_solid(Color(0.32, 0.54, 0.20), 0.8, 0.0, Color(0.38, 0.68, 0.22), 0.3)
			mesh_inst.material_override = _crest_mat
			root.add_child(mesh_inst)
		elif target_kind == "spongify_pad":
			_crest_mat = MaterialFactory.make_solid(Color(0.86, 0.40, 0.95), 0.3, 0.2, Color(0.88, 0.42, 1.0), 0.65)
			mesh_inst.material_override = _crest_mat
			root.add_child(mesh_inst)
		else:
			mesh_inst.material_override = MaterialFactory.make_solid(Color(0.24, 0.25, 0.29), 0.88)
			root.add_child(mesh_inst)


func get_target_center() -> Vector3:
	return global_position + Vector3(0.0, box_size.y * 0.5, 0.0)


func set_target_highlight(active: bool) -> void:
	highlight_active = active
	if _crest_mat != null:
		_crest_mat.emission_energy_multiplier = 1.6 if (active or flash_timer > 0.0) else 0.45


func apply_spell_impulse(impulse: Vector3) -> void:
	if target_kind != "pushable_block":
		return
	velocity = Vector3(impulse.x, maxf(velocity.y, impulse.y), impulse.z)
	flash_timer = 0.25
	set_target_highlight(highlight_active)
	spell_activated.emit("pushed", SessionManager.get_equipped_spell(), self)


func apply_spell_outcome(outcome: String, spell_name: String = "") -> void:
	var used_spell := spell_name if spell_name != "" else SessionManager.get_equipped_spell()
	if outcome == "cleared" or outcome == "severed":
		resolved_cleared = true
		visible = false
		var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null:
			col.set_deferred("disabled", true)
		remove_from_group("spell_targets")
	elif outcome == "energized" or outcome == "triggered" or outcome == "unlocked" or outcome == "illuminated":
		if outcome == "energized":
			energized = true
		flash_timer = 0.8
		set_target_highlight(true)
	spell_activated.emit(outcome, used_spell, self)


func reset_to_origin() -> void:
	global_transform = initial_transform
	velocity = Vector3.ZERO
	flash_timer = 0.0


func _physics_process(delta: float) -> void:
	if flash_timer > 0.0:
		flash_timer = maxf(0.0, flash_timer - delta)
		if flash_timer == 0.0:
			set_target_highlight(highlight_active)

	if target_kind != "pushable_block":
		return

	if not is_on_floor():
		velocity.y = maxf(velocity.y - gravity * delta, -24.0)
	else:
		if velocity.y < 0.0:
			velocity.y = 0.0
		var horiz := Vector2(velocity.x, velocity.z)
		var speed := horiz.length()
		if speed > 0.01:
			var next_speed := maxf(0.0, speed - slide_friction * delta)
			horiz = horiz.normalized() * next_speed
			velocity.x = horiz.x
			velocity.z = horiz.y
		else:
			velocity.x = 0.0
			velocity.z = 0.0

	move_and_slide()
