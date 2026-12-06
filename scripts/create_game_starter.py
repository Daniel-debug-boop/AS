#!/usr/bin/env python3
"""Generate a playable Godot 4 third-person systems starter (graybox only)."""
from __future__ import annotations
import argparse, re, sys
from pathlib import Path

FILES = {
"project.godot": r'''config_version=5
[application]
config/name="{name}"
run/main_scene="res://scenes/main.tscn"
config/features=PackedStringArray("4.4", "GL Compatibility")
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
environment/defaults/default_clear_color=Color(0.035, 0.045, 0.065, 1)
[input]
move_forward={"deadzone":0.2,"events":[Object(InputEventKey,"physical_keycode":87)]}
move_back={"deadzone":0.2,"events":[Object(InputEventKey,"physical_keycode":83)]}
move_left={"deadzone":0.2,"events":[Object(InputEventKey,"physical_keycode":65)]}
move_right={"deadzone":0.2,"events":[Object(InputEventKey,"physical_keycode":68)]}
jump={"deadzone":0.2,"events":[Object(InputEventKey,"physical_keycode":32)]}
sprint={"deadzone":0.2,"events":[Object(InputEventKey,"physical_keycode":4194325)]}
interact={"deadzone":0.2,"events":[Object(InputEventKey,"physical_keycode":69)]}
pause={"deadzone":0.2,"events":[Object(InputEventKey,"physical_keycode":4194305)]}
''',
"scenes/main.tscn": r'''[gd_scene load_steps=8 format=3]
[ext_resource type="Script" path="res://scripts/game_manager.gd" id="1"]
[ext_resource type="PackedScene" path="res://scenes/player.tscn" id="2"]
[ext_resource type="Script" path="res://scripts/pickup.gd" id="3"]
[sub_resource type="BoxShape3D" id="GroundShape"]
size = Vector3(40, 1, 40)
[sub_resource type="BoxMesh" id="GroundMesh"]
size = Vector3(40, 1, 40)
[sub_resource type="SphereShape3D" id="PickupShape"]
radius = 0.4
[sub_resource type="SphereMesh" id="PickupMesh"]
radius = 0.4
height = 0.8
[node name="Main" type="Node3D"]
script = ExtResource("1")
[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
[node name="Sun" type="DirectionalLight3D" parent="."]
rotation = Vector3(-0.9, -0.55, 0)
shadow_enabled = true
[node name="Ground" type="StaticBody3D" parent="."]
[node name="Mesh" type="MeshInstance3D" parent="Ground"]
mesh = SubResource("GroundMesh")
position = Vector3(0, -0.5, 0)
[node name="Collision" type="CollisionShape3D" parent="Ground"]
shape = SubResource("GroundShape")
position = Vector3(0, -0.5, 0)
[node name="Player" parent="." instance=ExtResource("2")]
position = Vector3(0, 1, 5)
[node name="Pickup" type="Area3D" parent="."]
position = Vector3(0, 1, -4)
script = ExtResource("3")
[node name="Mesh" type="MeshInstance3D" parent="Pickup"]
mesh = SubResource("PickupMesh")
[node name="Collision" type="CollisionShape3D" parent="Pickup"]
shape = SubResource("PickupShape")
''',
"scenes/player.tscn": r'''[gd_scene load_steps=4 format=3]
[ext_resource type="Script" path="res://scripts/player_controller.gd" id="1"]
[sub_resource type="CapsuleShape3D" id="Capsule"]
radius = 0.38
height = 1.8
[sub_resource type="CapsuleMesh" id="CapsuleMesh"]
radius = 0.38
height = 1.8
[node name="Player" type="CharacterBody3D" groups=["player"]]
script = ExtResource("1")
[node name="CollisionShape3D" type="CollisionShape3D" parent="."]
shape = SubResource("Capsule")
position = Vector3(0, 0.9, 0)
[node name="BodyMesh" type="MeshInstance3D" parent="."]
mesh = SubResource("CapsuleMesh")
position = Vector3(0, 0.9, 0)
[node name="CameraPivot" type="Node3D" parent="."]
position = Vector3(0, 1.5, 0)
[node name="SpringArm3D" type="SpringArm3D" parent="CameraPivot"]
spring_length = 4.0
[node name="Camera3D" type="Camera3D" parent="CameraPivot/SpringArm3D"]
current = true
''',
"scripts/player_controller.gd": r'''extends CharacterBody3D
@export var walk_speed := 5.0
@export var sprint_speed := 8.0
@export var jump_velocity := 4.8
@export var acceleration := 18.0
@export var mouse_sensitivity := 0.0025
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
@onready var camera_pivot: Node3D = $CameraPivot

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        rotate_y(-event.relative.x * mouse_sensitivity)
        camera_pivot.rotate_x(-event.relative.y * mouse_sensitivity)
        camera_pivot.rotation.x = clampf(camera_pivot.rotation.x, deg_to_rad(-75), deg_to_rad(75))
    if event.is_action_pressed("pause"):
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    if Input.is_action_just_pressed("jump") and is_on_floor():
        velocity.y = jump_velocity
    var axis := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var direction := (global_transform.basis * Vector3(axis.x, 0, axis.y)).normalized()
    var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
    velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
    velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
    move_and_slide()
''',
"scripts/game_manager.gd": r'''extends Node3D
const VisualProfile = preload("res://scripts/visual_profile.gd")
var pickups := 0
var complete := false
var paused := false
var hud: Label
@onready var pickup: Area3D = $Pickup

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    var world_environment := get_node_or_null("WorldEnvironment") as WorldEnvironment
    if world_environment != null:
        VisualProfile.apply(world_environment, &"natural_day", &"low")
    _make_hud()
    _refresh()

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("pause"):
        paused = not paused
        get_tree().paused = paused
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
        _refresh()
    if event.is_action_pressed("interact"):
        save_game()
    if event is InputEventKey and event.pressed and event.keycode == KEY_F9:
        load_game()

func collect_pickup() -> void:
    pickups += 1
    complete = pickups >= 1
    _set_pickup_collected(complete)
    _refresh()

func save_game() -> void:
    var file := FileAccess.open("user://savegame.json", FileAccess.WRITE)
    if file:
        file.store_string(JSON.stringify({"version": 1, "pickups": pickups, "complete": complete}, "\t"))

func load_game() -> void:
    if not FileAccess.file_exists("user://savegame.json"):
        return
    var file := FileAccess.open("user://savegame.json", FileAccess.READ)
    if not file:
        return
    var data = JSON.parse_string(file.get_as_text())
    if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != 1:
        return
    pickups = int(data.get("pickups", 0))
    complete = bool(data.get("complete", false))
    _set_pickup_collected(complete)
    _refresh()

func _set_pickup_collected(collected: bool) -> void:
    if is_instance_valid(pickup):
        pickup.visible = not collected
        pickup.set_deferred("monitoring", not collected)

func _make_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    hud = Label.new()
    hud.position = Vector2(24, 20)
    hud.add_theme_font_size_override("font_size", 18)
    layer.add_child(hud)

func _refresh() -> void:
    if is_instance_valid(hud):
        hud.text = "AS STARTER | WASD move | SHIFT sprint | SPACE jump | E save | F9 load | ESC pause\nPickups: %d | Objective: %s" % [pickups, "COMPLETE" if complete else "Find the pickup"]
''',
"scripts/pickup.gd": r'''extends Area3D
func _ready() -> void:
    body_entered.connect(_on_body_entered)
func _on_body_entered(body: Node3D) -> void:
    if not body.is_in_group("player"):
        return
    var manager := get_tree().current_scene
    if manager.has_method("collect_pickup"):
        manager.collect_pickup()
''',
"README.md": r'''# {name}

Generated by AS Game Starter 1.0.0.

Open this folder in Godot 4.4+, import, and run the main scene.
Controls: WASD move, mouse look, Shift sprint, Space jump, E save, F9 load, Esc pause.

This is a playable systems graybox, not production art. The starter applies a low-cost natural-day
color grade and copies optional shader templates into scripts/ and shaders/. Bind real, licensed PBR
textures before assigning those shaders; record provenance and attribution, then profile a release
build on the actual target hardware before making performance claims.
''',
"docs/STARTER_STATUS.json": r'''{
  "version": "1.0.0",
  "status": "playable_systems_graybox",
  "runtime_tested_by_generator": false,
  "implemented": ["third_person_controller", "mouse_look", "jump", "sprint", "pickup_objective", "pause", "json_save_load"],
  "visual_support": ["natural_day_color_grade", "optional_pbr_shader_templates"],
  "not_implemented": ["production_art", "animation", "npc_ai", "vehicles", "world_streaming", "multiplayer", "audio_design"]
}
'''
}

