extends VehicleBody3D
class_name ASVehicleInputController
## Input adapter for Godot's native VehicleBody3D. Physics/dynamics remain engine-owned.

@export var acceleration_action := "vehicle_accelerate"
@export var reverse_action := "vehicle_reverse"
@export var brake_action := "vehicle_brake"
@export var steer_left_action := "vehicle_left"
@export var steer_right_action := "vehicle_right"
@export_range(1.0, 100000.0, 1.0) var engine_force_max := 1200.0
@export_range(0.0, 100000.0, 1.0) var brake_force := 35.0
@export_range(0.01, 1.0, 0.01) var steering_angle := 0.45
@export_range(0.01, 50.0, 0.01) var steering_response := 3.0

var _steering := 0.0


func _ready() -> void:
	var required_actions := [acceleration_action, reverse_action, brake_action, steer_left_action, steer_right_action]
	for action_name in required_actions:
		if not InputMap.has_action(action_name):
			push_error("ASVehicleInputController: missing Input Map action: " + str(action_name))
			set_physics_process(false)
			return
	if not is_finite(engine_force_max) or engine_force_max <= 0.0:
		engine_force_max = 1200.0
	if not is_finite(brake_force) or brake_force < 0.0:
		brake_force = 35.0
	if not is_finite(steering_angle) or steering_angle <= 0.0:
		steering_angle = 0.45
	if not is_finite(steering_response) or steering_response <= 0.0:
		steering_response = 3.0


func _physics_process(delta: float) -> void:
	var throttle := clampf(Input.get_action_strength(acceleration_action) - Input.get_action_strength(reverse_action), -1.0, 1.0)
	engine_force = throttle * engine_force_max
	brake = brake_force if Input.is_action_pressed(brake_action) else 0.0
	var steering_input := clampf(Input.get_action_strength(steer_left_action) - Input.get_action_strength(steer_right_action), -1.0, 1.0)
	_steering = move_toward(_steering, steering_input * steering_angle, steering_response * delta)
	steering = clampf(_steering, -steering_angle, steering_angle)
