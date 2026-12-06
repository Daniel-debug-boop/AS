extends Node
class_name ASInventoryComponent
## Catalog-backed inventory with strict JSON-safe save import and bounded stacks.

signal inventory_changed(items: Dictionary)
signal item_added(item_id: String, quantity: int)
signal item_removed(item_id: String, quantity: int)

@export_file("*.json") var catalog_path := "res://data/items.json"
var _catalog: Dictionary = {}
var _items: Dictionary = {}


func _ready() -> void:
	if not load_catalog(catalog_path):
		push_error("ASInventoryComponent: inventory catalog could not be loaded: " + catalog_path)


func load_catalog(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_error("ASInventoryComponent: catalog file does not exist: " + path)
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("ASInventoryComponent: cannot open catalog: " + path)
		return false
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK:
		push_error("ASInventoryComponent: invalid catalog JSON: " + parser.get_error_message())
		return false
	var data: Variant = parser.data
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != 1:
		push_error("ASInventoryComponent: catalog must be a version 1 object.")
		return false
	var definitions = data.get("items", [])
	if typeof(definitions) != TYPE_ARRAY:
		return false
	var parsed: Dictionary = {}
	for definition in definitions:
		if typeof(definition) != TYPE_DICTIONARY:
			return false
		var item_id := str(definition.get("id", "")).strip_edges()
		var raw_stack_limit = definition.get("max_stack", null)
		if item_id.is_empty() or not _is_positive_integer(raw_stack_limit) or parsed.has(item_id):
			push_error("ASInventoryComponent: invalid item ID or stack limit: " + item_id)
			return false
		parsed[item_id] = int(raw_stack_limit)
	for item_id in _items:
		if not parsed.has(item_id) or int(_items[item_id]) > int(parsed[item_id]):
			return false
	_catalog = parsed
	return true


func add_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0 or not _catalog.has(item_id):
		return false
	var current := int(_items.get(item_id, 0))
	var stack_limit := int(_catalog[item_id])
	if current < 0 or current > stack_limit or quantity > stack_limit - current:
		return false
	_items[item_id] = current + quantity
	item_added.emit(item_id, quantity)
	inventory_changed.emit(_items.duplicate(true))
	return true


func remove_item(item_id: String, quantity: int = 1) -> bool:
	if not _catalog.has(item_id):
		return false
	var current := int(_items.get(item_id, 0))
	if quantity <= 0 or current < quantity:
		return false
	var remaining := current - quantity
	if remaining == 0:
		_items.erase(item_id)
	else:
		_items[item_id] = remaining
	item_removed.emit(item_id, quantity)
	inventory_changed.emit(_items.duplicate(true))
	return true


func get_count(item_id: String) -> int:
	return int(_items.get(item_id, 0))


func export_state() -> Dictionary:
	return {"version": 1, "items": _items.duplicate(true)}


func import_state(data: Dictionary) -> bool:
	if typeof(data.get("version", null)) != TYPE_INT or int(data["version"]) != 1 or typeof(data.get("items", null)) != TYPE_DICTIONARY:
		return false
	var validated: Dictionary = {}
	for item_id in data["items"]:
		if typeof(item_id) != TYPE_STRING or not _catalog.has(item_id):
			return false
		var raw_quantity = data["items"][item_id]
		if typeof(raw_quantity) != TYPE_INT:
			return false
		var quantity := int(raw_quantity)
		if quantity < 1 or quantity > int(_catalog[item_id]):
			return false
		validated[item_id] = quantity
	_items = validated
	inventory_changed.emit(_items.duplicate(true))
	return true


func _is_positive_integer(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric := float(value)
	return is_finite(numeric) and numeric >= 1.0 and is_equal_approx(numeric, roundf(numeric))
