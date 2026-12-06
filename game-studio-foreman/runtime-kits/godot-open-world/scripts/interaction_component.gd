extends Node
class_name ASInteractionComponent
## Attach to the player and assign a camera child RayCast3D.

@export var raycast_path: NodePath
@export var actor_path: NodePath
@export var action_name := "interact"
@export_range(0.1, 20.0, 0.1) var max_distance := 3.0

signal prompt_changed(prompt: String)
signal interaction_performed(target: Node)


func _ready() -> void:
	var ray := get_node_or_null(raycast_path) as RayCast3D
	if ray == null:
		push_error("ASInteractionComponent: raycast_path must reference a RayCast3D.")
		set_process_unhandled_input(false)
		return
	if not is_finite(max_distance) or max_distance <= 0.0:
		max_distance = 3.0
	ray.enabled = true
	var direction := ray.target_position
	if direction.length_squared() < 0.0001:
		direction = Vector3(0.0, 0.0, -1.0)
	ray.target_position = direction.normalized() * max_distance
	var actor := get_node_or_null(actor_path)
	if actor is CollisionObject3D:
		ray.add_exception(actor)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(action_name):
		return
	var ray := get_node_or_null(raycast_path) as RayCast3D
	if ray == null:
		prompt_changed.emit("")
		return
	ray.force_raycast_update()
	if not ray.is_colliding():
		prompt_changed.emit("")
		return
	var target := ray.get_collider() as Node
	if target == null or not target.has_method("interact"):
		prompt_changed.emit("")
		return
	var actor := get_node_or_null(actor_path)
	target.call("interact", actor)
	interaction_performed.emit(target)
	prompt_changed.emit(get_current_prompt())


func get_current_prompt() -> String:
	var ray := get_node_or_null(raycast_path) as RayCast3D
	if ray == null:
		return ""
	ray.force_raycast_update()
	if not ray.is_colliding():
		return ""
	var target := ray.get_collider() as Node
	if target != null and target.has_method("get_interaction_prompt"):
		return str(target.call("get_interaction_prompt"))
	return ""
