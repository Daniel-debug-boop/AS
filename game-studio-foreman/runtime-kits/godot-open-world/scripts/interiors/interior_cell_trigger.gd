extends Area3D
class_name ASInteriorCellTrigger
## Place an Area3D at each cell entrance; only members of player_group change the active cell.

@export var streamer_path: NodePath
@export var cell_id := ""
@export var player_group := "player"

var _streamer: ASInteriorCellStreamer


func _ready() -> void:
	_streamer = get_node_or_null(streamer_path) as ASInteriorCellStreamer
	if _streamer == null:
		push_error("ASInteriorCellTrigger: assign a valid ASInteriorCellStreamer.")
		return
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(player_group):
		_streamer.set_current_cell(cell_id)
