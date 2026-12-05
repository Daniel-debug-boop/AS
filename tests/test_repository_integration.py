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


if __name__ == "__main__":
    unittest.main()
