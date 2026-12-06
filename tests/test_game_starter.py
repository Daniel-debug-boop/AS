from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scripts" / "create_game_starter.py"


class GameStarterTests(unittest.TestCase):
    def test_generates_complete_godot_project(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "sample-game"
            result = subprocess.run(
                [sys.executable, str(GENERATOR), "--name", "Test Game", "--output", str(output)],
                capture_output=True, text=True, check=False,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            required = [
                "project.godot", "scenes/main.tscn", "scenes/player.tscn",
                "scripts/player_controller.gd", "scripts/game_manager.gd",
                "scripts/pickup.gd", "docs/STARTER_STATUS.json",
            ]
            for relative in required:
                self.assertTrue((output / relative).is_file(), relative)
                self.assertGreater((output / relative).stat().st_size, 0, relative)
            status = json.loads((output / "docs/STARTER_STATUS.json").read_text(encoding="utf-8"))
            self.assertEqual(status["status"], "playable_systems_graybox")
            self.assertFalse(status["runtime_tested_by_generator"])
            project_config = (output / "project.godot").read_text(encoding="utf-8")
            self.assertIn('config/name="Test Game"', project_config)
            self.assertIn('"deadzone":0.2', project_config)
            self.assertIn('physical_keycode":4194305', project_config)
            scene = (output / "scenes/main.tscn").read_text(encoding="utf-8")
            self.assertIn('id="3"', scene)
            self.assertIn('SubResource("PickupShape")', scene)
            self.assertIn('SubResource("PickupMesh")', scene)

    def test_refuses_to_overwrite_nonempty_directory(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "existing"
            output.mkdir()
            marker = output / "keep.txt"
            marker.write_text("keep", encoding="utf-8")
            result = subprocess.run(
                [sys.executable, str(GENERATOR), "--output", str(output)],
                capture_output=True, text=True, check=False,
            )
            self.assertEqual(result.returncode, 2)
            self.assertEqual(marker.read_text(encoding="utf-8"), "keep")

    def test_rejects_empty_project_name(self):
        with tempfile.TemporaryDirectory() as tmp:
            result = subprocess.run(
                [sys.executable, str(GENERATOR), "--name", "!!!", "--output", str(Path(tmp) / "game")],
                capture_output=True, text=True, check=False,
            )
            self.assertEqual(result.returncode, 2)


if __name__ == "__main__":
    unittest.main()
