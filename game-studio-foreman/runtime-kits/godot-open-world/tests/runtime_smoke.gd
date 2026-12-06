extends SceneTree

const RouteGraph = preload("res://scripts/traffic/traffic_route_graph.gd")
const IntersectionController = preload("res://scripts/traffic/traffic_intersection_controller.gd")
const SaveService = preload("res://scripts/save_service.gd")
const RuntimeDiagnostics = preload("res://scripts/runtime_diagnostics.gd")
const MissionDirector = preload("res://scripts/mission_director.gd")
const InventoryComponent = preload("res://scripts/inventory_component.gd")
const HealthComponent = preload("res://scripts/health_component.gd")

var _failed := false
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")
	call_deferred("_watchdog")


func _watchdog() -> void:
	await create_timer(45.0).timeout
	push_error("Runtime smoke suite timed out.")
	quit(124)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + message)
	else:
		_failed = true
		push_error("FAIL: " + message)


func _run() -> void:
	var traffic_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic_network.example.json"))
	var graph = RouteGraph.new()
	_check(graph.load_from_dictionary(traffic_data), "example traffic graph loads")
	_check(graph.get_lane_ids().size() == 4, "traffic graph exposes four stable lanes")
	_check(graph.get_intersection_id_for_movement("east_to_north") == "central_junction", "movement resolves to owning intersection")
	_check(absf(graph.get_lane_length("east_approach") - 72.0) < 0.01, "lane length is measured in world metres")
	_check(graph.get_point_on_lane("east_approach", 72.0).is_equal_approx(Vector3(-8.0, 0.0, 0.0)), "lane interpolation reaches endpoint")

	var invalid_data = traffic_data.duplicate(true)
	invalid_data["intersections"][0]["movements"][0]["conflicts"] = []
	var invalid_graph = RouteGraph.new()
	_check(not invalid_graph.load_from_dictionary(invalid_data), "asymmetric movement conflicts are rejected")

	var controller = IntersectionController.new()
	root.add_child(controller)
	_check(controller.configure(graph.get_intersection("central_junction")), "junction controller accepts validated definition")
	_check(controller.request_entry("car_1", "east_to_north"), "green movement reserves junction")
	_check(not controller.request_entry("car_2", "west_to_south"), "opposing movement is blocked")
	controller.request_pedestrian_crossing()
	controller._process(13.0)
	_check(controller.get_aspect_name() == "yellow", "green phase transitions through yellow")
	controller._process(3.0)
	_check(controller.get_aspect_name() == "all_red", "yellow phase transitions to all-red")
	controller._process(3.0)
	_check(controller.get_aspect_name() == "all_red", "pedestrian walk waits while vehicle reservation is active")
	controller.release_exit("car_1")
	controller._process(0.1)
	_check(controller.is_pedestrian_walk_active(), "pedestrian phase begins after junction clears")

	var missions = MissionDirector.new()
	root.add_child(missions)
	_check(missions.load_manifest("res://data/mission_manifest.example.json"), "mission manifest loads")
	var mission_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/mission_manifest.example.json"))
	var first_mission: Dictionary = mission_data["missions"][0]
	var mission_id := str(first_mission["id"])
	var first_objective_id := str(first_mission["objectives"][0]["id"])
	_check(missions.start_mission(mission_id), "mission can start")
	_check(not missions.start_mission(mission_id), "active mission cannot start twice")
	_check(missions.complete_objective(mission_id, first_objective_id), "known objective can complete")
	_check(not missions.complete_objective(mission_id, first_objective_id), "objective completion is idempotent")
	var mission_state: Dictionary = missions.export_state()
	_check(missions.import_state(mission_state), "valid mission state round-trips")
	var invalid_mission_state: Dictionary = mission_state.duplicate(true)
	invalid_mission_state["states"][mission_id] = 99
	_check(not missions.import_state(invalid_mission_state), "unknown mission state is rejected")

	var inventory = InventoryComponent.new()
	inventory.catalog_path = "res://data/item_catalog.example.json"
	root.add_child(inventory)
	_check(inventory.load_catalog("res://data/item_catalog.example.json"), "inventory catalog loads")
	var item_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/item_catalog.example.json"))
	var first_item: Dictionary = item_data["items"][0]
	var item_id := str(first_item["id"])
	var stack_limit := int(first_item["max_stack"])
	_check(inventory.add_item(item_id, stack_limit), "valid item stack is accepted")
	_check(not inventory.add_item(item_id, 1), "stack above catalog maximum is rejected")
	_check(inventory.import_state(inventory.export_state()), "valid inventory state round-trips")
	var invalid_inventory_state: Dictionary = inventory.export_state()
	invalid_inventory_state["items"][item_id] = stack_limit + 1
	_check(not inventory.import_state(invalid_inventory_state), "over-limit inventory import is rejected")
	var coerced_inventory_state: Dictionary = inventory.export_state()
	coerced_inventory_state["items"][item_id] = "2"
	_check(not inventory.import_state(coerced_inventory_state), "string inventory quantities are rejected")

	var health = HealthComponent.new()
	root.add_child(health)
	_check(health.apply_damage(150.0), "positive damage applies")
	_check(health.current_health == 0.0, "health clamps at zero")
	_check(not health.apply_damage(INF), "non-finite damage is rejected")
	_check(not health.restore(10.0), "restore cannot bypass death")
	_check(health.revive(25.0), "explicit revive restores dead actor")
	_check(health.current_health == 25.0, "revive applies the requested health")
	_check(not health.import_state({"health": NAN, "dead": false}), "non-finite health state is rejected")

	var save_service = SaveService.new()
	root.add_child(save_service)
	save_service.save_path = "user://as_runtime_smoke_save.json"
	_check(save_service.write_save({"profile": {"coins": 10}}), "first versioned save writes")
	_check(save_service.read_save().get("profile", {}).get("coins", -1) == 10, "saved subsystem data round-trips")
	_check(save_service.write_save({"profile": {"coins": 20}}), "second save rotates backup")
	var corrupt_file = FileAccess.open(save_service.save_path, FileAccess.WRITE)
	_check(corrupt_file != null, "test can open primary save for corruption fixture")
	if corrupt_file != null:
		corrupt_file.store_string("{corrupt")
		corrupt_file.close()
	var recovered = save_service.read_save()
	_check(recovered.get("profile", {}).get("coins", -1) == 10, "corrupt primary recovers previous valid backup")
	var legacy_file = FileAccess.open(save_service.save_path, FileAccess.WRITE)
	_check(legacy_file != null, "test can open save for legacy fixture")
	if legacy_file != null:
		legacy_file.store_string(JSON.stringify({"format": "as_save", "version": 1, "subsystems": {"profile": {"coins": 5}}}))
		legacy_file.close()
	_check(save_service.read_save().get("profile", {}).get("coins", -1) == 5, "legacy v1 save remains readable")
	var oversized_payload := "x".repeat(SaveService.MAX_SAVE_BYTES + 1)
	_check(not save_service.write_save({"large": oversized_payload}), "oversized save payload is rejected")

	var diagnostics = RuntimeDiagnostics.new()
	root.add_child(diagnostics)
	diagnostics.record_metric("active_traffic", 12.0)
	diagnostics.record_metric("active_traffic", 18.0)
	var snapshot: Dictionary = diagnostics.get_snapshot()
	_check(snapshot["custom_metrics"]["active_traffic"]["count"] == 2, "diagnostics stores bounded custom metrics")
	_check(snapshot["custom_metrics"]["active_traffic"]["p50"] == 12.0, "diagnostics reports percentile")

	for suffix in ["", ".bak", ".tmp"]:
		var path = "user://as_runtime_smoke_save.json" + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Runtime smoke checks: %d; failed: %s" % [_checks, str(_failed)])
	if _failed:
		quit(1)
	else:
		quit(0)
