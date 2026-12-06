extends VehicleBody3D
class_name ASVehicleInputController
## Input adapter for Godot's native VehicleBody3D. Physics/dynamics remain engine-owned.

@export var acceleration_action := "vehicle_accelerate"
@export var reverse_action := "vehicle_reverse"
@export var brake_action := "vehicle_brake"
@export var steer_left_action := "vehicle_left"
@export var steer_right_action := "vehicle_right"
@export var engine_force_max := 1200.0
@export var brake_force := 35.0
@export var steering_angle := 0.45
@export var steering_response := 3.0

var _steering := 0.0


func _physics_process(delta: float) -> void:
    var throttle := Input.get_action_strength(acceleration_action) - Input.get_action_strength(reverse_action)
    engine_force = throttle * engine_force_max
    brake = brake_force if Input.is_action_pressed(brake_action) else 0.0
    var steering_input := Input.get_action_strength(steer_left_action) - Input.get_action_strength(steer_right_action)
    _steering = move_toward(_steering, steering_input * steering_angle, steering_response * delta)
    steering = _steering
