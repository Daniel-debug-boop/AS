extends Node
class_name ASRaycastWeapon
## Simple hitscan adapter. Add animation, audio, recoil and authority checks in the project.

signal fired(hit: bool, hit_position: Vector3, collider: Object)

@export var camera_path: NodePath
@export var actor_path: NodePath
@export var fire_action := "fire_weapon"
@export var max_range := 100.0
@export var damage := 20.0
@export var fire_interval := 0.2

var _cooldown := 0.0


func _process(delta: float) -> void:
    _cooldown = maxf(0.0, _cooldown - delta)


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed(fire_action) and _cooldown <= 0.0:
        _cooldown = maxf(0.01, fire_interval)
        _fire()


func _fire() -> void:
    var camera := get_node_or_null(camera_path) as Camera3D
    if camera == null:
        push_warning("ASRaycastWeapon: camera_path must reference a Camera3D.")
        return
    var actor := get_node_or_null(actor_path)
    var origin := camera.global_position
    var destination := origin - camera.global_basis.z * max_range
    var query := PhysicsRayQueryParameters3D.create(origin, destination)
    if actor is CollisionObject3D:
        query.exclude = [actor.get_rid()]
    var result := camera.get_world_3d().direct_space_state.intersect_ray(query)
    if result.is_empty():
        fired.emit(false, destination, null)
        return
    var collider = result.get("collider")
    var hit_position: Vector3 = result.get("position", destination)
    if collider is Node and collider.has_method("apply_damage"):
        collider.call("apply_damage", damage, actor)
    elif collider is Node:
        var health := collider.get_node_or_null("HealthComponent")
        if health != null and health.has_method("apply_damage"):
            health.call("apply_damage", damage, actor)
    fired.emit(true, hit_position, collider)
