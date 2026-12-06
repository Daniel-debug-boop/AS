extends Node
class_name ASMissionDirector
## Data-driven mission state machine with validated save import and stable IDs.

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
	if typeof(missions) != TYPE_ARRAY or missions.is_empty():
		return false
	var parsed: Dictionary = {}
	for mission in missions:
		if typeof(mission) != TYPE_DICTIONARY:
			return false
		var mission_id := str(mission.get("id", "")).strip_edges()
		var objectives = mission.get("objectives", [])
		if mission_id.is_empty() or parsed.has(mission_id) or typeof(objectives) != TYPE_ARRAY or objectives.is_empty():
			push_error("Mission needs a unique ID and at least one objective.")
			return false
		var seen: Dictionary = {}
		for objective in objectives:
			if typeof(objective) != TYPE_DICTIONARY:
				return false
			var objective_id := str(objective.get("id", "")).strip_edges()
			if objective_id.is_empty() or seen.has(objective_id):
				push_error("Objective IDs must be unique within each mission.")
				return false
			seen[objective_id] = true
		parsed[mission_id] = mission.duplicate(true)
	_missions = parsed
	_states.clear()
	_objectives.clear()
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
	if typeof(data.get("version", null)) != TYPE_INT or int(data["version"]) != 1:
		return false
	var raw_states = data.get("states", {})
	var raw_objectives = data.get("objectives", {})
	if typeof(raw_states) != TYPE_DICTIONARY or typeof(raw_objectives) != TYPE_DICTIONARY:
		return false

	var next_states: Dictionary = {}
	for mission_id in raw_states:
		if typeof(mission_id) != TYPE_STRING or not _missions.has(mission_id):
			return false
		var state = raw_states[mission_id]
		if typeof(state) != TYPE_INT or state < MissionState.INACTIVE or state > MissionState.FAILED:
			return false
		next_states[mission_id] = state

	var next_objectives: Dictionary = {}
	for mission_id in raw_objectives:
		if typeof(mission_id) != TYPE_STRING or not _missions.has(mission_id):
			return false
		if typeof(raw_objectives[mission_id]) != TYPE_DICTIONARY:
			return false
		var known_ids: Dictionary = {}
		var mission: Dictionary = _missions[mission_id]
		for objective in mission["objectives"]:
			known_ids[str(objective["id"])] = true
		var completed: Dictionary = {}
		for objective_id in raw_objectives[mission_id]:
			var done_value = raw_objectives[mission_id][objective_id]
			if typeof(objective_id) != TYPE_STRING or not known_ids.has(objective_id) or typeof(done_value) != TYPE_BOOL or not done_value:
				return false
			completed[objective_id] = true
		next_objectives[mission_id] = completed

	for mission_id in next_states:
		var state := int(next_states[mission_id])
		var done: Dictionary = next_objectives.get(mission_id, {})
		var total_objectives: int = _missions[mission_id]["objectives"].size()
		if state == MissionState.INACTIVE and not done.is_empty():
			return false
		if state == MissionState.COMPLETED and done.size() != total_objectives:
			return false
		if (state == MissionState.ACTIVE or state == MissionState.FAILED) and done.size() >= total_objectives:
			return false
		if not next_objectives.has(mission_id):
			next_objectives[mission_id] = {}
	for mission_id in next_objectives:
		if int(next_states.get(mission_id, MissionState.INACTIVE)) == MissionState.INACTIVE and not next_objectives[mission_id].is_empty():
			return false

	_states = next_states
	_objectives = next_objectives
	return true
