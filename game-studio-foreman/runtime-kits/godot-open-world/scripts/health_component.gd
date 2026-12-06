extends Node
class_name ASHealthComponent
## Attach as a child of a damageable actor. Apply damage only after gameplay/network validation.

signal health_changed(current: float, maximum: float)
signal died

@export var maximum_health := 100.0
@export var reset_on_ready := true
var current_health := 100.0
var _dead := false


func _ready() -> void:
    if reset_on_ready:
        current_health = maximum_health
    current_health = clampf(current_health, 0.0, maximum_health)
    _dead = current_health <= 0.0
    health_changed.emit(current_health, maximum_health)


func apply_damage(amount: float, _source: Node = null) -> bool:
    if _dead or amount <= 0.0:
        return false
    current_health = maxf(0.0, current_health - amount)
    health_changed.emit(current_health, maximum_health)
    if is_zero_approx(current_health):
        _dead = true
        died.emit()
    return true


func restore(amount: float) -> bool:
    if _dead or amount <= 0.0:
        return false
    current_health = minf(maximum_health, current_health + amount)
    health_changed.emit(current_health, maximum_health)
    return true


func export_state() -> Dictionary:
    return {"health": current_health, "dead": _dead}


func import_state(data: Dictionary) -> bool:
    if not data.has("health"):
        return false
    current_health = clampf(float(data["health"]), 0.0, maximum_health)
    _dead = bool(data.get("dead", current_health <= 0.0)) or is_zero_approx(current_health)
    health_changed.emit(current_health, maximum_health)
    if _dead:
        died.emit()
    return true
