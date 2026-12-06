extends CharacterBody3D
class_name ASNPCNavigationBrain
## Minimal stateful NPC controller using Godot NavigationAgent3D and CharacterBody3D.
## Requires child NavigationAgent3D named NavigationAgent3D. No custom physics solver.

signal mode_changed(mode: String)
signal target_reached(target: Node3D)

enum Mode { IDLE, PATROL, CHASE, RETURN }

@export var patrol_points: Array[Node3D] = []
@export var target_actor: Node3D
@export var detection_range := 12.0
@export var lose_range := 18.0
@export var walk_speed := 2.5
@export var chase_speed := 4.5
@export var acceleration := 12.0
@export var repath_interval := 0.25

@onready var agent: NavigationAgent3D = $NavigationAgent3D
var mode := Mode.IDLE
var _patrol_index := 0
var _repath_timer := 0.0
var _home_position := Vector3.ZERO
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
    _home_position = global_position
    if patrol_points.size() > 0:
        _set_mode(Mode.PATROL)
        _set_destination(patrol_points[0].global_position)


func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= _gravity * delta
    _repath_timer -= delta
    _update_perception()
    if mode == Mode.IDLE:
        velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
        velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
        move_and_slide()
        return
    if _repath_timer <= 0.0:
        _repath_timer = repath_interval
        _update_destination()
    if agent.is_navigation_finished():
        if mode == Mode.PATROL and patrol_points.size() > 0:
            target_reached.emit(patrol_points[_patrol_index])
            _patrol_index = (_patrol_index + 1) % patrol_points.size()
            _set_destination(patrol_points[_patrol_index].global_position)
        elif mode == Mode.RETURN:
            _set_mode(Mode.IDLE)
        elif mode == Mode.CHASE:
            _set_mode(Mode.RETURN)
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
        return
    var distance := global_position.distance_to(target_actor.global_position)
    if distance <= detection_range:
        if mode != Mode.CHASE:
            _set_mode(Mode.CHASE)
            _set_destination(target_actor.global_position)
    elif mode == Mode.CHASE and distance >= lose_range:
        _set_mode(Mode.RETURN)


func _update_destination() -> void:
    if mode == Mode.CHASE and is_instance_valid(target_actor):
        _set_destination(target_actor.global_position)
    elif mode == Mode.RETURN:
        _set_destination(_home_position)


func _set_destination(destination: Vector3) -> void:
    agent.target_position = destination


func _set_mode(next_mode: Mode) -> void:
    if mode == next_mode:
        return
    mode = next_mode
    mode_changed.emit(Mode.keys()[mode].to_lower())
