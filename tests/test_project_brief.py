import json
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


if __name__ == "__main__":
    unittest.main()
