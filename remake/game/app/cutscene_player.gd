class_name CutscenePlayer
extends Node

## Shared sequence controller for both natural playback and skip paths.
## Guarantees subtitles and dialogue are cleaned up and completion fires once.

signal beat_changed(speaker: String, text: String)
signal sequence_finished(was_skipped: bool)

var beats: Array = []
var active: bool = false
var finished: bool = false
var beat_index: int = -1
var beat_elapsed: float = 0.0
var skip_lock_timer: float = 0.0


func start_sequence(sequence_beats: Array) -> void:
	beats = sequence_beats.duplicate(true)
	active = true
	finished = false
	beat_index = -1
	beat_elapsed = 0.0
	skip_lock_timer = 0.05
	_advance_beat()


func _process(delta: float) -> void:
	if not active or finished:
		return
	if skip_lock_timer > 0.0:
		skip_lock_timer = maxf(0.0, skip_lock_timer - delta)
	if beat_index < 0 or beat_index >= beats.size():
		_finish(false)
		return
	beat_elapsed += delta
	var duration := float(beats[beat_index].get("duration", 2.5))
	if beat_elapsed >= duration:
		_advance_beat()


func _unhandled_input(event: InputEvent) -> void:
	if not active or finished or skip_lock_timer > 0.0:
		return
	if event.is_action_pressed("skip_cutscene"):
		get_viewport().set_input_as_handled()
		skip()


func skip() -> void:
	if not active or finished:
		return
	_finish(true)


func _advance_beat() -> void:
	beat_index += 1
	beat_elapsed = 0.0
	if beat_index >= beats.size():
		_finish(false)
		return
	var beat: Dictionary = beats[beat_index]
	LocalAudio.play_voice(beat)
	beat_changed.emit(str(beat.get("speaker_name", beat.get("speaker", ""))), str(beat.get("text", "")))


func _finish(was_skipped: bool) -> void:
	if finished:
		return
	LocalAudio.stop_voice()
	finished = true
	active = false
	beat_changed.emit("", "")
	sequence_finished.emit(was_skipped)
