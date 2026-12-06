extends Node3D
class_name ASInteractable
## Extend this script or implement an interact(actor: Node) method on a target node.

@export var interaction_prompt := "Interact"


func interact(_actor: Node) -> void:
    pass


func get_interaction_prompt() -> String:
    return interaction_prompt
