"""Repository-level integration contract tests."""

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class RepositoryIntegrationTests(unittest.TestCase):
    def test_opencode_project_config_is_valid_and_uses_remote_mcp_shape(self):
        config = json.loads((ROOT / "opencode.json").read_text(encoding="utf-8"))
        self.assertEqual(config["$schema"], "https://opencode.ai/config.json")
        server = config["mcp"]["3dassets"]
        self.assertEqual(server["type"], "remote")
        self.assertEqual(server["url"], "https://3dassets.dev/mcp")
        self.assertIs(server["enabled"], True)

    def test_foreman_mcp_bindings_reference_manifest_entries(self):
        manifest = json.loads((ROOT / "manifests/11_mcp_servers.json").read_text(encoding="utf-8"))
        bindings = json.loads((ROOT / "game-studio-foreman/mcp/servers.json").read_text(encoding="utf-8"))
        manifest_ids = {entry["id"] for entry in manifest["entries"]}
        binding_ids = [server["manifest_entry"] for server in bindings["servers"]]
        self.assertEqual(len(binding_ids), len(set(binding_ids)), "duplicate MCP manifest binding")
        self.assertTrue(set(binding_ids).issubset(manifest_ids), "binding references missing manifest entry")

    def test_opencode_skill_has_matching_name_and_description_frontmatter(self):
        skill_path = ROOT / ".opencode/skills/as-game-production/SKILL.md"
        text = skill_path.read_text(encoding="utf-8")
        self.assertTrue(text.startswith("---\n"))
        header = text.split("---", 2)[1]
        self.assertIn("name: as-game-production", header)
        self.assertIn("description:", header)

    def test_open_world_production_workflow_files_are_present(self):
        required = [
            "specs/gis_asset_ingestion.md",
            "specs/engine_profiling.md",
            "schemas/project-brief.schema.json",
            "schemas/asset-provenance.schema.json",
            "addons/as_profiler/as_profiler.gd",
            "scripts/validate_project_brief.py",
            "scripts/validate_asset_sidecar.py",
            "scripts/validate_engine_profile.py",
            ".opencode/commands/as-plan-slice.md",
        ]
        for relative_path in required:
            with self.subTest(path=relative_path):
                self.assertTrue((ROOT / relative_path).is_file(), relative_path)


if __name__ == "__main__":
    unittest.main()
