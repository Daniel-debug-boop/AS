extends RefCounted
class_name ASVisualProfile
## Applies conservative, scene-wide color grades without replacing authored lighting.
## Optional screen-space effects are only enabled when explicitly requested on Forward+.

const GRADES := {
	&"natural_day": {
		"exposure": 1.0,
		"white": 6.5,
		"brightness": 1.0,
		"contrast": 1.04,
		"saturation": 0.98
	},
	&"overcast": {
		"exposure": 0.98,
		"white": 6.0,
		"brightness": 1.0,
		"contrast": 1.01,
		"saturation": 0.90
	},
	&"golden_hour": {
		"exposure": 1.0,
		"white": 6.5,
		"brightness": 1.0,
		"contrast": 1.05,
		"saturation": 1.02
	},
	&"cinematic_night": {
		"exposure": 0.88,
		"white": 5.5,
		"brightness": 0.98,
		"contrast": 1.08,
		"saturation": 0.88
	}
}

const QUALITY_TIERS := [&"low", &"balanced", &"high"]


static func apply(
	world_environment: WorldEnvironment,
	grade: StringName = &"natural_day",
	quality: StringName = &"balanced",
	color_lut: Texture = null,
	enable_forward_plus_screen_space_effects: bool = false
) -> bool:
	if world_environment == null:
		push_warning("ASVisualProfile requires a valid WorldEnvironment.")
		return false
	if not GRADES.has(grade):
		push_warning("Unknown AS color grade: %s" % String(grade))
		return false
	if not QUALITY_TIERS.has(quality):
		push_warning("Unknown AS visual quality tier: %s" % String(quality))
		return false

	if world_environment.environment == null:
		world_environment.environment = Environment.new()

	var environment: Environment = world_environment.environment
	var settings: Dictionary = GRADES[grade]

	# ACES gives a useful highlight roll-off on Compatibility, Mobile and Forward+.
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = float(settings["exposure"])
	environment.tonemap_white = float(settings["white"])

	# Godot applies these adjustments after tonemapping. A project LUT is optional.
	environment.adjustment_enabled = true
	environment.adjustment_brightness = float(settings["brightness"])
	environment.adjustment_contrast = float(settings["contrast"])
	environment.adjustment_saturation = float(settings["saturation"])
	environment.adjustment_color_correction = color_lut

	# Glow is supported by all renderers, but stays off for the low preset.
	environment.glow_enabled = quality != &"low"
	environment.glow_intensity = 0.16 if quality == &"balanced" else 0.22
	environment.glow_bloom = 0.025 if quality == &"balanced" else 0.04

	# SSR and SSAO are Forward+-only in Godot 4.4. Never enable them implicitly.
	if enable_forward_plus_screen_space_effects:
		var renderer := RenderingServer.get_current_rendering_method()
		if renderer == "forward_plus":
			environment.ssr_enabled = true
			environment.ssao_enabled = true
		else:
			push_warning(
				"ASVisualProfile skipped SSR/SSAO: the active renderer is %s, not Forward+."
				% renderer
			)

	return true


static func get_available_grades() -> PackedStringArray:
	var names := PackedStringArray()
	for grade in GRADES.keys():
		names.append(String(grade))
	return names


static func get_renderer_capabilities() -> Dictionary:
	var renderer := RenderingServer.get_current_rendering_method()
	return {
		"renderer": renderer,
		"tonemapping": true,
		"color_adjustments": true,
		"glow": true,
		"ssr": renderer == "forward_plus",
		"ssao": renderer == "forward_plus",
		"volumetric_fog": renderer == "forward_plus"
	}
