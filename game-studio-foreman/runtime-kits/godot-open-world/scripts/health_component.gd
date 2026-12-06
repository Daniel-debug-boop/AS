extends Node
class_name ASHealthComponent
## Attach as a child of a damageable actor. Validate damage before applying it.

signal health_changed(current: float, maximum: float)
signal died
signal revived

@export_range(1.0, 100000.0, 1.0) var maximum_health := 100.0
@export var reset_on_ready := true
var current_health := 100.0
var _dead := false


func _ready() -> void:
	if not is_finite(maximum_health) or maximum_health <= 0.0:
		push_error("ASHealthComponent: maximum_health must be finite and positive.")
		maximum_health = 100.0
	if reset_on_ready:
		current_health = maximum_health
	current_health = clampf(current_health, 0.0, maximum_health)
	_dead = current_health <= 0.0
	health_changed.emit(current_health, maximum_health)


func apply_damage(amount: float, _source: Node = null) -> bool:
	if _dead or not is_finite(amount) or amount <= 0.0:
		return false
	current_health = maxf(0.0, current_health - amount)
	health_changed.emit(current_health, maximum_health)
	if is_zero_approx(current_health):
		_dead = true
		died.emit()
	return true


func restore(amount: float) -> bool:
	if _dead or not is_finite(amount) or amount <= 0.0:
		return false
	current_health = minf(maximum_health, current_health + amount)
	health_changed.emit(current_health, maximum_health)
	return true


func revive(amount: float = 1.0) -> bool:
	if not _dead or not is_finite(amount) or amount <= 0.0:
		return false
	current_health = minf(maximum_health, amount)
	_dead = current_health <= 0.0
	if not _dead:
		health_changed.emit(current_health, maximum_health)
		revived.emit()
	return not _dead


func export_state() -> Dictionary:
	return {"health": current_health, "dead": _dead}


func import_state(data: Dictionary) -> bool:
	var raw_health = data.get("health", null)
	if typeof(raw_health) != TYPE_FLOAT and typeof(raw_health) != TYPE_INT:
		return false
	var health := float(raw_health)
	if not is_finite(health) or health < 0.0 or health > maximum_health:
		return false
	var next_dead := is_zero_approx(health)
	if data.has("dead") and (typeof(data["dead"]) != TYPE_BOOL or bool(data["dead"]) != next_dead):
		return false
	var was_dead := _dead
	current_health = health
	_dead = next_dead
	health_changed.emit(current_health, maximum_health)
	if _dead and not was_dead:
		died.emit()
	if was_dead and not _dead:
		revived.emit()
	return true
