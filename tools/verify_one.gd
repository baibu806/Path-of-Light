extends "res://tools/capture_all_panels.gd"

# Keep the original single-task entry point and share the renderer.
func _initialize() -> void:
	if OS.get_cmdline_user_args().is_empty():
		push_error("Use -- floor:task, starting at 1")
		quit(1)
		return
	super()
