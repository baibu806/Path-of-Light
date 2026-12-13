extends RefCounted

# An empty path is a non-persistent session for previews and automated tests.
var path: String


func _init(save_path := "user://savegame.json") -> void:
	path = save_path


func _read_file(filename: String) -> Dictionary:
	if not FileAccess.file_exists(filename):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(filename)) != OK:
		return {}
	var data: Variant = json.data
	if not data is Dictionary:
		return {}
	# v1 stored only per-floor counts. v2 also records independent task flags.
	var counts: Variant = data.get("progress")
	if counts is Array:
		for count in counts:
			if typeof(count) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(count)) and count >= 0:
				return data
	var rows: Variant = data.get("task_done")
	if rows is Array:
		for row in rows:
			if row is Array:
				for flag in row:
					if flag is bool or (typeof(flag) in [TYPE_INT, TYPE_FLOAT] and flag in [0, 1]):
						return data
	return {}


func read() -> Dictionary:
	if path.is_empty():
		return {}
	var primary := _read_file(path)
	if not primary.is_empty():
		return primary
	return _read_file(path + ".bak")


func write(state: Dictionary, volume_db: float) -> Error:
	if path.is_empty():
		return OK
	var snapshot := state.duplicate()
	snapshot["master_volume_db"] = volume_db
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(snapshot, "  "))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	if _read_file(temp).is_empty():
		return ERR_FILE_CORRUPT
	# Never copy a truncated primary over the last usable backup.
	if not _read_file(path).is_empty():
		error = DirAccess.copy_absolute(path, path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(temp, path)
