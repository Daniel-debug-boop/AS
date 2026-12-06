extends Node3D
class_name ASWorldChunkStreamer
## Manifest-driven async chunk streaming. Scene roots are placed at grid * chunk_size_m.
## Manifest: {"version":1,"chunk_size_m":100.0,"chunks":[{"id":"block_0_0","scene":"res://world/chunks/block_0_0.tscn","grid":[0,0]}]}

signal chunk_loaded(chunk_id: String, instance: Node3D)
signal chunk_unloaded(chunk_id: String)
signal streaming_error(message: String)

@export_file("*.json") var manifest_path := "res://data/chunks.json"
@export var focus_path: NodePath
@export_range(0, 8, 1) var load_radius := 1
@export_range(1, 10, 1) var unload_radius := 2
@export var max_loads_per_frame := 2

var _chunk_size := 100.0
var _records: Dictionary = {}
var _instances: Dictionary = {}
var _pending: Dictionary = {}
var _occupied_grid: Dictionary = {}
var _focus: Node3D


func _ready() -> void:
	if unload_radius <= load_radius:
		push_error("ASWorldChunkStreamer: unload_radius must exceed load_radius.")
		set_process(false)
		return
	if not _load_manifest():
		set_process(false)
		return
	if not focus_path.is_empty():
		_focus = get_node_or_null(focus_path) as Node3D


func _process(_delta: float) -> void:
	if not is_instance_valid(_focus):
		return
	var grid := _world_to_grid(_focus.global_position)
	_request_nearby(grid)
	_poll_pending(grid)
	_unload_distant(grid)


func set_focus(target: Node3D) -> void:
	_focus = target


func _load_manifest() -> bool:
	if not FileAccess.file_exists(manifest_path):
		streaming_error.emit("Chunk manifest not found: " + manifest_path)
		return false
	var file := FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		streaming_error.emit("Could not open chunk manifest: " + manifest_path)
		return false
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != 1:
		streaming_error.emit("Chunk manifest must be a version 1 JSON object.")
		return false
	_chunk_size = float(data.get("chunk_size_m", 0.0))
	if not is_finite(_chunk_size) or _chunk_size <= 0.0:
		streaming_error.emit("chunk_size_m must be finite and greater than zero.")
		return false
	var chunks = data.get("chunks", [])
	if typeof(chunks) != TYPE_ARRAY or chunks.is_empty():
		streaming_error.emit("chunks must be a non-empty array.")
		return false
	for record in chunks:
		if typeof(record) != TYPE_DICTIONARY:
			streaming_error.emit("Every chunk record must be an object.")
			return false
		var chunk_id := str(record.get("id", "")).strip_edges()
		var scene_path := str(record.get("scene", ""))
		var grid = record.get("grid", [])
		if chunk_id.is_empty() or scene_path.is_empty() or typeof(grid) != TYPE_ARRAY or grid.size() != 2:
			streaming_error.emit("Chunk record requires id, scene and a two-value grid: " + str(record))
			return false
		if not _is_integer(grid[0]) or not _is_integer(grid[1]):
			streaming_error.emit("Chunk grid coordinates must be integers: " + chunk_id)
			return false
		var grid_key := "%d:%d" % [int(grid[0]), int(grid[1])]
		if _records.has(chunk_id) or _occupied_grid.has(grid_key):
			streaming_error.emit("Chunk IDs and grid coordinates must be unique: " + chunk_id)
			return false
		if not scene_path.begins_with("res://") or not ResourceLoader.exists(scene_path, "PackedScene"):
			streaming_error.emit("Chunk scene is missing or not a PackedScene: " + scene_path)
			return false
		_occupied_grid[grid_key] = true
		_records[chunk_id] = {
			"scene": scene_path,
			"grid": Vector2i(int(grid[0]), int(grid[1]))
		}
	return true


func _world_to_grid(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / _chunk_size), floori(position.z / _chunk_size))


func _request_nearby(center: Vector2i) -> void:
	var requests := 0
	var per_frame_limit := maxi(1, max_loads_per_frame)
	for chunk_id in _records:
		if requests >= per_frame_limit:
			break
		if _instances.has(chunk_id) or _pending.has(chunk_id):
			continue
		var record: Dictionary = _records[chunk_id]
		var grid: Vector2i = record["grid"]
		if maxi(absi(grid.x - center.x), absi(grid.y - center.y)) > load_radius:
			continue
		var path: String = record["scene"]
		var result := ResourceLoader.load_threaded_request(path, "PackedScene", true)
		if result != OK:
			streaming_error.emit("Threaded load request failed for %s (error %d)." % [path, result])
			continue
		_pending[chunk_id] = path
		requests += 1


func _poll_pending(center: Vector2i) -> void:
	for chunk_id in _pending.keys():
		var path: String = _pending[chunk_id]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.erase(chunk_id)
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			streaming_error.emit("Chunk load failed: " + str(chunk_id))
			continue
		var packed := ResourceLoader.load_threaded_get(path) as PackedScene
		if packed == null:
			streaming_error.emit("Loaded resource is not a PackedScene: " + path)
			continue
		var record: Dictionary = _records[chunk_id]
		var grid: Vector2i = record["grid"]
		if maxi(absi(grid.x - center.x), absi(grid.y - center.y)) > load_radius:
			continue
		var instance := packed.instantiate() as Node3D
		if instance == null:
			streaming_error.emit("Chunk root must inherit Node3D: " + path)
			continue
		instance.position = Vector3(grid.x * _chunk_size, 0.0, grid.y * _chunk_size)
		instance.name = str(chunk_id)
		add_child(instance)
		_instances[chunk_id] = instance
		chunk_loaded.emit(str(chunk_id), instance)


func _unload_distant(center: Vector2i) -> void:
	for chunk_id in _instances.keys():
		var record: Dictionary = _records[chunk_id]
		var grid: Vector2i = record["grid"]
		var distance := maxi(absi(grid.x - center.x), absi(grid.y - center.y))
		if distance <= unload_radius:
			continue
		var instance: Node3D = _instances[chunk_id]
		_instances.erase(chunk_id)
		instance.queue_free()
		chunk_unloaded.emit(str(chunk_id))


func _is_integer(value: Variant) -> bool:
	return typeof(value) == TYPE_INT
