extends Node

# Both variants share named parts and a clip timeline. Mesh
# changes swap buffers on existing draw surfaces without creating a second rig.
const CAST := ["Harry", "Ron", "Hermione", "Dobby", "Draco", "Fred", "George", "Lockhart", "Lucius", "Ginny"]
const BASE := "Harry"
const EDIT := "HarryEdit"
var selected := EDIT if "--edited" in OS.get_cmdline_user_args() else BASE
var folder := OS.get_data_dir().path_join("hp2-remake/opening-v9")
var source: RefCounted
var notice: Label
var timer := 0.


func _ready():
	if not OS.has_feature("editor"):
		var packaged := OS.get_executable_path().get_base_dir().get_base_dir().path_join(
			"media/opening-v9"
		)
		if DirAccess.dir_exists_absolute(packaged):
			folder = packaged
	if OS.has_environment("HP2_REMAKE_OPENING_DIR"):
		folder = OS.get_environment("HP2_REMAKE_OPENING_DIR")
	source = preload("archive.gd").new(folder)


func available(key: String) -> bool:
	return folder.is_absolute_path() and source.read(key)


func share(archive: RefCounted, key: String) -> bool:
	if not available(key):
		return false
	archive.surfaces[key] = source.surfaces[key]
	archive.animations[key] = source.animations[key]
	archive.furniture[key] = []
	return true


# The diary scene has its own timing and includes Ginny and the book.
# It switches with the cast but isn't a standalone comparison character.
func has_pair(character: String) -> bool:
	return character in CAST or character == "Handoff"


func variant(character: String, choice: String = selected) -> String:
	return character + "Edit" if choice == EDIT else character


func attach(archive: RefCounted, node: Node3D, seated: bool, character := BASE):
	var key := variant(character)
	if not archive.surfaces.has(key) and not share(archive, key):
		return
	archive.spawn(node, key, seated)
	node.set_meta("pc_character", character)
	node.add_to_group("pc_cast")
	if character == BASE:
		node.set_meta("harry_variant", key)
		node.add_to_group("pc_harry")


func select(key: String) -> bool:
	if key not in [BASE, EDIT] or not available(key):
		return false
	if selected == key:
		return true
	# Check the entire active cast before changing any live actor.
	var actors := get_tree().get_nodes_in_group("pc_cast")
	for actor in actors:
		var character: String = actor.get_meta("pc_character")
		var before := variant(character)
		var after := variant(character, key)
		if not available(after) or source.animations[before] != source.animations[after]:
			return false
		if source.surfaces[after].size() != actor.get_child_count():
			return false
		for part: Array in source.surfaces[after]:
			if not actor.get_node_or_null(part[0]) is MeshInstance3D:
				return false
	for actor in actors:
		var character: String = actor.get_meta("pc_character")
		for part: Array in source.surfaces[variant(character, key)]:
			var mesh := actor.get_node(part[0]) as MeshInstance3D
			mesh.mesh = part[1]
			var mat: ShaderMaterial = mesh.mesh.surface_get_material(0)
			for param in ["motion", "motion_layout", "paint"]:
				mesh.material_override.set_shader_parameter(param, mat.get_shader_parameter(param))
		if character == BASE:
			actor.set_meta("harry_variant", key)
	selected = key
	return true


func _input(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_F8:
		return
	if get_tree().get_nodes_in_group("pc_cast").is_empty():
		return
	if not select(BASE if selected == EDIT else EDIT):
		return
	if not notice:
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		notice = Label.new()
		layer.add_child(notice)
		notice.position = Vector2(25, 32)
		notice.add_theme_constant_override("outline_size", 7)
	notice.text = SessionManager.ui("mesh.original" if selected == BASE else "mesh.edit")
	notice.show()
	timer = 1.8


func _process(delta: float):
	if timer > 0:
		timer -= delta
		if timer <= 0:
			notice.hide()
