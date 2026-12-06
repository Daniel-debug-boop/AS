extends Node
class_name ASSaveService
## Versioned JSON envelope with SHA-256 integrity, bounded payloads, atomic replacement and backup recovery.
## Subsystems must export JSON-safe dictionaries; never deserialize arbitrary objects from saves.

signal save_written(path: String)
signal save_failed(reason: String)
signal save_loaded(path: String)
signal load_failed(reason: String)
signal backup_recovered(primary_reason: String)

const CURRENT_VERSION := 2
const MAX_SAVE_BYTES := 16 * 1024 * 1024
const MAX_NESTING_DEPTH := 32

@export var save_path := "user://profile_01.json"


func write_save(subsystems: Dictionary) -> bool:
	if not _is_json_safe(subsystems, 0):
		save_failed.emit("Save payload contains a non-JSON value or exceeds the nesting limit.")
		return false
	var payload_text := JSON.stringify(subsystems)
	var checksum := _checksum(payload_text)
	if checksum.is_empty():
		save_failed.emit("Could not calculate save integrity checksum.")
		return false
	var envelope := {
		"format": "as_save",
		"version": CURRENT_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"checksum_sha256": checksum,
		"subsystems_json": payload_text
	}
	var serialized := JSON.stringify(envelope, "\t")
	if serialized.to_utf8_buffer().size() > MAX_SAVE_BYTES:
		save_failed.emit("Save payload exceeds the maximum allowed size.")
		return false
	var absolute_final := ProjectSettings.globalize_path(save_path)
	var parent_directory := absolute_final.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent_directory):
		var directory_error := DirAccess.make_dir_recursive_absolute(parent_directory)
		if directory_error != OK:
			save_failed.emit("Could not create save directory (error %d)." % directory_error)
			return false

	var temporary_path := save_path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		save_failed.emit("Cannot open temporary save file (error %d)." % FileAccess.get_open_error())
		return false
	file.store_string(serialized)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path))
		save_failed.emit("Could not flush save data (error %d)." % write_error)
		return false

	var absolute_tmp := ProjectSettings.globalize_path(temporary_path)
	var backup_path := save_path + ".bak"
	var absolute_backup := ProjectSettings.globalize_path(backup_path)
	var moved_previous := false
	if FileAccess.file_exists(save_path):
		if FileAccess.file_exists(backup_path):
			var remove_error := DirAccess.remove_absolute(absolute_backup)
			if remove_error != OK:
				DirAccess.remove_absolute(absolute_tmp)
				save_failed.emit("Could not remove previous backup (error %d)." % remove_error)
				return false
		var rotate_error := DirAccess.rename_absolute(absolute_final, absolute_backup)
		if rotate_error != OK:
			DirAccess.remove_absolute(absolute_tmp)
			save_failed.emit("Could not rotate previous save (error %d)." % rotate_error)
			return false
		moved_previous = true

	var commit_error := DirAccess.rename_absolute(absolute_tmp, absolute_final)
	if commit_error != OK:
		var restore_error := OK
		if moved_previous:
			restore_error = DirAccess.rename_absolute(absolute_backup, absolute_final)
		DirAccess.remove_absolute(absolute_tmp)
		save_failed.emit("Could not commit save file (error %d, rollback %d)." % [commit_error, restore_error])
		return false
	save_written.emit(save_path)
	return true


func read_save() -> Dictionary:
	var primary := _read_save_file(save_path)
	if bool(primary.get("ok", false)):
		save_loaded.emit(save_path)
		return primary["subsystems"].duplicate(true)

	var backup_path := save_path + ".bak"
	if FileAccess.file_exists(backup_path):
		var backup := _read_save_file(backup_path)
		if bool(backup.get("ok", false)):
			backup_recovered.emit(str(primary.get("reason", "primary_invalid")))
			save_loaded.emit(backup_path)
			return backup["subsystems"].duplicate(true)

	load_failed.emit(str(primary.get("reason", "Save file is invalid.")))
	return {}


func _read_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "Save file does not exist: " + path}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "reason": "Cannot open save file: " + path}
	if file.get_length() <= 0 or file.get_length() > MAX_SAVE_BYTES:
		file.close()
		return {"ok": false, "reason": "Save file is empty or exceeds the size limit."}
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK:
		return {"ok": false, "reason": "Save envelope JSON is invalid: " + parser.get_error_message()}
	var parsed: Variant = parser.data
	if typeof(parsed) != TYPE_DICTIONARY or parsed.get("format", "") != "as_save":
		return {"ok": false, "reason": "Save envelope is invalid."}
	var version := int(parsed.get("version", 0))
	if version == 1:
		var legacy = parsed.get("subsystems", null)
		if typeof(legacy) != TYPE_DICTIONARY or not _is_json_safe(legacy, 0):
			return {"ok": false, "reason": "Legacy save payload is invalid."}
		return {"ok": true, "version": CURRENT_VERSION, "subsystems": legacy.duplicate(true), "migrated_from": 1}
	if version != CURRENT_VERSION:
		return {"ok": false, "reason": "Unsupported save version %d." % version}

	var payload_text := ""
	var subsystems: Variant = null
	if typeof(parsed.get("subsystems_json", null)) == TYPE_STRING:
		payload_text = str(parsed["subsystems_json"])
		var payload_parser := JSON.new()
		var payload_error := payload_parser.parse(payload_text)
		if payload_error != OK:
			return {"ok": false, "reason": "Save subsystem JSON is invalid."}
		subsystems = payload_parser.data
	else:
		# Read the earlier v2 object envelope for forward compatibility with pre-release test builds.
		subsystems = parsed.get("subsystems", null)
		payload_text = JSON.stringify(subsystems)
	if typeof(subsystems) != TYPE_DICTIONARY or not _is_json_safe(subsystems, 0):
		return {"ok": false, "reason": "Save subsystem payload is invalid."}
	var expected_checksum := str(parsed.get("checksum_sha256", ""))
	if expected_checksum.is_empty() or expected_checksum != _checksum(payload_text):
		return {"ok": false, "reason": "Save checksum does not match."}
	return {"ok": true, "version": CURRENT_VERSION, "subsystems": subsystems.duplicate(true)}


func _checksum(payload_text: String) -> String:
	var context := HashingContext.new()
	var start_error := context.start(HashingContext.HASH_SHA256)
	if start_error != OK:
		return ""
	context.update(payload_text.to_utf8_buffer())
	return context.finish().hex_encode()


func _is_json_safe(value: Variant, depth: int) -> bool:
	if depth > MAX_NESTING_DEPTH:
		return false
	var value_type := typeof(value)
	if value_type == TYPE_NIL or value_type == TYPE_BOOL or value_type == TYPE_INT or value_type == TYPE_STRING:
		return true
	if value_type == TYPE_FLOAT:
		return is_finite(value)
	if value_type == TYPE_ARRAY:
		for item in value:
			if not _is_json_safe(item, depth + 1):
				return false
		return true
	if value_type == TYPE_DICTIONARY:
		for key in value:
			if typeof(key) != TYPE_STRING or not _is_json_safe(value[key], depth + 1):
				return false
		return true
	return false
