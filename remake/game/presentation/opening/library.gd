extends RefCounted

var speaker := ""
var envelope := PackedFloat32Array()

var archive: RefCounted


func prepare(names: Array) -> bool:
	if not HarryModel.folder.is_absolute_path():
		return false
	archive = preload("archive.gd").new(HarryModel.folder)
	for key in names:
		if HarryModel.has_pair(key):
			if not HarryModel.share(archive, HarryModel.variant(key)):
				return false
		elif not archive.read(key):
			return false
	return true


func pose(node: Node3D, clip: String, phase: float, loop := false):
	archive.sample(node, clip, phase, loop)


func idle(time: float):
	for node: Node3D in archive.motion:
		var entry: Array = archive.motion[node]
		if node.is_visible_in_tree() and entry[0].has("idle"):
			pose(node, "idle", time + float(entry[2]), true)


func place(
	parent: Node3D, key: String, pos: Vector3, yaw := 0.0, size := 1.0, seated := false
) -> Node3D:
	var node := Node3D.new()
	node.name = key
	parent.add_child(node, true)
	node.position = pos
	node.rotation.y = deg_to_rad(yaw)
	node.scale = Vector3.ONE * size
	if HarryModel.has_pair(key):
		HarryModel.attach(archive, node, seated, key)
	else:
		archive.spawn(node, key, seated)
	return node


func dialogue(beat: Dictionary) -> void:
	speaker = beat.speaker
	envelope.clear()

	if not beat.has("voice") or not LocalAudio.voice or speaker in ["Narrator", "Crowd"]:
		return
	var clip := LocalAudio.voice.stream as AudioStreamWAV
	if not clip or clip.format != AudioStreamWAV.FORMAT_16_BITS:
		return
	var samples := clip.data
	var stride := 4 if clip.stereo else 2
	var block := roundi(clip.mix_rate * .04) * stride
	for start in range(0, samples.size(), block):
		var power := 0.0
		for j in range(start, mini(start + block, samples.size() - 1), stride * 8):
			power += absf(samples.decode_s16(j))
		envelope.append(clampf(power * stride * 8 / block / 3900., 0., 1.))


func animate(_time: float, elapsed: float) -> void:
	var mouth := 0.
	var frame := elapsed * 25.
	var i := floori(frame)
	if i + 1 < envelope.size():
		mouth = lerpf(envelope[i], envelope[i + 1], frame - i)
	for actor: Node3D in archive.motion:
		if actor.is_visible_in_tree():
			var matched := (
				actor.name == speaker or (actor.name == "Handoff" and speaker == "Lucius")
			)
			var power := .42 if actor.name == "Dobby" else .79
			for mat: ShaderMaterial in archive.motion[actor][1]:
				mat.set_shader_parameter("jaw", power * mouth if matched else 0.)
