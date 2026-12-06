"""Regression tests for the dependency-free GLB auditor."""

import json
import struct
import tempfile
import unittest
from pathlib import Path

from scripts.audit_glb import evaluate, measure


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
        self.assertAlmostEqual(stats["texture_mb"], 2048 / (1024 * 1024), places=6)

    def test_matrix_root_scale_is_detected(self):
        document = {
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"matrix": [
                2.0, 0.0, 0.0, 0.0,
                0.0, 1.0, 0.0, 0.0,
                0.0, 0.0, 1.0, 0.0,
                0.0, 0.0, 0.0, 1.0,
            ]}],
        }
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "matrix-root.glb"
            write_glb(path, document)
            stats = measure(path)
        self.assertAlmostEqual(stats["root_scale_max_deviation"], 1.0)

    def test_embedded_payload_is_not_reported_as_vram_gate(self):
        stats = {
            "triangles": 0, "draw_calls": 0, "materials_used": 0,
            "size_m": [1.0, 1.0, 1.0], "bbox_min": [0.0, 0.0, 0.0],
            "root_scale_max_deviation": 0.0, "untextured_primitives": 0, "missing_texcoord_primitives": 0,
            "lights": 0, "texture_mb": 9000.0,
        }
        budget = {
            "triangles_visible_max": 1000, "draw_calls_max": 10,
            "materials_max_per_asset": 4, "lights_max": 2,
            "texture_vram_mb_max": 1,
        }
        checks = evaluate(stats, budget)
        self.assertNotIn("texture_vram_mb_max", [item["check"] for item in checks])

    def test_textured_primitive_without_uv_is_rejected(self):
        document = {
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"mesh": 0}],
            "meshes": [{"primitives": [{
                "attributes": {"POSITION": 0},
                "material": 0
            }]}],
            "accessors": [{"count": 3, "min": [0, 0, 0], "max": [1, 1, 0]}],
            "materials": [{"pbrMetallicRoughness": {
                "baseColorTexture": {"index": 0}
            }}],
            "textures": [{"source": 0}],
            "images": [{"uri": "albedo.png"}]
        }
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "missing-uv.glb"
            write_glb(path, document)
            stats = measure(path)
        self.assertEqual(stats["missing_texcoord_primitives"], 1)
        self.assertEqual(stats["external_images"], 1)
        checks = evaluate(stats, {
            "triangles_visible_max": 1000, "draw_calls_max": 10,
            "materials_max_per_asset": 4, "lights_max": 2
        })
        uv_check = next(item for item in checks if item["check"] == "textured_primitives_have_uvs")
        self.assertFalse(uv_check["passed"])

if __name__ == "__main__":
    unittest.main()