VISUAL_ASSETS = (
    "scripts/visual_profile.gd",
    "shaders/terrain_triplanar.gdshader",
    "shaders/wet_pbr_surface.gdshader",
    "shaders/foliage_wind.gdshader",
    "shaders/water_surface.gdshader",
)

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--name", default="AS Playable Starter")
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    name = re.sub(r"\s+", " ", re.sub(r"[^A-Za-z0-9 _-]", "", args.name)).strip()[:48]
    if not name:
        print("ERROR: project name is empty", file=sys.stderr)
        return 2
    target = Path(args.output).expanduser().resolve()
    if target.exists() and (not target.is_dir() or any(target.iterdir())):
        print(f"ERROR: output must be a new or empty directory: {target}", file=sys.stderr)
        return 2
    target.mkdir(parents=True, exist_ok=True)
    for relative, template in FILES.items():
        path = target / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(template.replace("{name}", name), encoding="utf-8")
    visual_root = (
        Path(__file__).resolve().parent.parent
        / "game-studio-foreman"
        / "runtime-kits"
        / "godot-open-world"
    )
    for relative in VISUAL_ASSETS:
        source = visual_root / relative
        if not source.is_file():
            print(f"ERROR: required visual template is missing: {source}", file=sys.stderr)
            return 2
        destination = target / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(source.read_bytes())
    print(f"Created Godot 4 starter: {target}")
    print("Not runtime-verified: open it in Godot 4.4+ and test before production use.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
