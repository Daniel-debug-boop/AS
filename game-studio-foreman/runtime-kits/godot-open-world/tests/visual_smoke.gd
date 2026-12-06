extends SceneTree

const VisualProfile = preload("res://scripts/visual_profile.gd")
const TERRAIN_SHADER = preload("res://shaders/terrain_triplanar.gdshader")
const WET_SURFACE_SHADER = preload("res://shaders/wet_pbr_surface.gdshader")
const FOLIAGE_SHADER = preload("res://shaders/foliage_wind.gdshader")
const WATER_SHADER = preload("res://shaders/water_surface.gdshader")

var _failed := false
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")
	call_deferred("_watchdog")


func _watchdog() -> void:
	await create_timer(30.0).timeout
	push_error("Visual smoke suite timed out.")
	quit(124)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + message)
	else:
		_failed = true
		push_error("FAIL: " + message)


func _run() -> void:
	_check(TERRAIN_SHADER is Shader, "triplanar terrain shader resource loads")
	_check(WET_SURFACE_SHADER is Shader, "wet PBR shader resource loads")
	_check(FOLIAGE_SHADER is Shader, "wind foliage shader resource loads")
	_check(WATER_SHADER is Shader, "animated water shader resource loads")

	var world_environment := WorldEnvironment.new()
	root.add_child(world_environment)
	_check(
		VisualProfile.apply(world_environment, &"natural_day", &"low"),
		"natural day grade applies to a new WorldEnvironment"
	)
	_check(world_environment.environment != null, "profile creates a missing Environment resource")
	_check(
		world_environment.environment.tonemap_mode == Environment.TONE_MAPPER_ACES,
		"profile selects ACES tonemapping"
	)
	_check(world_environment.environment.adjustments_enabled, "profile enables BCS color adjustments")
	_check(not world_environment.environment.glow_enabled, "low quality keeps glow disabled")
	_check(
		not VisualProfile.apply(world_environment, &"unknown_grade", &"low"),
		"unknown grade is rejected"
	)
	_check(
		VisualProfile.apply(world_environment, &"overcast", &"balanced"),
		"overcast grade applies"
	)
	_check(world_environment.environment.glow_enabled, "balanced quality enables subtle glow")

	print("Visual smoke checks: %d; failed: %s" % [_checks, str(_failed)])
	if _failed:
		quit(1)
	else:
		quit(0)
