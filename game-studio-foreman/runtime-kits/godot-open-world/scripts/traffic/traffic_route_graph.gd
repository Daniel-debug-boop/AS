extends RefCounted
class_name ASTrafficRouteGraph
## Validated lane graph loaded from a versioned JSON manifest.
## Lane coordinates are local to the traffic world's origin and use Godot metres.

var _lanes: Dictionary = {}
var _intersections: Dictionary = {}
var _movement_to_intersection: Dictionary = {}


func load_from_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_error("ASTrafficRouteGraph: manifest not found: " + path)
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("ASTrafficRouteGraph: cannot open manifest: " + path)
		return false
	return load_from_dictionary(JSON.parse_string(file.get_as_text()))


func load_from_dictionary(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != 1:
		return _invalid("Expected a version 1 object.")
	var source_lanes = data.get("lanes", [])
	var source_intersections = data.get("intersections", [])
	if typeof(source_lanes) != TYPE_ARRAY or typeof(source_intersections) != TYPE_ARRAY:
		return _invalid("lanes and intersections must be arrays.")
	var parsed_lanes: Dictionary = {}
	var parsed_intersections: Dictionary = {}
	var movement_to_intersection: Dictionary = {}
	var movement_records: Dictionary = {}
	var controlled_from_lanes: Dictionary = {}

	for raw_lane in source_lanes:
		if typeof(raw_lane) != TYPE_DICTIONARY:
			return _invalid("Every lane must be an object.")
		var lane_id := str(raw_lane.get("id", "")).strip_edges()
		var raw_points = raw_lane.get("points", [])
		var raw_successors = raw_lane.get("successors", [])
		var speed := float(raw_lane.get("speed_limit_kph", 0.0))
		if lane_id.is_empty() or parsed_lanes.has(lane_id):
			return _invalid("Lane IDs must be non-empty and unique: " + lane_id)
		if typeof(raw_points) != TYPE_ARRAY or raw_points.size() < 2:
			return _invalid("Lane needs at least two points: " + lane_id)
		if typeof(raw_successors) != TYPE_ARRAY or speed <= 0.0 or speed > 180.0:
			return _invalid("Lane speed or successors are invalid: " + lane_id)
		var points := PackedVector3Array()
		for raw_point in raw_points:
			if typeof(raw_point) != TYPE_ARRAY or raw_point.size() != 3:
				return _invalid("Lane points must be [x, y, z] triples: " + lane_id)
			for component in raw_point:
				if not _is_number(component):
					return _invalid("Lane coordinates must be numeric: " + lane_id)
			points.append(Vector3(float(raw_point[0]), float(raw_point[1]), float(raw_point[2])))
		var successors := PackedStringArray()
		for successor in raw_successors:
			var successor_id := str(successor).strip_edges()
			if successor_id.is_empty() or successors.has(successor_id):
				return _invalid("Successor IDs must be non-empty and unique: " + lane_id)
			successors.append(successor_id)
		var movement_map: Dictionary = {}
		var raw_movements = raw_lane.get("movements_by_successor", {})
		if typeof(raw_movements) != TYPE_DICTIONARY:
			return _invalid("movements_by_successor must be an object: " + lane_id)
		for destination in raw_movements:
			movement_map[str(destination)] = str(raw_movements[destination])
		parsed_lanes[lane_id] = {
			"points": points,
			"successors": successors,
			"speed_limit_kph": speed,
			"movements_by_successor": movement_map
		}

	for lane_id in parsed_lanes:
		var lane: Dictionary = parsed_lanes[lane_id]
		for successor_id in lane["successors"]:
			if not parsed_lanes.has(successor_id):
				return _invalid("Unknown successor %s referenced by %s." % [successor_id, lane_id])
		for destination in lane["movements_by_successor"]:
			if not lane["successors"].has(str(destination)) or str(lane["movements_by_successor"][destination]).is_empty():
				return _invalid("Movement mapping must reference a real successor and non-empty movement: " + lane_id)

	for raw_intersection in source_intersections:
		if typeof(raw_intersection) != TYPE_DICTIONARY:
			return _invalid("Every intersection must be an object.")
		var intersection_id := str(raw_intersection.get("id", "")).strip_edges()
		var movements = raw_intersection.get("movements", [])
		var phases = raw_intersection.get("phases", [])
		if intersection_id.is_empty() or parsed_intersections.has(intersection_id):
			return _invalid("Intersection IDs must be non-empty and unique.")
		if typeof(movements) != TYPE_ARRAY or typeof(phases) != TYPE_ARRAY or movements.is_empty() or phases.is_empty():
			return _invalid("Intersection needs movement and phase arrays: " + intersection_id)
		var movement_ids: Dictionary = {}
		var local_movement_records: Dictionary = {}
		for movement in movements:
			if typeof(movement) != TYPE_DICTIONARY:
				return _invalid("Intersection movement must be an object: " + intersection_id)
			var movement_id := str(movement.get("id", ""))
			var from_lane := str(movement.get("from_lane", ""))
			var to_lane := str(movement.get("to_lane", ""))
			var conflicts = movement.get("conflicts", [])
			if movement_id.is_empty() or movement_ids.has(movement_id) or movement_records.has(movement_id) or not parsed_lanes.has(from_lane) or not parsed_lanes.has(to_lane) or typeof(conflicts) != TYPE_ARRAY:
				return _invalid("Invalid or duplicate movement in intersection: " + intersection_id)
			var from_record: Dictionary = parsed_lanes[from_lane]
			if not from_record["successors"].has(to_lane):
				return _invalid("Intersection movement destination is not a successor lane: " + movement_id)
			if str(from_record["movements_by_successor"].get(to_lane, "")) != movement_id:
				return _invalid("Lane successor movement mapping does not match intersection movement: " + movement_id)
			var unique_conflicts: Dictionary = {}
			for conflict_id in conflicts:
				var key := str(conflict_id)
				if key.is_empty() or unique_conflicts.has(key):
					return _invalid("Movement conflict IDs must be non-empty and unique: " + movement_id)
				unique_conflicts[key] = true
			movement_ids[movement_id] = true
			local_movement_records[movement_id] = movement
			movement_records[movement_id] = movement
			movement_to_intersection[movement_id] = intersection_id
			controlled_from_lanes[from_lane] = true
		for movement_id in local_movement_records:
			var movement: Dictionary = local_movement_records[movement_id]
			for conflict_id in movement.get("conflicts", []):
				var conflict_key := str(conflict_id)
				if not local_movement_records.has(conflict_key) or conflict_key == str(movement_id):
					return _invalid("Movement conflict refers to an unknown or identical movement.")
				var conflict_record: Dictionary = local_movement_records[conflict_key]
				if not conflict_record.get("conflicts", []).has(str(movement_id)):
					return _invalid("Conflict relationships must be symmetric: " + str(movement_id))
		var phase_ids: Dictionary = {}
		for phase in phases:
			if typeof(phase) != TYPE_DICTIONARY:
				return _invalid("Intersection phase must be an object: " + intersection_id)
			var phase_id := str(phase.get("id", ""))
			var duration := float(phase.get("duration_s", 0.0))
			var green = phase.get("green_movements", [])
			if phase_id.is_empty() or phase_ids.has(phase_id) or duration < 1.0 or typeof(green) != TYPE_ARRAY or green.is_empty():
				return _invalid("Invalid traffic phase: " + intersection_id)
			phase_ids[phase_id] = true
			var green_set: Dictionary = {}
			for movement_id in green:
				var key := str(movement_id)
				if not movement_ids.has(key) or green_set.has(key):
					return _invalid("Traffic phase contains an unknown or duplicate movement: " + phase_id)
				green_set[key] = true
			for first_id in green_set:
				for second_id in green_set:
					if first_id != second_id and local_movement_records[first_id]["conflicts"].has(second_id):
						return _invalid("A traffic phase enables conflicting movements: " + phase_id)
		parsed_intersections[intersection_id] = raw_intersection.duplicate(true)

	for lane_id in parsed_lanes:
		var lane: Dictionary = parsed_lanes[lane_id]
		if controlled_from_lanes.has(lane_id):
			for successor_id in lane["successors"]:
				if not lane["movements_by_successor"].has(str(successor_id)):
					return _invalid("Controlled approach has an unmapped successor: %s -> %s" % [lane_id, successor_id])
		for destination in lane["movements_by_successor"]:
			var movement_id := str(lane["movements_by_successor"][destination])
			if not movement_records.has(movement_id):
				return _invalid("Lane references a movement absent from all intersections: " + movement_id)
			var movement: Dictionary = movement_records[movement_id]
			if str(movement["from_lane"]) != str(lane_id) or str(movement["to_lane"]) != str(destination):
				return _invalid("Movement mapping points to a different lane pair: " + movement_id)

	_lanes = parsed_lanes
	_intersections = parsed_intersections
	_movement_to_intersection = movement_to_intersection
	return true


func get_lane_ids() -> PackedStringArray:
	var result := PackedStringArray()
	for lane_id in _lanes:
		result.append(str(lane_id))
	result.sort()
	return result


func get_intersection_ids() -> PackedStringArray:
	var result := PackedStringArray()
	for intersection_id in _intersections:
		result.append(str(intersection_id))
	result.sort()
	return result


func get_lane(lane_id: String) -> Dictionary:
	if not _lanes.has(lane_id):
		return {}
	return (_lanes[lane_id] as Dictionary).duplicate(true)


func get_intersection(intersection_id: String) -> Dictionary:
	if not _intersections.has(intersection_id):
		return {}
	return (_intersections[intersection_id] as Dictionary).duplicate(true)


func get_intersection_id_for_movement(movement_id: String) -> String:
	return str(_movement_to_intersection.get(movement_id, ""))


func get_lane_length(lane_id: String) -> float:
	var lane := get_lane(lane_id)
	if lane.is_empty():
		return 0.0
	var points: PackedVector3Array = lane["points"]
	var total := 0.0
	for index in range(points.size() - 1):
		total += points[index].distance_to(points[index + 1])
	return total


func get_point_on_lane(lane_id: String, distance_m: float) -> Vector3:
	var lane := get_lane(lane_id)
	if lane.is_empty():
		return Vector3.ZERO
	var points: PackedVector3Array = lane["points"]
	var remaining := maxf(0.0, distance_m)
	for index in range(points.size() - 1):
		var segment_length := points[index].distance_to(points[index + 1])
		if remaining <= segment_length:
			if segment_length <= 0.0001:
				return points[index]
			return points[index].lerp(points[index + 1], remaining / segment_length)
		remaining -= segment_length
	return points[points.size() - 1]


func get_successors(lane_id: String) -> PackedStringArray:
	var lane := get_lane(lane_id)
	if lane.is_empty():
		return PackedStringArray()
	return lane["successors"]


func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func _invalid(message: String) -> bool:
	push_error("ASTrafficRouteGraph: " + message)
	return false
