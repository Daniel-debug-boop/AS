extends SceneTree

const RouteGraph = preload("res://scripts/traffic/traffic_route_graph.gd")
const IntersectionController = preload("res://scripts/traffic/traffic_intersection_controller.gd")
const SaveService = preload("res://scripts/save_service.gd")
const RuntimeDiagnostics = preload("res://scripts/runtime_diagnostics.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var traffic_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic_network.example.json"))
	var graph = RouteGraph.new()
	assert(graph.load_from_dictionary(traffic_data), "Example traffic graph must load.")
	assert(graph.get_lane_ids().size() == 4, "Traffic graph should expose four stable lanes.")
	assert(graph.get_intersection_id_for_movement("east_to_north") == "central_junction")
	assert(absf(graph.get_lane_length("east_approach") - 72.0) < 0.01)
	assert(graph.get_point_on_lane("east_approach", 72.0).is_equal_approx(Vector3(-8.0, 0.0, 0.0)))

	var invalid_data = traffic_data.duplicate(true)
	invalid_data["intersections"][0]["movements"][0]["conflicts"] = []
	var invalid_graph = RouteGraph.new()
	assert(not invalid_graph.load_from_dictionary(invalid_data), "Asymmetric movement conflicts must be rejected.")

	var controller = IntersectionController.new()
	root.add_child(controller)
	assert(controller.configure(graph.get_intersection("central_junction")), "Intersection controller must accept the validated junction.")
	assert(controller.request_entry("car_1", "east_to_north"), "Green movement should reserve the junction.")
	assert(not controller.request_entry("car_2", "west_to_south"), "Opposing turn must not enter during the other phase.")
	controller.request_pedestrian_crossing()
	controller._process(13.0)
	assert(controller.get_aspect_name() == "yellow", "Green must transition through yellow.")
	controller._process(3.0)
	assert(controller.get_aspect_name() == "all_red", "Yellow must transition to all-red.")
	controller._process(3.0)
	assert(controller.get_aspect_name() == "all_red", "Pedestrian walk must wait for an active vehicle reservation.")
	controller.release_exit("car_1")
	controller._process(0.1)
	assert(controller.is_pedestrian_walk_active(), "Pedestrian walk should start after the junction clears.")

	var save_service = SaveService.new()
	root.add_child(save_service)
	save_service.save_path = "user://as_runtime_smoke_save.json"
	assert(save_service.write_save({"profile": {"coins": 10}}), "First save must be written.")
	assert(save_service.read_save().get("profile", {}).get("coins", -1) == 10, "Saved subsystem payload must round-trip.")
	assert(save_service.write_save({"profile": {"coins": 20}}), "Second save must rotate the previous save.")
	var corrupt_file = FileAccess.open(save_service.save_path, FileAccess.WRITE)
	assert(corrupt_file != null)
	corrupt_file.store_string("{corrupt")
	corrupt_file.close()
	var recovered = save_service.read_save()
	assert(recovered.get("profile", {}).get("coins", -1) == 10, "Corrupt primary save must recover the last valid backup.")

	var diagnostics = RuntimeDiagnostics.new()
	root.add_child(diagnostics)
	diagnostics.record_metric("active_traffic", 12.0)
	diagnostics.record_metric("active_traffic", 18.0)
	var snapshot: Dictionary = diagnostics.get_snapshot()
	assert(snapshot["custom_metrics"]["active_traffic"]["count"] == 2)
	assert(snapshot["custom_metrics"]["active_traffic"]["p50"] == 12.0)

	for suffix in ["", ".bak", ".tmp"]:
		var path = "user://as_runtime_smoke_save.json" + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit(0)
