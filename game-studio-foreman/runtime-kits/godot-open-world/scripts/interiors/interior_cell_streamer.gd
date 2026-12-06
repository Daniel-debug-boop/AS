extends Node3D
class_name ASInteriorCellStreamer
## Portal-adjacency cell loader. Hidden cells stop processing and collision participation.

signal cell_loaded(cell_id: String, instance: Node3D)
signal cell_unloaded(cell_id: String)
signal cell_visibility_changed(cell_id: String, visible_now: bool)
signal streaming_error(message: String)

@export_file("*.json") var manifest_path := "res://data/interior_cells.json"
@export_range(1, 8, 1) var max_loads_per_frame := 2
@export_range(0.0, 60.0, 1.0) var hidden_retention_s := 8.0

var _cells: Dictionary = {}
var _portals: Dictionary = {}
var _loaded: Dictionary = {}
var _pending: Dictionary = {}
var _hidden_age: Dictionary = {}
var _desired: Dictionary = {}
var _cell_runtime_states: Dictionary = {}
var _current_cell_id := ""


func _ready() -> void:
	if not _load_manifest():
		set_process(false)


func _process(delta: float) -> void:
	_refresh_desired()
	_request_desired_cells()
	_poll_pending()
	_update_visibility_and_retention(delta)


func set_current_cell(cell_id: String) -> bool:
	if not _cells.has(cell_id):
		streaming_error.emit("Unknown interior cell: " + cell_id)
		return false
	_current_cell_id = cell_id
	_refresh_desired()
	return true


func set_portal_open(portal_id: String, is_open: bool) -> bool:
	if not _portals.has(portal_id):
		streaming_error.emit("Unknown interior portal: " + portal_id)
		return false
	_portals[portal_id]["open"] = is_open
	_refresh_desired()
	return true


func get_current_cell_id() -> String:
	return _current_cell_id


func get_loaded_cell_ids() -> PackedStringArray:
	var result := PackedStringArray()
	for cell_id in _loaded:
		result.append(str(cell_id))
	result.sort()
	return result


func _load_manifest() -> bool:
	if not FileAccess.file_exists(manifest_path):
		streaming_error.emit("Interior manifest not found: " + manifest_path)
		return false
	var file := FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		streaming_error.emit("Cannot open interior manifest: " + manifest_path)
		return false
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != 1:
		streaming_error.emit("Interior manifest must be version 1.")
		return false
	var raw_cells = data.get("cells", [])
	var raw_portals = data.get("portals", [])
	if typeof(raw_cells) != TYPE_ARRAY or typeof(raw_portals) != TYPE_ARRAY or raw_cells.is_empty():
		streaming_error.emit("Interior manifest requires non-empty cells and portal arrays.")
		return false
	var scene_paths: Dictionary = {}
	for item in raw_cells:
		if typeof(item) != TYPE_DICTIONARY:
			return false
		var cell_id := str(item.get("id", "")).strip_edges()
		var scene_path := str(item.get("scene", ""))
		if cell_id.is_empty() or _cells.has(cell_id) or not scene_path.begins_with("res://") or not ResourceLoader.exists(scene_path, "PackedScene"):
			streaming_error.emit("Invalid cell ID or PackedScene: " + cell_id)
			return false
		if scene_paths.has(scene_path):
			streaming_error.emit("Interior cells must have distinct PackedScene paths: " + scene_path)
			return false
		scene_paths[scene_path] = true
		_cells[cell_id] = {"scene": scene_path}
	for item in raw_portals:
		if typeof(item) != TYPE_DICTIONARY:
			return false
		var portal_id := str(item.get("id", "")).strip_edges()
		var cell_a := str(item.get("a", ""))
		var cell_b := str(item.get("b", ""))
		var open_value = item.get("open_by_default", false)
		if typeof(open_value) != TYPE_BOOL or portal_id.is_empty() or _portals.has(portal_id) or cell_a == cell_b or not _cells.has(cell_a) or not _cells.has(cell_b):
			streaming_error.emit("Invalid portal record: " + portal_id)
			return false
		_portals[portal_id] = {"a": cell_a, "b": cell_b, "open": open_value}
	return true


