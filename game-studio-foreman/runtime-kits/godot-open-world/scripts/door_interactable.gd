extends Node3D
class_name ASDoorInteractable
## Door interaction/animation adapter. Connect door_state_changed to the interior portal service.

signal door_state_changed(is_open: bool)
signal interaction_denied(reason: String)

@export var animation_player_path: NodePath
@export var open_animation := "open"
@export var close_animation := "close"
@export var locked := false
@export var starts_open := false

var is_open := false


func _ready() -> void:
	is_open = starts_open
	if starts_open:
		var animation_player := get_node_or_null(animation_player_path) as AnimationPlayer
		if animation_player == null or not animation_player.has_animation(open_animation):
			push_warning("ASDoorInteractable: starts_open is true but the open animation is unavailable.")
		else:
			animation_player.play(open_animation)
	door_state_changed.emit(is_open)


func interact(_actor: Node) -> void:
	if locked:
		interaction_denied.emit("locked")
		return
	set_open(not is_open)


func set_locked(value: bool) -> void:
	locked = value


func set_open(value: bool) -> void:
	if is_open == value:
		return
	var animation_player := get_node_or_null(animation_player_path) as AnimationPlayer
	var animation_name := open_animation if value else close_animation
	if animation_player == null or not animation_player.has_animation(animation_name):
		interaction_denied.emit("missing_animation:" + animation_name)
		return
	is_open = value
	animation_player.play(animation_name)
	door_state_changed.emit(is_open)


func get_interaction_prompt() -> String:
	if locked:
		return "Locked"
	return "Close" if is_open else "Open"
