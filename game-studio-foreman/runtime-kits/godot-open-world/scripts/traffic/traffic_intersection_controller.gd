extends Node
class_name ASTrafficIntersectionController
## Timed signal phases plus exclusive movement reservations.
## The route graph must be validated before configure() is called.

signal aspect_changed(aspect: String, phase_id: String)
signal movement_granted(vehicle_id: String, movement_id: String)
signal movement_denied(vehicle_id: String, movement_id: String, reason: String)
signal pedestrian_request_changed(pending: bool)

enum Aspect { ALL_RED, GREEN, YELLOW, WALK }

@export_range(0.1, 10.0, 0.1) var yellow_duration_s := 2.0
@export_range(0.1, 10.0, 0.1) var all_red_duration_s := 1.0
@export_range(1.0, 30.0, 0.5) var pedestrian_walk_duration_s := 7.0

var _intersection_id := ""
var _movements: Dictionary = {}
var _phases: Array[Dictionary] = []
var _reservations: Dictionary = {}
var _current_phase_index := -1
var _aspect := Aspect.ALL_RED
var _time_left := 0.0
var _pedestrian_pending := false


func configure(definition: Dictionary) -> bool:
	var intersection_id := str(definition.get("id", "")).strip_edges()
	var raw_movements = definition.get("movements", [])
	var raw_phases = definition.get("phases", [])
	if intersection_id.is_empty() or typeof(raw_movements) != TYPE_ARRAY or raw_movements.is_empty() or typeof(raw_phases) != TYPE_ARRAY or raw_phases.is_empty():
		push_error("ASTrafficIntersectionController: invalid intersection definition.")
		return false
	var movements: Dictionary = {}
	for item in raw_movements:
		if typeof(item) != TYPE_DICTIONARY:
			return false
		var movement_id := str(item.get("id", "")).strip_edges()
		var conflicts = item.get("conflicts", [])
		if movement_id.is_empty() or movements.has(movement_id) or typeof(conflicts) != TYPE_ARRAY:
			return false
		var conflict_ids := PackedStringArray()
		for conflict_id in conflicts:
			var key := str(conflict_id)
			if key.is_empty() or key == movement_id or conflict_ids.has(key):
				return false
			conflict_ids.append(key)
		movements[movement_id] = {
			"conflicts": conflict_ids,
			"from_lane": str(item.get("from_lane", "")),
			"to_lane": str(item.get("to_lane", ""))
		}
	for movement_id in movements:
		for conflict_id in movements[movement_id]["conflicts"]:
			if not movements.has(conflict_id) or not movements[conflict_id]["conflicts"].has(str(movement_id)):
				push_error("ASTrafficIntersectionController: conflict graph must be symmetric.")
				return false

	var phases: Array[Dictionary] = []
	var phase_ids: Dictionary = {}
	for item in raw_phases:
		if typeof(item) != TYPE_DICTIONARY:
			return false
		var phase_id := str(item.get("id", "")).strip_edges()
		var duration := float(item.get("duration_s", 0.0))
		var green = item.get("green_movements", [])
		if phase_id.is_empty() or phase_ids.has(phase_id) or not is_finite(duration) or duration < 1.0 or typeof(green) != TYPE_ARRAY or green.is_empty():
			return false
		phase_ids[phase_id] = true
		var phase_movements := PackedStringArray()
		for movement_id in green:
			var key := str(movement_id)
			if not movements.has(key) or phase_movements.has(key):
				return false
			phase_movements.append(key)
		for first_index in range(phase_movements.size()):
			for second_index in range(first_index + 1, phase_movements.size()):
				if movements[phase_movements[first_index]]["conflicts"].has(phase_movements[second_index]):
					push_error("ASTrafficIntersectionController: conflicting movements share phase " + phase_id)
					return false
		phases.append({"id": phase_id, "duration_s": duration, "green_movements": phase_movements})

	_intersection_id = intersection_id
	_movements = movements
	_phases = phases
	_reservations.clear()
	_pedestrian_pending = false
	_current_phase_index = -1
	_aspect = Aspect.ALL_RED
	_time_left = all_red_duration_s
	_start_next_phase()
	return true


func _process(delta: float) -> void:
	advance_time(delta)


func advance_time(delta: float) -> void:
	if _phases.is_empty() or not is_finite(delta) or delta < 0.0:
		return
	_time_left = maxf(0.0, _time_left - delta)
	match _aspect:
		Aspect.GREEN:
			if _time_left <= 0.0:
				_set_aspect(Aspect.YELLOW)
				_time_left = yellow_duration_s
		Aspect.YELLOW:
			if _time_left <= 0.0:
				_set_aspect(Aspect.ALL_RED)
				_time_left = all_red_duration_s
		Aspect.ALL_RED:
			if _time_left <= 0.0 and _reservations.is_empty():
				if _pedestrian_pending:
					_set_aspect(Aspect.WALK)
					_time_left = pedestrian_walk_duration_s
				else:
					_start_next_phase()
		Aspect.WALK:
			if _time_left <= 0.0:
				_pedestrian_pending = false
				pedestrian_request_changed.emit(false)
				_set_aspect(Aspect.ALL_RED)
				_time_left = all_red_duration_s


func request_entry(vehicle_id: String, movement_id: String) -> bool:
	if vehicle_id.is_empty() or not _movements.has(movement_id):
		movement_denied.emit(vehicle_id, movement_id, "unknown_actor_or_movement")
		return false
	if _reservations.has(vehicle_id):
		return str(_reservations[vehicle_id]) == movement_id
	if _aspect != Aspect.GREEN or _current_phase_index < 0:
		movement_denied.emit(vehicle_id, movement_id, "signal_not_green")
		return false
	var green: PackedStringArray = _phases[_current_phase_index]["green_movements"]
	if not green.has(movement_id):
		movement_denied.emit(vehicle_id, movement_id, "movement_not_permitted")
		return false
	for reserved_vehicle in _reservations:
		var reserved_movement := str(_reservations[reserved_vehicle])
		if _movements[movement_id]["conflicts"].has(reserved_movement) or _movements[reserved_movement]["conflicts"].has(movement_id):
			movement_denied.emit(vehicle_id, movement_id, "conflicting_movement_reserved")
			return false
	_reservations[vehicle_id] = movement_id
	movement_granted.emit(vehicle_id, movement_id)
	return true


func release_exit(vehicle_id: String) -> void:
	_reservations.erase(vehicle_id)


func request_pedestrian_crossing() -> void:
	if _pedestrian_pending or _aspect == Aspect.WALK:
		return
	_pedestrian_pending = true
	pedestrian_request_changed.emit(true)


func is_pedestrian_walk_active() -> bool:
	return _aspect == Aspect.WALK


func get_aspect_name() -> String:
	return Aspect.keys()[_aspect].to_lower()


func get_active_phase_id() -> String:
	if _current_phase_index < 0:
		return ""
	return str(_phases[_current_phase_index]["id"])


func get_reservation_count() -> int:
	return _reservations.size()


func _start_next_phase() -> void:
	if _phases.is_empty():
		return
	_current_phase_index = (_current_phase_index + 1) % _phases.size()
	_set_aspect(Aspect.GREEN)
	_time_left = maxf(float(_phases[_current_phase_index]["duration_s"]), 1.0)


func _set_aspect(next_aspect: Aspect) -> void:
	_aspect = next_aspect
	aspect_changed.emit(get_aspect_name(), get_active_phase_id())
