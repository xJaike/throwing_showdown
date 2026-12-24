extends SceneTree
## Headless test runner. Script errors raised during a test count as failures.
## Usage: godot --headless --path . -s res://tests/run_tests.gd [-- --filter=substring]

class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var mutex := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		mutex.lock()
		errors.append("%s:%d %s %s" % [file, line, code, rationale])
		mutex.unlock()
	func _log_message(_m: String, _e: bool) -> void:
		pass
	func take() -> Array[String]:
		mutex.lock()
		var e := errors.duplicate()
		errors.clear()
		mutex.unlock()
		return e

func _initialize() -> void:
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var filter := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--filter="):
			filter = a.substr(9)
	var total := 0
	var failed := 0
	var files := DirAccess.get_files_at("res://tests")
	files.sort()
	for f in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")) or f == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + f)
		var load_errs := catcher.take()
		if script == null or not script.can_instantiate() or not load_errs.is_empty():
			total += 1
			failed += 1
			print("  FAIL %s (does not compile)" % f)
			for e in load_errs:
				print("         - " + e)
			continue
		for m in script.get_script_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			if filter != "" and not (f + ":" + name).contains(filter):
				continue
			if name.begins_with("test_slow_") and not filter.contains("slow"):
				continue
			var inst = script.new()
			total += 1
			var t0 := Time.get_ticks_msec()
			await inst.call(name)
			var dt := Time.get_ticks_msec() - t0
			var errs := catcher.take()
			if inst.failures.is_empty() and errs.is_empty():
				print("  ok   %s:%s (%d ms)" % [f, name, dt])
			else:
				failed += 1
				print("  FAIL %s:%s" % [f, name])
				for msg in inst.failures:
					print("         - " + str(msg))
				for e in errs:
					print("         - error: " + e)
	print("\n%d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 else 0)
