extends Node

## Optional, private audio library. No retail resources are imported by Godot.
const TRACKS := {
	"Startup": "front_end_music",
	"PrivetDr": "intro_movie_music_edit",
	"FlyingFordCutScene": "sm_cda_dada_cautiousedit_01_v2",
	"Adv1Willow": "sm_wwa_willowlevel1p_01",
	"WillowBoss": "sm_wwa_willowboss_01",
}
const AMBIENCE := {
	"PrivetDr": "privet_night_mono",
	"FlyingFordCutScene": "anglia_running",
	"Adv1Willow": "amb_outside_nightwind1",
}
# Reviewed cue IDs for the prototype's linear opening. Keep speech and
# captions together, including nonverbal clips with blank localized text.
const SEQUENCES := {
	"privet_dr": [
		"nar_privetintro_57", "nar_privetintro_58", "nar_privetintro_59",
		"dob_privetintro_61", "dob_privetintro_63", "nar_privetintro_64",
		"nar_privetintro_65", "nar_diagonalley_70", "gil_diagonalley_71",
		"gil_diagonalley_72", "gil_diagonalley_73", "gil_diagonalley_74",
		"emo_diagonalley_86", "drc_diagonalley_75", "gin_diagonalley_76",
		"drc_diagonalley_77", "luc_diagonalley_78", "luc_diagonalley_79",
		"ron_diagonalley_81", "hry_diagonalley_82", "ron_diagonalley_83",
		"hry_diagonalley_84",
	],
	"flying_ford": [
		"nar_flyingcar_25", "ron_flyingcar_28", "ron_flyingcar_29",
		"ron_flyingcar_31", "ron_flyingcar_35", "ron_flyingcar_36",
		"ron_flyingcar_37", "ron_flyingcar_46", "ron_flyingcar_38",
		"ron_flyingcar_39", "ron_flyingcar_44",
	],
	"willow_arrival": [
		"hry_whompcrash_08", "ron_whompcrash_09", "hry_whompcrash_10", "ron_whompcrash_11",
	],
}
const SPEAKERS := {
	"nar": "Narrator", "dob": "Dobby", "gil": "Lockhart", "emo": "Crowd",
	"drc": "Draco", "gin": "Ginny", "luc": "Lucius", "ron": "Ron", "hry": "Harry",
}
const LOCAL_NAMES := {
	"fr": {"nar": "Narrateur", "emo": "Foule", "drc": "Drago"},
	"es": {"nar": "Narrador", "emo": "Multitud"},
}

var root := ""
var library := {}
var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
var voice: AudioStreamPlayer
var effects: Array[AudioStreamPlayer] = []
var _next_effect := 0


func _ready() -> void:
	root = OS.get_data_dir().path_join("hp2-remake/audio-v1")
	if not OS.has_feature("editor"):
		var packaged := OS.get_executable_path().get_base_dir().get_base_dir().path_join(
			"media/audio-v1"
		)
		if FileAccess.file_exists(packaged.path_join("library.json")):
			root = packaged
	if OS.has_environment("HP2_REMAKE_AUDIO_DIR"):
		root = OS.get_environment("HP2_REMAKE_AUDIO_DIR")
	var index := root.path_join("library.json")
	if not root.is_absolute_path() or not FileAccess.file_exists(index):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(index))
	if not parsed is Dictionary or parsed.get("version") != 1:
		return
	for section in ["music", "effects", "voices"]:
		if not parsed.get(section) is Dictionary:
			return
	library = parsed
	music = _player("Music", -9)
	ambience = _player("Ambience", -16)
	voice = _player("Dialogue", 0)
	for i in 6:
		effects.append(_player("Effects", -8))


func _player(bus: String, gain: float) -> AudioStreamPlayer:
	if AudioServer.get_bus_index(bus) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.volume_db = gain
	add_child(player)
	return player


func _wav(relative: String) -> AudioStreamWAV:
	var path := root.path_join(relative + ".wav")
	if not FileAccess.file_exists(path):
		return null
	return AudioStreamWAV.load_from_file(path)


func change_visit(visit: String) -> void:
	if library.is_empty():
		return
	stop_voice()
	stop_effects()
	music.stream = null
	ambience.stream = null
	var filename := str(library.music.get(TRACKS.get(visit, ""), ""))
	var path := root.path_join("music").path_join(filename)
	if filename.ends_with(".ogg") and filename == filename.get_file() and FileAccess.file_exists(path):
		var track := AudioStreamOggVorbis.load_from_file(path)
		if track:
			track.loop = visit != "PrivetDr" and visit != "FlyingFordCutScene"
			music.stream = track
			music.play()
	if AMBIENCE.has(visit):
		set_ambience(AMBIENCE[visit])


func set_ambience(key: String) -> void:
	if library.is_empty() or key != key.get_file():
		return
	var loop := _wav("effects/" + key)
	if loop:
		loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		ambience.stream = loop
		ambience.play()


func stop_effects() -> void:
	for player in effects:
		player.stop()


func effect(key: String) -> void:
	if library.is_empty() or not library.effects.has(key) or key != key.get_file():
		return
	var clip := _wav("effects/" + key)
	if clip:
		var player := effects[_next_effect]
		_next_effect = (_next_effect + 1) % effects.size()
		player.stream = clip
		player.play()


func opening_beats(sequence: String, language: String) -> Array:
	if library.is_empty() or not SEQUENCES.has(sequence):
		return []
	var clips: Dictionary = library.voices.get(language, {})
	var beats := []
	for id in SEQUENCES[sequence]:
		var key := "pc_" + str(id)
		var clip: Dictionary = clips.get(key, {})
		var file := language + "/" + key
		if not clip.has("text") or float(clip.get("duration", 0)) <= 0 or not FileAccess.file_exists(root.path_join(file + ".wav")):
			return [] # Use a complete fallback sequence instead of mixing scripts.
		var who: String = id.get_slice("_", 0)
		beats.append({
			"speaker": SPEAKERS[who],
			"speaker_name": LOCAL_NAMES.get(language, {}).get(who, SPEAKERS[who]),
			"text": str(clip.text).strip_edges(),
			"duration": float(clip.duration) + 0.15,
			"voice": file,
		})
	return beats


func play_voice(beat: Dictionary) -> void:
	stop_voice()
	if not beat.has("voice") or library.is_empty():
		return
	var stream := _wav(beat.voice)
	if stream:
		music.volume_db = -17
		voice.stream = stream
		voice.play()


func stop_voice() -> void:
	if voice:
		voice.stream = null
		music.volume_db = -9
