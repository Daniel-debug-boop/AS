extends Node
class_name ASMissionDirector
## Data-driven mission state machine. Objective IDs are stable and saveable.

signal mission_started(mission_id: String)
signal objective_completed(mission_id: String, objective_id: String)
signal mission_completed(mission_id: String)
signal mission_failed(mission_id: String)
signal mission_state_changed(mission_id: String, state: String)

enum MissionState { INACTIVE, ACTIVE, COMPLETED, FAILED }

var _missions: Dictionary = {}
var _states: Dictionary = {}
var _objectives: Dictionary = {}


func load_manifest(path: String) -> bool:
    if not FileAccess.file_exists(path):
        push_error("Mission manifest not found: " + path)
        return false
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return false
    var data = JSON.parse_string(file.get_as_text())
    if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != 1:
        push_error("Mission manifest must be a version 1 JSON object.")
        return false
    var missions = data.get("missions", [])
    if typeof(missions) != TYPE_ARRAY:
        return false
    var parsed: Dictionary = {}
    for mission in missions:
        if typeof(mission) != TYPE_DICTIONARY:
            return false
        var mission_id := str(mission.get("id", ""))
        var objectives = mission.get("objectives", [])
        if mission_id.is_empty() or parsed.has(mission_id) or typeof(objectives) != TYPE_ARRAY or objectives.is_empty():
            push_error("Mission needs a unique ID and at least one objective.")
            return false
        var seen: Dictionary = {}
        for objective in objectives:
            if typeof(objective) != TYPE_DICTIONARY:
                return false
            var objective_id := str(objective.get("id", ""))
            if objective_id.is_empty() or seen.has(objective_id):
                push_error("Objective IDs must be unique within each mission.")
                return false
            seen[objective_id] = true
        parsed[mission_id] = mission
    _missions = parsed
    return true


func start_mission(mission_id: String) -> bool:
    if not _missions.has(mission_id) or _states.get(mission_id, MissionState.INACTIVE) != MissionState.INACTIVE:
        return false
    _states[mission_id] = MissionState.ACTIVE
    _objectives[mission_id] = {}
    mission_started.emit(mission_id)
    mission_state_changed.emit(mission_id, "active")
    return true


func complete_objective(mission_id: String, objective_id: String) -> bool:
    if _states.get(mission_id, MissionState.INACTIVE) != MissionState.ACTIVE:
        return false
    var mission: Dictionary = _missions[mission_id]
    var known := false
    for objective in mission["objectives"]:
        if str(objective["id"]) == objective_id:
            known = true
            break
    if not known:
        return false
    var done: Dictionary = _objectives.get(mission_id, {})
    if done.has(objective_id):
        return false
    done[objective_id] = true
    _objectives[mission_id] = done
    objective_completed.emit(mission_id, objective_id)
    if done.size() == mission["objectives"].size():
        _states[mission_id] = MissionState.COMPLETED
        mission_completed.emit(mission_id)
        mission_state_changed.emit(mission_id, "completed")
    return true


func fail_mission(mission_id: String) -> bool:
    if _states.get(mission_id, MissionState.INACTIVE) != MissionState.ACTIVE:
        return false
    _states[mission_id] = MissionState.FAILED
    mission_failed.emit(mission_id)
    mission_state_changed.emit(mission_id, "failed")
    return true


func export_state() -> Dictionary:
    return {"version": 1, "states": _states.duplicate(true), "objectives": _objectives.duplicate(true)}


func import_state(data: Dictionary) -> bool:
    if int(data.get("version", 0)) != 1:
        return false
    var states = data.get("states", {})
    var objectives = data.get("objectives", {})
    if typeof(states) != TYPE_DICTIONARY or typeof(objectives) != TYPE_DICTIONARY:
        return false
    for mission_id in states:
        if not _missions.has(mission_id):
            return false
    _states = states.duplicate(true)
    _objectives = objectives.duplicate(true)
    return true
