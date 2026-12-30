class_name SaveFile
extends RefCounted
## Reads and writes one save. The new file is finished before it replaces the
## old one, so a crash while saving can't lose your progress.

const VERSION := 2
const READABLE := [1, 2]  # 1 is from when the yard was 14 m deep


## The save lives in the game's own folder, next to project.godot.
static func default_path() -> String:
	var folder := ProjectSettings.globalize_path("res://")
	if OS.has_feature("template"):
		folder = OS.get_executable_path().get_base_dir()
	return folder.path_join("save/digging.save")


static func default_settings_path() -> String:
	return default_path().get_base_dir().path_join("settings.cfg")


static func write(path: String, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	data["version"] = VERSION
	var temp := path + ".tmp"
	var file := FileAccess.open_compressed(temp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		push_warning("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return false
	var ok := file.store_var(data)
	file.close()
	return ok and DirAccess.rename_absolute(temp, path) == OK


## Returns an empty Dictionary if there is no usable save. A damaged save is
## set aside as "<name>.damaged" instead of being overwritten.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file != null:
		var data: Variant = file.get_var() if file.get_length() > 4 else null
		file.close()
		if data is Dictionary and data.get("version") in READABLE:
			return data
	set_aside(path, ".damaged")
	return {}


static func set_aside(path: String, suffix: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + suffix)
