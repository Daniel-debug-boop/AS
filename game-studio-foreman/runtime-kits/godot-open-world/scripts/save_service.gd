extends Node
class_name ASSaveService
## Versioned JSON envelope. Game systems contribute dictionaries under stable subsystem IDs.

signal save_written(path: String)
signal save_failed(reason: String)
signal save_loaded(path: String)
signal load_failed(reason: String)

const CURRENT_VERSION := 1
@export var save_path := "user://profile_01.json"


func write_save(subsystems: Dictionary) -> bool:
    var envelope := {
        "format": "as_save",
        "version": CURRENT_VERSION,
        "saved_at_unix": int(Time.get_unix_time_from_system()),
        "subsystems": subsystems.duplicate(true)
    }
    var temporary_path := save_path + ".tmp"
    var file := FileAccess.open(temporary_path, FileAccess.WRITE)
    if file == null:
        save_failed.emit("Cannot open temporary save file (error %d)." % FileAccess.get_open_error())
        return false
    file.store_string(JSON.stringify(envelope, "\t"))
    file.flush()
    file.close()
    var absolute_tmp := ProjectSettings.globalize_path(temporary_path)
    var absolute_final := ProjectSettings.globalize_path(save_path)
    if FileAccess.file_exists(save_path):
        var backup_path := save_path + ".bak"
        if FileAccess.file_exists(backup_path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path))
        var backup_error := DirAccess.rename_absolute(absolute_final, ProjectSettings.globalize_path(backup_path))
        if backup_error != OK:
            save_failed.emit("Could not rotate previous save (error %d)." % backup_error)
            return false
    var rename_error := DirAccess.rename_absolute(absolute_tmp, absolute_final)
    if rename_error != OK:
        save_failed.emit("Could not commit save file (error %d)." % rename_error)
        return false
    save_written.emit(save_path)
    return true


func read_save() -> Dictionary:
    if not FileAccess.file_exists(save_path):
        load_failed.emit("Save file does not exist.")
        return {}
    var file := FileAccess.open(save_path, FileAccess.READ)
    if file == null:
        load_failed.emit("Cannot open save file.")
        return {}
    var data = JSON.parse_string(file.get_as_text())
    if typeof(data) != TYPE_DICTIONARY or data.get("format", "") != "as_save":
        load_failed.emit("Save envelope is invalid.")
        return {}
    var version := int(data.get("version", 0))
    if version != CURRENT_VERSION:
        load_failed.emit("Unsupported save version %d." % version)
        return {}
    if typeof(data.get("subsystems", null)) != TYPE_DICTIONARY:
        load_failed.emit("Save subsystem payload is invalid.")
        return {}
    save_loaded.emit(save_path)
    return data["subsystems"].duplicate(true)
