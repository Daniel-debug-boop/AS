extends Node
class_name ASRaycastWeapon
## Hitscan adapter. Add ammo, recoil, animation, audio and authority checks in the game project.

signal fired(hit: bool, hit_position: Vector3, collider: Object)

@export var camera_path: NodePath
@export var actor_path: NodePath
@export var fire_action := "fire_weapon"
@export_range(0.1, 1000.0, 0.1) var max_range := 100.0
@export_range(0.0, 100000.0, 0.1) var damage := 20.0
@export_range(0.01, 10.0, 0.01) var fire_interval := 0.2

var _cooldown := 0.0


func _ready() -> void:
	if not is_finite(max_range) or max_range <= 0.0:
		max_range = 100.0
	if not is_finite(damage) or damage < 0.0:
		damage = 0.0
	if not is_finite(fire_interval) or fire_interval <= 0.0:
		fire_interval = 0.2


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(fire_action) and _cooldown <= 0.0:
		_cooldown = fire_interval
		_fire()


func _fire() -> void:
	var camera := get_node_or_null(camera_path) as Camera3D
	if camera == null or camera.get_world_3d() == null:
		push_warning("ASRaycastWeapon: camera_path must reference an active Camera3D.")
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
	_apply_damage_to_owner(collider, actor)
	fired.emit(true, hit_position, collider)


func _apply_damage_to_owner(collider: Object, actor: Node) -> void:
	var target := collider as Node
	while target != null and target != actor:
		if target.has_method("apply_damage"):
			target.call("apply_damage", damage, actor)
			return
		var health := target.get_node_or_null("HealthComponent")
		if health != null and health.has_method("apply_damage"):
			health.call("apply_damage", damage, actor)
			return
		target = target.get_parent()
