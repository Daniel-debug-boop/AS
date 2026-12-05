import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from jsonschema import Draft202012Validator


ROOT = Path(__file__).resolve().parents[1]


class ProjectBriefTests(unittest.TestCase):
    def test_example_brief_matches_schema(self):
        schema = json.loads((ROOT / "schemas/project-brief.schema.json").read_text(encoding="utf-8"))
        example = json.loads((ROOT / "templates/project-brief.example.json").read_text(encoding="utf-8"))
        Draft202012Validator.check_schema(schema)
        Draft202012Validator(schema).validate(example)

    def test_brief_requires_non_goals_and_explicit_slice_size(self):
        schema = json.loads((ROOT / "schemas/project-brief.schema.json").read_text(encoding="utf-8"))
        example = json.loads((ROOT / "templates/project-brief.example.json").read_text(encoding="utf-8"))
        del example["slice"]["non_goals"]
        with self.assertRaises(Exception):
            Draft202012Validator(schema).validate(example)

    def test_g0_validator_rejects_unconfirmed_template(self):
        with tempfile.TemporaryDirectory() as temp_dir:
            brief_path = Path(temp_dir) / "project-brief.json"
            brief_path.write_text(
                (ROOT / "templates/project-brief.example.json").read_text(encoding="utf-8"),
                encoding="utf-8",
            )
            result = subprocess.run(
                [sys.executable, str(ROOT / "scripts/validate_project_brief.py"),
                 str(brief_path), "--schema", str(ROOT / "schemas/project-brief.schema.json")],
                capture_output=True, text=True, check=False,
            )
        self.assertEqual(result.returncode, 1)
        self.assertIn("target_hardware.status", result.stdout)

    def test_g0_validator_accepts_confirmed_project_brief(self):
        brief = json.loads((ROOT / "templates/project-brief.example.json").read_text(encoding="utf-8"))
        brief["project"]["name"] = "AS G0 Test Project"
        brief["project"]["pitch"] = "Explore one real block, enter a house and recover a lost object."
        brief["project"]["core_verb"] = "explore"
        brief["engine"]["version"] = "4.4.1"
        brief["geography"].update({
            "place": "Example City, Example District",
            "dataset_id": "overture-maps",
            "dataset_release_or_date": "2026-10-01",
            "source_crs": "EPSG:4326",
            "target_crs": "EPSG:32643",
            "aoi_bounds": "74.20,31.50,74.21,31.51"
        })
        brief["target_hardware"].update({
            "status": "confirmed",
            "cpu": "Intel Core i5-1235U",
            "gpu": "Intel Iris Xe Graphics"
        })
        for ref in brief["references"]:
            ref["url"] = "https://example.com/reference"
            ref["rights"] = "CC0-1.0"
        with tempfile.TemporaryDirectory() as temp_dir:
            brief_path = Path(temp_dir) / "project-brief.json"
            brief_path.write_text(json.dumps(brief), encoding="utf-8")
            result = subprocess.run(
                [sys.executable, str(ROOT / "scripts/validate_project_brief.py"),
                 str(brief_path), "--schema", str(ROOT / "schemas/project-brief.schema.json")],
                capture_output=True, text=True, check=False,
            )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
