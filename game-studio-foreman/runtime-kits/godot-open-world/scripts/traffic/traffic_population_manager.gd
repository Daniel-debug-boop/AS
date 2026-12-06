extends Node3D
class_name ASTrafficPopulationManager
## Bounded, distance-aware traffic spawner. Vehicle rigid-body simulation remains engine-owned.

signal agent_spawned(agent: ASTrafficVehicleAgent)
signal agent_removed(agent_id: int)
signal traffic_error(message: String)

@export_file("*.json") var network_manifest_path := "res://data/traffic_network.json"
@export var focus_path: NodePath
@export var vehicle_scene: PackedScene
@export var intersection_controller_paths: Dictionary = {}
@export_range(1, 256, 1) var max_active_vehicles := 32
@export_range(10.0, 1000.0, 5.0) var spawn_radius_m := 180.0
@export_range(20.0, 1500.0, 5.0) var despawn_radius_m := 260.0
@export_range(1.0, 100.0, 1.0) var full_simulation_radius_m := 90.0
@export_range(1.0, 60.0, 0.5) var spawn_interval_s := 1.5
@export_range(1.0, 100.0, 1.0) var minimum_spawn_separation_m := 18.0
@export var random_seed := 81273

var _graph := ASTrafficRouteGraph.new()
var _focus: Node3D
var _agents: Dictionary = {}
var _controllers: Dictionary = {}
var _entry_lane_ids := PackedStringArray()
var _rng := RandomNumberGenerator.new()
var _spawn_timer := 0.0


func _ready() -> void:
	_rng.seed = random_seed
	_focus = get_node_or_null(focus_path) as Node3D
	if not vehicle_scene:
		traffic_error.emit("vehicle_scene is required.")
		set_physics_process(false)
		return
	if despawn_radius_m <= spawn_radius_m or full_simulation_radius_m >= spawn_radius_m:
		traffic_error.emit("Require despawn_radius > spawn_radius > full_simulation_radius.")
		set_physics_process(false)
		return
	if not _graph.load_from_file(network_manifest_path):
		traffic_error.emit("Traffic network manifest failed validation.")
		set_physics_process(false)
		return
	for intersection_id in _graph.get_intersection_ids():
		if not intersection_controller_paths.has(intersection_id):
			traffic_error.emit("No controller path configured for intersection: " + intersection_id)
			set_physics_process(false)
			return
		var controller_path := NodePath(str(intersection_controller_paths[intersection_id]))
		var controller := get_node_or_null(controller_path) as ASTrafficIntersectionController
		if controller == null or not controller.configure(_graph.get_intersection(intersection_id)):
			traffic_error.emit("Missing or invalid controller for intersection: " + intersection_id)
			set_physics_process(false)
			return
		_controllers[intersection_id] = controller
	for intersection_id in intersection_controller_paths:
		if not _graph.get_intersection_ids().has(str(intersection_id)):
			traffic_error.emit("Controller path references an unknown intersection: " + str(intersection_id))
			set_physics_process(false)
			return
	_find_entry_lanes()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_focus):
		return
	_update_existing_agents()
	_spawn_timer -= delta
	if _spawn_timer <= 0.0 and _agents.size() < max_active_vehicles:
		_spawn_timer = spawn_interval_s
		_try_spawn_agent()


func set_focus(target: Node3D) -> void:
	_focus = target


func get_active_agent_count() -> int:
	return _agents.size()


func _find_entry_lanes() -> void:
	var incoming: Dictionary = {}
	for lane_id in _graph.get_lane_ids():
		incoming[lane_id] = false
	for lane_id in _graph.get_lane_ids():
		for successor_id in _graph.get_successors(lane_id):
			incoming[successor_id] = true
	for lane_id in _graph.get_lane_ids():
		if not bool(incoming[lane_id]) and _graph.get_successors(lane_id).size() > 0:
			_entry_lane_ids.append(lane_id)
	if _entry_lane_ids.is_empty():
		_entry_lane_ids = _graph.get_lane_ids()


func _update_existing_agents() -> void:
	for agent_id in _agents.keys():
		var agent := _agents[agent_id] as ASTrafficVehicleAgent
		if not is_instance_valid(agent):
			_agents.erase(agent_id)
			continue
		var distance := _focus.global_position.distance_to(agent.global_position)
		if distance > despawn_radius_m:
			agent.release_intersection_reservation()
			agent_removed.emit(int(agent_id))
			_agents.erase(agent_id)
			agent.queue_free()
			continue
		# Tier 1 throttles route-steering decisions; rigid-body physics remains active.
		agent.set_simulation_lod(0 if distance <= full_simulation_radius_m else 1)


func _try_spawn_agent() -> void:
	if _entry_lane_ids.is_empty():
		return
	for attempt in range(24):
		var lane_id := _entry_lane_ids[_rng.randi_range(0, _entry_lane_ids.size() - 1)]
		var lane_length := _graph.get_lane_length(lane_id)
		if lane_length < 15.0:
			continue
		var start_distance := _rng.randf_range(2.0, maxf(2.0, lane_length - 2.0))
		var spawn_position := _graph.get_point_on_lane(lane_id, start_distance)
		var distance_to_focus := _focus.global_position.distance_to(spawn_position)
		if distance_to_focus > spawn_radius_m or distance_to_focus < 12.0:
			continue
		if _too_close_to_existing(spawn_position):
			continue
		var instance := vehicle_scene.instantiate()
		var agent := instance as ASTrafficVehicleAgent
		if agent == null:
			instance.queue_free()
			traffic_error.emit("Vehicle scene root must use ASTrafficVehicleAgent.")
			return
		add_child(agent)
		agent.set_intersection_controllers(_controllers)
		if not agent.configure(_graph, lane_id, start_distance, _rng.randi()):
			agent.queue_free()
			traffic_error.emit("Vehicle agent rejected lane: " + lane_id)
			return
		_agents[agent.get_instance_id()] = agent
		agent.set_simulation_lod(0 if distance_to_focus <= full_simulation_radius_m else 1)
		agent_spawned.emit(agent)
		return


func _too_close_to_existing(position: Vector3) -> bool:
	for value in _agents.values():
		var agent := value as Node3D
		if is_instance_valid(agent) and agent.global_position.distance_to(position) < minimum_spawn_separation_m:
			return true
	return false
