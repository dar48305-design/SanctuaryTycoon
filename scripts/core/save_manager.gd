extends Node

## Handles local JSON persistence at user://save_data.json.

signal save_completed(path: String)
signal save_failed(path: String, reason: String)
signal load_completed(path: String)

const SAVE_PATH := "user://save_data.json"
const SAVE_TMP_PATH := "user://save_data.json.tmp"


func has_save(path: String = SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func save_data(payload: Dictionary, path: String = SAVE_PATH) -> bool:
	var tmp_path := SAVE_TMP_PATH if path == SAVE_PATH else path + ".tmp"
	var json_text := JSON.stringify(payload, "\t")

	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_target := ProjectSettings.globalize_path(path)
	var target_dir := abs_target.get_base_dir()
	if not target_dir.is_empty() and not DirAccess.dir_exists_absolute(target_dir):
		var mkdir_err := DirAccess.make_dir_recursive_absolute(target_dir)
		if mkdir_err != OK:
			var reason := "Failed to create save directory %s (err=%d)" % [target_dir, mkdir_err]
			push_error("SaveManager: " + reason)
			save_failed.emit(path, reason)
			return false

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		var reason := "Failed to open %s (err=%d)" % [tmp_path, FileAccess.get_open_error()]
		push_error("SaveManager: " + reason)
		save_failed.emit(path, reason)
		return false

	file.store_string(json_text)
	file.flush()
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		_cleanup_file(abs_tmp)
		var reason := "Failed to write %s (err=%d)" % [tmp_path, write_err]
		push_error("SaveManager: " + reason)
		save_failed.emit(path, reason)
		return false

	# Prefer direct atomic rename first so existing save stays intact on failure.
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_target)
	if rename_err != OK and FileAccess.file_exists(path):
		var abs_bak := abs_target + ".bak"
		_cleanup_file(abs_bak)
		var bak_err := DirAccess.rename_absolute(abs_target, abs_bak)
		if bak_err == OK:
			rename_err = DirAccess.rename_absolute(abs_tmp, abs_target)
			if rename_err == OK:
				_cleanup_file(abs_bak)
			else:
				# Roll back previous save if replacement failed.
				DirAccess.rename_absolute(abs_bak, abs_target)
		else:
			var rm_err := DirAccess.remove_absolute(abs_target)
			if rm_err != OK:
				push_warning("SaveManager: failed removing old save before rename (err=%d)" % rm_err)
			rename_err = DirAccess.rename_absolute(abs_tmp, abs_target)

	if rename_err != OK:
		_cleanup_file(abs_tmp)
		var reason := "Failed to rename %s to %s (err=%d)" % [tmp_path, path, rename_err]
		push_error("SaveManager: " + reason)
		save_failed.emit(path, reason)
		return false

	save_completed.emit(path)
	return true


func load_data(path: String = SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("SaveManager: failed to open %s for reading (err=%d)" % [path, FileAccess.get_open_error()])
		return {}

	var content := file.get_as_text()
	file.close()

	var json := JSON.new()
	var err := json.parse(content)
	if err != OK:
		push_error("SaveManager: JSON parse error in %s at line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}

	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("SaveManager: root JSON must be a Dictionary in %s" % path)
		return {}

	load_completed.emit(path)
	return json.data


func delete_save(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var abs_target := ProjectSettings.globalize_path(path)
	var err := DirAccess.remove_absolute(abs_target)
	if err != OK:
		push_error("SaveManager: failed to delete %s (err=%d)" % [path, err])
		return false
	return true


func _cleanup_file(abs_path: String) -> void:
	if FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)