func _refresh_desired() -> void:
	_desired.clear()
	if _current_cell_id.is_empty():
		return
	_desired[_current_cell_id] = true
	for portal_id in _portals:
		var portal: Dictionary = _portals[portal_id]
		if not bool(portal["open"]):
			continue
		if portal["a"] == _current_cell_id:
			_desired[portal["b"]] = true
		elif portal["b"] == _current_cell_id:
			_desired[portal["a"]] = true


func _request_desired_cells() -> void:
	var started := 0
	for cell_id in _desired:
		if started >= maxi(1, max_loads_per_frame):
			return
		if _loaded.has(cell_id) or _pending.has(cell_id):
			continue
		var path: String = _cells[cell_id]["scene"]
		var result := ResourceLoader.load_threaded_request(path, "PackedScene", true)
		if result != OK:
			streaming_error.emit("Threaded interior load failed for %s (error %d)." % [cell_id, result])
			continue
		_pending[cell_id] = path
		started += 1


func _poll_pending() -> void:
	for cell_id in _pending.keys():
		var path: String = _pending[cell_id]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.erase(cell_id)
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			streaming_error.emit("Interior cell load failed: " + str(cell_id))
			continue
		# Always consume a completed threaded request, even if its cell is no longer desired.
		var packed := ResourceLoader.load_threaded_get(path) as PackedScene
		if packed == null:
			streaming_error.emit("Interior resource is not a PackedScene: " + path)
			continue
		if not _desired.has(cell_id):
			continue
		var instance := packed.instantiate() as Node3D
		if instance == null:
			streaming_error.emit("Interior scene root must inherit Node3D: " + path)
			continue
		instance.name = str(cell_id)
		add_child(instance)
		_loaded[cell_id] = instance
		_hidden_age.erase(cell_id)
		cell_loaded.emit(str(cell_id), instance)


func _update_visibility_and_retention(delta: float) -> void:
	for cell_id in _loaded.keys():
		var instance := _loaded[cell_id] as Node3D
		if not is_instance_valid(instance):
			_loaded.erase(cell_id)
			_hidden_age.erase(cell_id)
			_cell_runtime_states.erase(cell_id)
			continue
		var should_show := _desired.has(cell_id)
		if instance.visible != should_show:
			instance.visible = should_show
			_set_cell_runtime_enabled(str(cell_id), instance, should_show)
			cell_visibility_changed.emit(str(cell_id), should_show)
		if should_show:
			_hidden_age.erase(cell_id)
			continue
		_hidden_age[cell_id] = float(_hidden_age.get(cell_id, 0.0)) + delta
		if _hidden_age[cell_id] < hidden_retention_s:
			continue
		_loaded.erase(cell_id)
		_hidden_age.erase(cell_id)
		_cell_runtime_states.erase(cell_id)
		instance.queue_free()
		cell_unloaded.emit(str(cell_id))


func _set_cell_runtime_enabled(cell_id: String, instance: Node3D, enabled: bool) -> void:
	if enabled:
		var saved: Array = _cell_runtime_states.get(cell_id, [])
		for state in saved:
			var node: Node = state["node"]
			if not is_instance_valid(node):
				continue
			node.process_mode = int(state["process_mode"])
			if node is CollisionObject3D:
				var collision_node := node as CollisionObject3D
				collision_node.collision_layer = int(state["collision_layer"])
				collision_node.collision_mask = int(state["collision_mask"])
		_cell_runtime_states.erase(cell_id)
		return
	if _cell_runtime_states.has(cell_id):
		return
	var saved: Array = []
	var pending_nodes: Array[Node] = [instance]
	while not pending_nodes.is_empty():
		var node: Node = pending_nodes.pop_back()
		var state := {"node": node, "process_mode": node.process_mode}
		if node is CollisionObject3D:
			var collision_node := node as CollisionObject3D
			state["collision_layer"] = collision_node.collision_layer
			state["collision_mask"] = collision_node.collision_mask
			collision_node.collision_layer = 0
			collision_node.collision_mask = 0
		saved.append(state)
		node.process_mode = Node.PROCESS_MODE_DISABLED
		for child in node.get_children():
			pending_nodes.append(child)
	_cell_runtime_states[cell_id] = saved
