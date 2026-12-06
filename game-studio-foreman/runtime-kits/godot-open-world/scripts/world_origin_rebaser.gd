extends Node
class_name ASWorldOriginRebaser
## Floating-origin coordinator. Rebase distinct top-level world roots during the physics tick.
## Save absolute positions as local_position + accumulated_offset; never persist rebased coordinates alone.

signal origin_shifted(shift: Vector3, accumulated_offset: Vector3)

@export var focus_path: NodePath
@export var world_root_paths: Array[NodePath] = []
@export_range(100.0, 10000.0, 50.0) var rebase_distance_m := 1200.0
@export_range(10.0, 1000.0, 10.0) var snap_grid_m := 100.0

var accumulated_offset := Vector3.ZERO
var _focus: Node3D


func _ready() -> void:
	_focus = get_node_or_null(focus_path) as Node3D
	if _focus == null or world_root_paths.is_empty():
		push_error("ASWorldOriginRebaser requires a focus and explicit world roots.")
		set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_focus):
		return
	var focus_position := _focus.global_position
	if Vector2(focus_position.x, focus_position.z).length() < rebase_distance_m:
		return
	var shift := Vector3(snappedf(focus_position.x, snap_grid_m), 0.0, snappedf(focus_position.z, snap_grid_m))
	if shift.length_squared() < 0.001:
		return
	for root_path in world_root_paths:
		var root := get_node_or_null(root_path) as Node3D
		if root == null:
			push_warning("ASWorldOriginRebaser skipped invalid root: " + str(root_path))
			continue
		root.global_position -= shift
	accumulated_offset += shift
	origin_shifted.emit(shift, accumulated_offset)


func to_absolute_position(local_position: Vector3) -> Vector3:
	return local_position + accumulated_offset


func to_local_position(absolute_position: Vector3) -> Vector3:
	return absolute_position - accumulated_offset
