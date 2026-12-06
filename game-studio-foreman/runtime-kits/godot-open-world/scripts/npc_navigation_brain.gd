extends CharacterBody3D
class_name ASNPCNavigationBrain
## Minimal stateful NPC controller using Godot NavigationAgent3D and CharacterBody3D.
## Requires a child NavigationAgent3D. Physics remains engine-owned.

signal mode_changed(mode: String)
signal target_reached(target: Node3D)
signal navigation_failed(destination: Vector3)

enum Mode { IDLE, PATROL, CHASE, RETURN }

@export var patrol_points: Array[Node3D] = []
@export var target_actor: Node3D
@export_range(0.5, 100.0, 0.5) var detection_range := 12.0
@export_range(1.0, 150.0, 0.5) var lose_range := 18.0
@export_range(0.1, 20.0, 0.1) var walk_speed := 2.5
@export_range(0.1, 30.0, 0.1) var chase_speed := 4.5
@export_range(0.1, 50.0, 0.1) var acceleration := 12.0
@export_range(0.05, 5.0, 0.05) var repath_interval := 0.25

@onready var agent: NavigationAgent3D = get_node_or_null("NavigationAgent3D") as NavigationAgent3D
var mode := Mode.IDLE
var _patrol_points: Array[Node3D] = []
var _patrol_index := 0
var _repath_timer := 0.0
var _path_wait_frames := 0
var _home_position := Vector3.ZERO
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func _ready() -> void:
	_home_position = global_position
	if agent == null:
		push_error("ASNPCNavigationBrain: add a NavigationAgent3D child.")
		set_physics_process(false)
		return
	detection_range = maxf(0.5, detection_range)
	lose_range = maxf(lose_range, detection_range + 0.5)
	walk_speed = maxf(0.1, walk_speed)
	chase_speed = maxf(0.1, chase_speed)
	acceleration = maxf(0.1, acceleration)
	repath_interval = maxf(0.05, repath_interval)
	for point in patrol_points:
		if is_instance_valid(point):
			_patrol_points.append(point)
	if not _patrol_points.is_empty():
		_set_mode(Mode.PATROL)
		_set_destination(_patrol_points[0].global_position)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	_repath_timer -= delta
	_update_perception()
	if mode == Mode.IDLE:
		_stop_horizontal(delta)
		move_and_slide()
		return
	if _repath_timer <= 0.0:
		_repath_timer = repath_interval
		_update_destination()
	if agent.is_navigation_finished():
		if agent.is_target_reached():
			_handle_arrival()
		elif _path_wait_frames > 0:
			_path_wait_frames -= 1
		else:
			navigation_failed.emit(agent.target_position)
			_set_mode(Mode.IDLE)
		_stop_horizontal(delta)
		move_and_slide()
		return
	var next_position := agent.get_next_path_position()
	var direction := global_position.direction_to(next_position)
	direction.y = 0.0
	var speed := chase_speed if mode == Mode.CHASE else walk_speed
	var desired := direction.normalized() * speed
	velocity.x = move_toward(velocity.x, desired.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, desired.z, acceleration * delta)
	move_and_slide()


func _update_perception() -> void:
	if not is_instance_valid(target_actor):
		if mode == Mode.CHASE:
			_set_mode(Mode.RETURN)
			_set_destination(_home_position)
			_repath_timer = repath_interval
		return
	var distance := global_position.distance_to(target_actor.global_position)
	if distance <= detection_range and mode != Mode.CHASE:
		_set_mode(Mode.CHASE)
		_set_destination(target_actor.global_position)
		_repath_timer = repath_interval
	elif mode == Mode.CHASE and distance >= lose_range:
		_set_mode(Mode.RETURN)
		_set_destination(_home_position)
		_repath_timer = repath_interval


func _update_destination() -> void:
	if mode == Mode.CHASE and is_instance_valid(target_actor):
		_set_destination(target_actor.global_position)
	elif mode == Mode.RETURN:
		_set_destination(_home_position)


func _handle_arrival() -> void:
	match mode:
		Mode.PATROL:
			if _patrol_points.is_empty():
				_set_mode(Mode.IDLE)
				return
			var reached := _patrol_points[_patrol_index]
			if is_instance_valid(reached):
				target_reached.emit(reached)
			_patrol_index = (_patrol_index + 1) % _patrol_points.size()
			var next_point := _patrol_points[_patrol_index]
			if is_instance_valid(next_point):
				_set_destination(next_point.global_position)
			else:
				_set_mode(Mode.IDLE)
		Mode.RETURN:
			_set_mode(Mode.IDLE)
		Mode.CHASE:
			if is_instance_valid(target_actor):
				_set_destination(target_actor.global_position)


func _set_destination(destination: Vector3) -> void:
	if agent != null:
		agent.target_position = destination
		_path_wait_frames = 2


func _stop_horizontal(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
	velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)


func _set_mode(next_mode: Mode) -> void:
	if mode == next_mode:
		return
	mode = next_mode
	mode_changed.emit(Mode.keys()[mode].to_lower())
