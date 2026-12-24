extends SceneTree
## Writes the licence texts that ship with the desktop builds.
func _initialize() -> void:
	await process_frame
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(load("res://src/ui/credits.gd").licences())
	quit()
