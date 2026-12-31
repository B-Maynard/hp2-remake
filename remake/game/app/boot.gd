extends Node

## Boot entry point. Checks for explicit diagnostic/test CLI arguments;
## normal launches always boot directly into the retail-style Startup title menu.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--compare-harry" in args:
		add_child(preload("res://presentation/opening/compare.gd").new())
		return
	for i in range(args.size()):
		if args[i] == "--run-test" and i + 1 < args.size():
			call_deferred("_run_external_test", args[i + 1])
			return
		if args[i] == "--visit" and i + 1 < args.size():
			call_deferred("_boot_into", args[i + 1])
			return
	call_deferred("_boot_into", "Startup")


func _boot_into(visit_id: String) -> void:
	SessionManager.transition_to_visit(visit_id)


func _run_external_test(script_path: String) -> void:
	if not FileAccess.file_exists(script_path):
		push_error("Test script not found: %s" % script_path)
		get_tree().quit(2)
		return
	var src := FileAccess.get_file_as_string(script_path)
	var gd := GDScript.new()
	gd.source_code = src
	var err := gd.reload()
	if err != OK:
		push_error("Failed to compile test script %s (err=%d)" % [script_path, err])
		get_tree().quit(2)
		return
	var runner := Node.new()
	runner.name = "TestRunner"
	runner.set_script(gd)
	get_tree().root.add_child(runner)
