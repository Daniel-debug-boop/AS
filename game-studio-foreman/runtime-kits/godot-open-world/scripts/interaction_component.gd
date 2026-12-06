extends Node
class_name ASInteractionComponent
## Attach to the player and assign a camera child RayCast3D.

@export var raycast_path: NodePath
@export var actor_path: NodePath
@export var action_name := "interact"
@export var max_distance := 3.0

signal prompt_changed(prompt: String)
signal interaction_performed(target: Node)


func _ready() -> void:
    var ray := get_node_or_null(raycast_path) as RayCast3D
    if ray != null:
        ray.enabled = true
        ray.target_position = ray.target_position.normalized() * max_distance


func _unhandled_input(event: InputEvent) -> void:
    if not event.is_action_pressed(action_name):
        return
    var ray := get_node_or_null(raycast_path) as RayCast3D
    if ray == null or not ray.is_colliding():
        prompt_changed.emit("")
        return
    ray.force_raycast_update()
    var target := ray.get_collider() as Node
    if target == null or not target.has_method("interact"):
        prompt_changed.emit("")
        return
    var actor := get_node_or_null(actor_path)
    target.call("interact", actor)
    interaction_performed.emit(target)


func get_current_prompt() -> String:
    var ray := get_node_or_null(raycast_path) as RayCast3D
    if ray == null or not ray.is_colliding():
        return ""
    var target := ray.get_collider() as Node
    if target != null and target.has_method("get_interaction_prompt"):
        return str(target.call("get_interaction_prompt"))
    return ""
