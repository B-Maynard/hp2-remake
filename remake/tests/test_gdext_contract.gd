extends Node

## M1 GDExtension contract verification:
## Proves Rust class registration, exported property editing, method invocation,
## input event reception, and clean unload in Godot 4.8.

func _ready() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	push_error("TEST_FAIL: " + msg)
	print("TEST_FAIL: " + msg)
	get_tree().quit(1)


func _run() -> void:
	if not ClassDB.class_exists("RemakeProbe"):
		_fail("RemakeProbe class missing from ClassDB")
		return
	if not ClassDB.class_exists("RemakeCoreBridge"):
		_fail("RemakeCoreBridge class missing from ClassDB")
		return

	var probe = ClassDB.instantiate("RemakeProbe")
	probe.name = "ProbeInstance"
	add_child(probe)

	if probe.trial_counter != 10:
		_fail("Expected default trial_counter=10, got %s" % str(probe.trial_counter))
		return

	# Edit exported property directly.
	probe.trial_counter = 42
	probe.label_text = "godot_4_8_verified"
	var incremented: int = probe.increment_trial(8)
	if incremented != 50:
		_fail("Expected increment_trial(8)=50, got %d" % incremented)
		return

	var ping_res: String = probe.ping()
	if ping_res != "ok:godot_4_8_verified:50":
		_fail("Unexpected ping result: %s" % ping_res)
		return

	# Dispatch an input event and confirm the Rust node receives it.
	var key_ev := InputEventKey.new()
	key_ev.keycode = KEY_SPACE
	key_ev.pressed = true
	Input.parse_input_event(key_ev)
	await get_tree().process_frame
	await get_tree().process_frame

	var seen: int = probe.get_input_events_seen()
	if seen < 1:
		_fail("Expected RemakeProbe to receive input event, got %d" % seen)
		return

	# Clean unload.
	probe.queue_free()
	await get_tree().process_frame

	print("TEST_PASS: gdext_contract (ping=%s, inputs_seen=%d)" % [ping_res, seen])
	get_tree().quit(0)
