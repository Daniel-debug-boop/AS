extends Node3D
class_name ASPedestrianCrossingRequest
## Interactable crossing button. The controller serves the request after vehicles clear.

@export var intersection_controller_path: NodePath
var _controller: ASTrafficIntersectionController

func _ready() -> void:
	_controller = get_node_or_null(intersection_controller_path) as ASTrafficIntersectionController
	if _controller == null:
		push_error("ASPedestrianCrossingRequest requires an intersection controller.")

func interact(_actor: Node) -> void:
	request_crossing()

func request_crossing() -> void:
	if is_instance_valid(_controller):
		_controller.request_pedestrian_crossing()

func get_interaction_prompt() -> String:
	return "Request crossing"
