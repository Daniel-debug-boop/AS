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

    def test_runtime_modules_expose_required_contracts(self):
        required = {
            "world_chunk_streamer.gd": ["load_threaded_request", "load_threaded_get_status", "chunk_loaded", "chunk_unloaded"],
            "npc_navigation_brain.gd": ["NavigationAgent3D", "PATROL", "CHASE", "RETURN", "move_and_slide"],
            "interaction_component.gd": ["RayCast3D", "interact", "interaction_performed"],
            "mission_director.gd": ["start_mission", "complete_objective", "fail_mission", "export_state", "import_state"],
            "save_service.gd": ["CURRENT_VERSION", "write_save", "read_save", "JSON.parse_string"],
            "vehicle_input_controller.gd": ["VehicleBody3D", "engine_force", "steering"],
            "health_component.gd": ["apply_damage", "restore", "died"],
            "inventory_component.gd": ["load_catalog", "add_item", "remove_item", "export_state", "import_state"],
            "weapon_raycast.gd": ["PhysicsRayQueryParameters3D", "intersect_ray", "apply_damage"],
            "door_interactable.gd": ["set_open", "set_locked", "AnimationPlayer"],
        }
        for filename, tokens in required.items():
            content = (KIT / "scripts" / filename).read_text(encoding="utf-8")
            for token in tokens:
                self.assertIn(token, content, f"{filename} missing {token}")

    def test_kit_documents_engine_and_network_boundaries(self):
        readme = (KIT / "README.md").read_text(encoding="utf-8")
        integration = (KIT / "docs/INTEGRATION.md").read_text(encoding="utf-8")
        self.assertIn("not a finished open-world game", readme)
        self.assertIn("not a network security boundary", readme)
        self.assertIn("server authoritative", integration.lower())
        self.assertIn("NavigationAgent3D", integration)
        self.assertIn("target hardware", readme.lower())
        items = json.loads((KIT / "data/item_catalog.example.json").read_text(encoding="utf-8"))
        item_ids = [entry["id"] for entry in items["items"]]
        self.assertEqual(len(item_ids), len(set(item_ids)))


if __name__ == "__main__":
    unittest.main()
