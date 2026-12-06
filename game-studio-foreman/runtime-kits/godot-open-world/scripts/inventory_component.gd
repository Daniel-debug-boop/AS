extends Node
class_name ASInventoryComponent
## Data-only inventory with catalog validation and save-safe stable item IDs.

signal inventory_changed(items: Dictionary)
signal item_added(item_id: String, quantity: int)
signal item_removed(item_id: String, quantity: int)

@export_file("*.json") var catalog_path := "res://data/items.json"
var _catalog: Dictionary = {}
var _items: Dictionary = {}


func _ready() -> void:
    if not load_catalog(catalog_path):
        push_error("ASInventoryComponent: inventory catalog could not be loaded.")


func load_catalog(path: String) -> bool:
    if not FileAccess.file_exists(path):
        return false
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return false
    var data = JSON.parse_string(file.get_as_text())
    if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != 1:
        return false
    var definitions = data.get("items", [])
    if typeof(definitions) != TYPE_ARRAY:
        return false
    var parsed: Dictionary = {}
    for definition in definitions:
        if typeof(definition) != TYPE_DICTIONARY:
            return false
        var item_id := str(definition.get("id", ""))
        var stack_limit := int(definition.get("max_stack", 0))
        if item_id.is_empty() or stack_limit < 1 or parsed.has(item_id):
            return false
        parsed[item_id] = stack_limit
    _catalog = parsed
    return true


func add_item(item_id: String, quantity: int = 1) -> bool:
    if quantity <= 0 or not _catalog.has(item_id):
        return false
    var next_count := int(_items.get(item_id, 0)) + quantity
    if next_count > int(_catalog[item_id]):
        return false
    _items[item_id] = next_count
    item_added.emit(item_id, quantity)
    inventory_changed.emit(_items.duplicate(true))
    return true


func remove_item(item_id: String, quantity: int = 1) -> bool:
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
    if int(data.get("version", 0)) != 1 or typeof(data.get("items", null)) != TYPE_DICTIONARY:
        return false
    var validated: Dictionary = {}
    for item_id in data["items"]:
        var quantity := int(data["items"][item_id])
        if not _catalog.has(item_id) or quantity < 1 or quantity > int(_catalog[item_id]):
            return false
        validated[item_id] = quantity
    _items = validated
    inventory_changed.emit(_items.duplicate(true))
    return true
