from __future__ import annotations

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KIT = ROOT / "game-studio-foreman" / "runtime-kits" / "godot-open-world"


class RuntimeKitTests(unittest.TestCase):
    def test_example_manifests_are_valid_and_ids_are_unique(self):
        chunks = json.loads((KIT / "data/chunk_manifest.example.json").read_text(encoding="utf-8"))
        self.assertEqual(chunks["version"], 1)
        self.assertGreater(chunks["chunk_size_m"], 0)
        ids = [entry["id"] for entry in chunks["chunks"]]
        self.assertEqual(len(ids), len(set(ids)))
        for entry in chunks["chunks"]:
            self.assertEqual(len(entry["grid"]), 2)
            self.assertTrue(entry["scene"].startswith("res://"))

        missions = json.loads((KIT / "data/mission_manifest.example.json").read_text(encoding="utf-8"))
        self.assertEqual(missions["version"], 1)
        mission_ids = [entry["id"] for entry in missions["missions"]]
        self.assertEqual(len(mission_ids), len(set(mission_ids)))
        for mission in missions["missions"]:
            objective_ids = [entry["id"] for entry in mission["objectives"]]
            self.assertTrue(objective_ids)
            self.assertEqual(len(objective_ids), len(set(objective_ids)))

        items = json.loads((KIT / "data/item_catalog.example.json").read_text(encoding="utf-8"))
        item_ids = [entry["id"] for entry in items["items"]]
        self.assertEqual(len(item_ids), len(set(item_ids)))

    def test_traffic_network_references_are_closed_and_safe(self):
        data = json.loads((KIT / "data/traffic_network.example.json").read_text(encoding="utf-8"))
        self.assertEqual(data["version"], 1)
        lane_map = {lane["id"]: lane for lane in data["lanes"]}
        self.assertEqual(len(lane_map), len(data["lanes"]))
        movement_map = {}
        for lane in data["lanes"]:
            self.assertGreater(lane["speed_limit_kph"], 0)
            self.assertGreaterEqual(len(lane["points"]), 2)
            self.assertTrue(set(lane["successors"]).issubset(lane_map))
            for successor_id, movement_id in lane.get("movements_by_successor", {}).items():
                self.assertIn(successor_id, lane["successors"])
                self.assertTrue(movement_id)

        for intersection in data["intersections"]:
            movement_ids = {movement["id"] for movement in intersection["movements"]}
            self.assertEqual(len(movement_ids), len(intersection["movements"]))
            for movement in intersection["movements"]:
                self.assertIn(movement["from_lane"], lane_map)
                self.assertIn(movement["to_lane"], lane_map)
                from_lane = lane_map[movement["from_lane"]]
                self.assertIn(movement["to_lane"], from_lane["successors"])
                self.assertEqual(from_lane.get("movements_by_successor", {}).get(movement["to_lane"]), movement["id"])
                movement_map[movement["id"]] = movement

        for intersection in data["intersections"]:
            movement_ids = {movement["id"] for movement in intersection["movements"]}
            for movement in intersection["movements"]:
                for conflict_id in movement["conflicts"]:
                    self.assertIn(conflict_id, movement_ids)
                    self.assertIn(movement["id"], movement_map[conflict_id]["conflicts"])
            for phase in intersection["phases"]:
                self.assertTrue(set(phase["green_movements"]).issubset(movement_ids))
                self.assertGreaterEqual(phase["duration_s"], 1)
                for index, movement_id in enumerate(phase["green_movements"]):
                    conflicts = set(movement_map[movement_id]["conflicts"])
                    for other_id in phase["green_movements"][index + 1:]:
                        self.assertNotIn(other_id, conflicts)

    def test_interior_manifest_references_are_closed(self):
        data = json.loads((KIT / "data/interior_cells.example.json").read_text(encoding="utf-8"))
        self.assertEqual(data["version"], 1)
        cell_ids = {cell["id"] for cell in data["cells"]}
        self.assertEqual(len(cell_ids), len(data["cells"]))
        for cell in data["cells"]:
            self.assertTrue(cell["scene"].startswith("res://"))
        portal_ids = [portal["id"] for portal in data["portals"]]
        self.assertEqual(len(portal_ids), len(set(portal_ids)))
        for portal in data["portals"]:
            self.assertIn(portal["a"], cell_ids)
            self.assertIn(portal["b"], cell_ids)
            self.assertNotEqual(portal["a"], portal["b"])

    def test_runtime_modules_expose_required_contracts(self):
        required = {
            "world_chunk_streamer.gd": ["load_threaded_request", "load_threaded_get_status", "chunk_loaded", "chunk_unloaded"],
            "npc_navigation_brain.gd": ["NavigationAgent3D", "PATROL", "CHASE", "RETURN", "navigation_failed", "is_target_reached", "move_and_slide"],
            "interaction_component.gd": ["RayCast3D", "interact", "interaction_performed", "force_raycast_update", "add_exception"],
            "mission_director.gd": ["start_mission", "complete_objective", "fail_mission", "export_state", "import_state", "MissionState.COMPLETED"],
            "save_service.gd": ["CURRENT_VERSION", "write_save", "read_save", "checksum_sha256", ".bak", "migrated_from", "_is_json_safe", "MAX_SAVE_BYTES"],
            "vehicle_input_controller.gd": ["VehicleBody3D", "engine_force", "steering", "InputMap.has_action"],
            "health_component.gd": ["apply_damage", "restore", "revive", "is_finite", "died"],
            "inventory_component.gd": ["load_catalog", "add_item", "remove_item", "export_state", "import_state", "TYPE_INT"],
            "weapon_raycast.gd": ["PhysicsRayQueryParameters3D", "intersect_ray", "apply_damage", "get_parent"],
            "door_interactable.gd": ["set_open", "set_locked", "AnimationPlayer", "door_state_changed.emit"],
            "traffic/traffic_route_graph.gd": ["ASTrafficRouteGraph", "load_from_dictionary", "get_point_on_lane", "get_successors", "get_intersection_id_for_movement"],
            "traffic/traffic_intersection_controller.gd": ["request_entry", "release_exit", "request_pedestrian_crossing", "Aspect.YELLOW", "Aspect.WALK"],
            "traffic/traffic_vehicle_agent.gd": ["VehicleBody3D", "ASTrafficRouteGraph", "request_entry", "set_intersection_controllers"],
            "traffic/traffic_population_manager.gd": ["max_active_vehicles", "spawn_radius_m", "despawn_radius_m", "set_simulation_lod", "controller.configure"],
            "traffic/pedestrian_crossing_request.gd": ["request_pedestrian_crossing", "get_interaction_prompt"],
            "interiors/interior_cell_streamer.gd": ["load_threaded_request", "set_current_cell", "set_portal_open", "hidden_retention_s", "PROCESS_MODE_DISABLED", "collision_layer = 0"],
            "interiors/interior_cell_trigger.gd": ["body_entered", "set_current_cell"],
            "world_origin_rebaser.gd": ["accumulated_offset", "to_absolute_position", "to_local_position", "is_ancestor_of"],
            "runtime_diagnostics.gd": ["p50", "p95", "p99", "budget_exceeded"],
        }
        for relative_path, tokens in required.items():
            content = (KIT / "scripts" / relative_path).read_text(encoding="utf-8")
            for token in tokens:
                self.assertIn(token, content, f"{relative_path} missing {token}")

    def test_runtime_smoke_covers_behavioral_regressions(self):
        smoke = (KIT / "tests/runtime_smoke.gd").read_text(encoding="utf-8")
        for token in [
            "junction controller accepts", "pedestrian phase begins",
            "valid mission state round-trips", "over-limit inventory import is rejected",
            "non-finite health state is rejected", "corrupt primary recovers",
            "legacy v1 save remains readable", "oversized save payload is rejected",
        ]:
            self.assertIn(token, smoke)


    def test_visual_quality_kit_resources_and_contracts(self):
        required = [
            "scripts/visual_profile.gd",
            "shaders/terrain_triplanar.gdshader",
            "shaders/wet_pbr_surface.gdshader",
            "shaders/foliage_wind.gdshader",
            "shaders/water_surface.gdshader",
            "tests/visual_smoke.gd",
            "docs/VISUAL-QUALITY.md",
        ]
        for relative_path in required:
            self.assertTrue((KIT / relative_path).is_file(), relative_path)

        profile = (KIT / "scripts/visual_profile.gd").read_text(encoding="utf-8")
        docs = (KIT / "docs/VISUAL-QUALITY.md").read_text(encoding="utf-8")
        self.assertIn("natural_day", profile)
        self.assertIn("cinematic_night", profile)
        self.assertIn("TONE_MAPPER_ACES", profile)
        self.assertIn('renderer == "forward_plus"', profile)
        self.assertIn("Compatibility", docs)
        self.assertIn("SSR", docs)
        self.assertIn("does not prove", docs.lower())

    def test_kit_documents_engine_and_network_boundaries(self):
        readme = (KIT / "README.md").read_text(encoding="utf-8")
        integration = (KIT / "docs/INTEGRATION.md").read_text(encoding="utf-8")
        traffic = (KIT / "docs/TRAFFIC-AND-POPULATION.md").read_text(encoding="utf-8")
        world_scale = (KIT / "docs/INTERIORS-AND-WORLD-SCALE.md").read_text(encoding="utf-8")
        production = (KIT / "docs/PRODUCTION-READINESS.md").read_text(encoding="utf-8")
        self.assertIn("not a finished open-world game", readme)
        self.assertIn("not a network security boundary", readme)
        self.assertIn("server-authoritative", integration.lower())
        self.assertIn("NavigationAgent3D", integration)
        self.assertIn("target hardware", readme.lower())
        self.assertIn("conflicting reservations", traffic)
        self.assertIn("pedestrian", traffic.lower())
        self.assertIn("Floating origin", world_scale)
        self.assertIn("GPU", world_scale)
        self.assertIn("target-device", production.lower())
        self.assertIn("source routes", readme)


if __name__ == "__main__":
    unittest.main()
