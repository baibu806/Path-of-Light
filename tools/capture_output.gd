extends RefCounted

const DIRECTORY := "res://.godot/previews"


static func save(image: Image, filename: String) -> Error:
	var path := DIRECTORY.path_join(filename)
	var error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if error == OK:
		error = image.save_png(path)
	if error != OK:
		push_error("Cannot save %s (%s)" % [path, error_string(error)])
	return error
