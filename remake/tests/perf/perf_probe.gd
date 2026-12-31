extends Node

## Performance probe for the remake (run through boot.gd `--run-test`).
##
## For each requested visit it measures:
##   - load time (scene change request -> first processed frame)
##   - per-frame wall time over a fixed sample window after a warm-up
##   - draw calls, object and node counts, static memory peak
##   - save latency for playable visits (synchronous save call)
##
## Configuration (environment variables):
##   HP2_PERF_OUT      JSON output path (required)
##   HP2_PERF_VISITS   comma-separated visit IDs (default: every visit in visits.json)
##   HP2_PERF_WARMUP   warm-up frames per visit (default 30)
##   HP2_PERF_FRAMES   sampled frames per visit (default 300)
##
## The probe never writes outside HP2_REMAKE_SAVE_DIR and HP2_PERF_OUT.

const DEFAULT_WARMUP := 30
const DEFAULT_FRAMES := 300


func _ready() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	push_error("TEST_FAIL: " + msg)
	print("TEST_FAIL: " + msg)
	get_tree().quit(1)


func _env_int(name: String, fallback: int) -> int:
	var raw := OS.get_environment(name)
	return int(raw) if raw.is_valid_int() else fallback


func _visit_list() -> Array[String]:
	var out: Array[String] = []
	var raw := OS.get_environment("HP2_PERF_VISITS").strip_edges()
	if raw != "":
		for part in raw.split(",", false):
			out.append(part.strip_edges())
		return out
	for key in SessionManager.visits_catalog.keys():
		out.append(str(key))
	out.sort()
	return out


func _run() -> void:
	var out_path := OS.get_environment("HP2_PERF_OUT")
	if out_path == "":
		_fail("HP2_PERF_OUT is not set")
		return
	var warmup := _env_int("HP2_PERF_WARMUP", DEFAULT_WARMUP)
	var frames := _env_int("HP2_PERF_FRAMES", DEFAULT_FRAMES)

	if OS.get_environment("HP2_REMAKE_SAVE_DIR").strip_edges().is_empty():
		_fail("An isolated HP2_REMAKE_SAVE_DIR is required")
		return
	if frames <= 0 or warmup < 0 or _visit_list().is_empty():
		_fail("Invalid sampling window or empty visit list")
		return
	if not SessionManager.start_new_game(0):
		_fail("could not start a new game in slot 0")
		return
	await get_tree().scene_changed

	var results: Array = []
	for visit_id in _visit_list():
		if not SessionManager.visits_catalog.has(visit_id):
			results.append({"visit": visit_id, "error": "unknown visit"})
			continue
		var res: Dictionary = await _measure_visit(visit_id, warmup, frames)
		results.append(res)
		print("PERF_VISIT: %s load=%.1fms median=%.2fms p99=%.2fms" % [
			visit_id, res.get("load_ms", -1.0), res.get("frame_ms_median", -1.0), res.get("frame_ms_p99", -1.0)])

	var doc := {
		"schema_version": 2,
		"engine": Engine.get_version_info(),
		"renderer": RenderingServer.get_current_rendering_driver_name(),
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"video_adapter": RenderingServer.get_video_adapter_name(),
		"headless": DisplayServer.get_name() == "headless",
		"display_server": DisplayServer.get_name(),
		"window_size": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"executable": OS.get_executable_path(),
		"processor": Engine.get_architecture_name(),
		"processor_count": OS.get_processor_count(),
		"warmup_frames": warmup,
		"sample_frames": frames,
		"static_memory_peak_bytes": OS.get_static_memory_peak_usage(),
		"visits": results,
	}
	var fh := FileAccess.open(out_path, FileAccess.WRITE)
	if fh == null:
		_fail("cannot write %s" % out_path)
		return
	fh.store_string(JSON.stringify(doc, "  "))
	fh.close()
	print("TEST_PASS: perf probe wrote %d visits to %s" % [results.size(), out_path])
	get_tree().quit(0)


func _measure_visit(visit_id: String, warmup: int, frames: int) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var ok := SessionManager.transition_to_visit(visit_id)
	if not ok:
		return {"visit": visit_id, "error": "transition refused"}
	await get_tree().scene_changed
	var scene := get_tree().current_scene
	await get_tree().process_frame
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
	if not is_instance_valid(scene) or scene.scene_file_path != SessionManager.visits_catalog[visit_id].scene:
		return {"visit": visit_id, "error": "unexpected scene"}

	for _i in range(warmup):
		await get_tree().process_frame
		if get_tree().current_scene != scene:
			return {"visit": visit_id, "error": "scene changed during warmup"}

	var frame_ms: Array[float] = []
	var draw_calls_max := 0
	var objects_max := 0
	var nodes_max := 0
	var last := Time.get_ticks_usec()
	for _i in range(frames):
		await get_tree().process_frame
		if get_tree().current_scene != scene:
			return {"visit": visit_id, "error": "scene changed during sample"}
		var now := Time.get_ticks_usec()
		frame_ms.append((now - last) / 1000.0)
		last = now
		draw_calls_max = maxi(draw_calls_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		objects_max = maxi(objects_max, int(Performance.get_monitor(Performance.OBJECT_COUNT)))
		nodes_max = maxi(nodes_max, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))

	var res := {
		"visit": visit_id,
		"load_ms": load_ms,
		"frame_ms_samples": frame_ms,
		"frame_ms_median": _percentile(frame_ms, 50.0),
		"frame_ms_p95": _percentile(frame_ms, 95.0),
		"frame_ms_p99": _percentile(frame_ms, 99.0),
		"frame_ms_worst": _max(frame_ms),
		"draw_calls_max": draw_calls_max,
		"objects_max": objects_max,
		"nodes_max": nodes_max,
		"static_memory_bytes": OS.get_static_memory_usage(),
		"video_memory_bytes": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
	}

	var playable := bool(SessionManager.visits_catalog[visit_id].get("playable", false))
	if playable:
		var s0 := Time.get_ticks_usec()
		var saved: Dictionary = SessionManager.save_game(visit_id, Vector3.ZERO, 0.0)
		res["save_ms"] = (Time.get_ticks_usec() - s0) / 1000.0
		res["save_ok"] = bool(saved.get("ok", false))
	return res


func _percentile(values: Array[float], pct: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var rank := clampf(pct / 100.0 * (sorted.size() - 1), 0.0, sorted.size() - 1)
	var lo := int(floor(rank))
	var hi := int(ceil(rank))
	return lerpf(sorted[lo], sorted[hi], rank - lo)


func _max(values: Array[float]) -> float:
	var best := 0.0
	for v in values:
		best = maxf(best, v)
	return best
