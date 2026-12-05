"""Regression tests for the dependency-free GLB auditor."""

import json
import struct
import tempfile
import unittest
from pathlib import Path

from scripts.audit_glb import measure


def write_glb(path: Path, document: dict) -> None:
    payload = json.dumps(document, separators=(",", ":")).encode("utf-8")
    payload += b" " * ((4 - len(payload) % 4) % 4)
    total_length = 12 + 8 + len(payload)
    path.write_bytes(
        struct.pack("<III", 0x46546C67, 2, total_length)
        + struct.pack("<II", len(payload), 0x4E4F534A)
        + payload
    )


class AuditGlbTests(unittest.TestCase):
    def test_reports_max_deviation_across_all_scene_roots(self):
        document = {
            "scene": 0,
            "scenes": [{"nodes": [0, 1]}],
            "nodes": [
                {"scale": [1.0, 1.0, 1.0]},
                {"scale": [2.0, 1.0, 1.0]},
            ],
        }
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "roots.glb"
            write_glb(path, document)
            stats = measure(path)
        self.assertAlmostEqual(stats["root_scale_max_deviation"], 1.0)

    def test_reports_embedded_texture_payload_separately(self):
        document = {
            "scenes": [{"nodes": []}],
            "nodes": [],
            "bufferViews": [{"byteLength": 2048}],
            "images": [{"bufferView": 0, "mimeType": "image/png"}],
        }
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "texture.glb"
            write_glb(path, document)
            stats = measure(path)
        self.assertEqual(stats["texture_bytes"], 2048)
        self.assertAlmostEqual(stats["texture_mb"], 2048 / (1024 * 1024))

if __name__ == "__main__":
    unittest.main()
