extends SceneTree
## Compiles every script under src/ and tools/ and lists errors.

func _initialize() -> void:
	var bad := 0
	for dir in ["res://src", "res://tools", "res://tests"]:
		for f in _walk(dir):
			var s = load(f)
			if s == null or (s is GDScript and not s.can_instantiate()):
				print("BAD ", f)
				bad += 1
	print("lint: %d bad" % bad)
	quit(bad)

func _walk(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		if d != "tmp":
			out.append_array(_walk(dir + "/" + d))
	return out
