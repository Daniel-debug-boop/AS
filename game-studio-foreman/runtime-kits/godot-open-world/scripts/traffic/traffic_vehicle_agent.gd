extends VehicleBody3D
class_name ASTrafficVehicleAgent
## Lane-following traffic vehicle. VehicleBody3D still owns the physical simulation.

@export_range(0.0, 1.0, 0.01) var steering_gain := 0.8
@export_range(0.1, 20.0, 0.1) var look_ahead_m := 7.0
@export_range(1.0, 30.0, 0.5) var stop_line_distance_m := 9.0
@export_range(1.0, 30.0, 0.5) var intersection_clear_distance_m := 10.0
@export var max_engine_force := 1100.0
@export var max_brake_force := 45.0
@export var acceleration_gain := 180.0
@export var brake_gain := 8.0
@export var max_steer_radians := 0.45

var _graph: ASTrafficRouteGraph
var _controllers: Dictionary = {}
var _intersection_controller: ASTrafficIntersectionController
var _reservation_controller: ASTrafficIntersectionController
var _lane_id := ""
var _lane_progress := 0.0
var _rng := RandomNumberGenerator.new()
var _next_lane_id := ""
var _movement_id := ""
var _movement_requires_control := false
var _reservation_active := false
var _has_crossed_intersection := false
var _decision_interval := 0.05
var _decision_time := 0.0
var _vehicle_key := ""


func _ready() -> void:
	_vehicle_key = str(get_instance_id())


func configure(graph: ASTrafficRouteGraph, lane_id: String, start_distance_m: float = 0.0, random_seed: int = 1) -> bool:
	if graph == null or graph.get_lane(lane_id).is_empty():
		return false
	_graph = graph
	_lane_id = lane_id
	_lane_progress = maxf(0.0, start_distance_m)
	_rng.seed = random_seed
	var point := _graph.get_point_on_lane(_lane_id, _lane_progress)
	var ahead := _graph.get_point_on_lane(_lane_id, _lane_progress + 2.0)
	global_position = point
	var direction := ahead - point
	if direction.length_squared() > 0.001:
		look_at(point + direction.normalized(), Vector3.UP)
	return true


func set_intersection_controllers(controllers: Dictionary) -> void:
	_controllers = controllers.duplicate()


func set_simulation_lod(tier: int) -> void:
	_decision_interval = 0.05 if clampi(tier, 0, 1) == 0 else 0.2


func release_intersection_reservation() -> void:
	if _reservation_active and is_instance_valid(_reservation_controller):
		_reservation_controller.release_exit(_vehicle_key)
	_reservation_active = false
	_has_crossed_intersection = false
	_reservation_controller = null


func _physics_process(delta: float) -> void:
	if _graph == null or _lane_id.is_empty():
		_apply_brakes()
		return
	_lane_progress += maxf(0.0, linear_velocity.length()) * delta
	if _reservation_active and _has_crossed_intersection and _lane_progress >= intersection_clear_distance_m:
		release_intersection_reservation()

	var lane: Dictionary = _graph.get_lane(_lane_id)
	if lane.is_empty():
		_apply_brakes()
		return
	var lane_length := _graph.get_lane_length(_lane_id)
	var remaining := lane_length - _lane_progress
	if remaining <= stop_line_distance_m:
		_select_next_lane()
		if not _obtain_intersection_permission():
			_apply_brakes()
			return
	if _lane_progress >= lane_length:
		if not _transition_to_next_lane(_lane_progress - lane_length):
			_apply_brakes()
			return
		lane = _graph.get_lane(_lane_id)
		lane_length = _graph.get_lane_length(_lane_id)
		if _reservation_active and _lane_progress >= intersection_clear_distance_m:
			release_intersection_reservation()
	_decision_time -= delta
	if _decision_time <= 0.0:
		_decision_time = _decision_interval
		_update_steering(lane_length)
	_update_speed_control(float(lane["speed_limit_kph"]) / 3.6)


func _select_next_lane() -> void:
	if not _next_lane_id.is_empty():
		return
	var successors := _graph.get_successors(_lane_id)
	if successors.is_empty():
		return
	_next_lane_id = successors[_rng.randi_range(0, successors.size() - 1)]
	var lane := _graph.get_lane(_lane_id)
	_movement_id = str(lane.get("movements_by_successor", {}).get(_next_lane_id, ""))
	var intersection_id := _graph.get_intersection_id_for_movement(_movement_id)
	_movement_requires_control = not intersection_id.is_empty()
	_intersection_controller = _controllers.get(intersection_id) as ASTrafficIntersectionController


func _transition_to_next_lane(distance_into_next: float) -> bool:
	_select_next_lane()
	if _next_lane_id.is_empty() or not _obtain_intersection_permission():
		return false
	_lane_id = _next_lane_id
	_next_lane_id = ""
	_lane_progress = maxf(0.0, distance_into_next)
	_has_crossed_intersection = _reservation_active
	return true


func _obtain_intersection_permission() -> bool:
	if not _movement_requires_control:
		return true
	if not is_instance_valid(_intersection_controller):
		return false
	if _reservation_active:
		return true
	if not _intersection_controller.request_entry(_vehicle_key, _movement_id):
		return false
	_reservation_controller = _intersection_controller
	_reservation_active = true
	return true


func _update_steering(lane_length: float) -> void:
	var target_distance := minf(_lane_progress + look_ahead_m, lane_length)
	var target_position := _graph.get_point_on_lane(_lane_id, target_distance)
	if target_distance >= lane_length - 0.25 and not _next_lane_id.is_empty():
		target_position = _graph.get_point_on_lane(_next_lane_id, minf(look_ahead_m, _graph.get_lane_length(_next_lane_id)))
	var local_target := to_local(target_position)
	if local_target.length_squared() < 0.001:
		return
	var angle := atan2(local_target.x, -local_target.z)
	steering = clampf(angle / maxf(max_steer_radians, 0.01), -1.0, 1.0) * steering_gain * max_steer_radians


func _update_speed_control(lane_limit_mps: float) -> void:
	var difference := maxf(0.0, lane_limit_mps) - linear_velocity.length()
	engine_force = clampf(difference * acceleration_gain, 0.0, max_engine_force)
	brake = clampf(-difference * brake_gain, 0.0, max_brake_force)


func _apply_brakes() -> void:
	engine_force = 0.0
	brake = max_brake_force
	steering = move_toward(steering, 0.0, 0.04)


func _exit_tree() -> void:
	release_intersection_reservation()
