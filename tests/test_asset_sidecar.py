import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class AssetSidecarTests(unittest.TestCase):
    def _run(self, sidecar):
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "asset.sidecar.json"
            path.write_text(json.dumps(sidecar), encoding="utf-8")
            return subprocess.run(
                [sys.executable, str(ROOT / "scripts/validate_asset_sidecar.py"),
                 str(path), "--schema", str(ROOT / "schemas/asset-provenance.schema.json"),
                 "--manifests-dir", str(ROOT / "manifests")],
                capture_output=True, text=True, check=False,
            )

    def test_example_sidecar_is_not_release_ready(self):
        example = json.loads((ROOT / "templates/asset-provenance.example.json").read_text(encoding="utf-8"))
        result = self._run(example)
        self.assertEqual(result.returncode, 1)
        self.assertIn("source route", result.stdout)

    def test_sidecar_with_real_manifest_route_and_explicit_transform_passes(self):
        sidecar = {
            "asset_id": "district-block-a",
            "source_manifest_id": "01_gis_3d_cities",
            "source_entry_id": "overture-maps",
            "source_url": "https://overturemaps.org/download/",
            "dataset_name": "Overture Maps",
            "dataset_version_or_date": "2026-10-01",
            "download_query_or_bbox": "AOI bbox 74.20,31.50,74.21,31.51; buildings theme",
            "source_crs": "EPSG:4326",
            "target_crs": "EPSG:32643",
            "vertical_datum": "unknown; elevations approximate",
            "units_before": "degrees horizontal, metres vertical",
            "units_after": "metres",
            "axis_mapping": "longitude/latitude/elevation to local X/Z/Y; documented once at export",
            "origin_rebase": [0.0, 0.0, 0.0],
            "transform_pipeline": ["GDAL 3.x: reproject to EPSG:32643 and rebase AOI origin"],
            "license_spdx": "CDLA-PERMISSIVE-2.0",
            "attribution": "No attribution required by Overture base license; verify OSM-derived subset separately",
            "repairs": ["Removed invalid polygon rings", "Rebuilt missing UV0 for textured facade meshes"],
            "validation": ["GLB static audit passed", "Blender scene inspection recorded"]
        }
        result = self._run(sidecar)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("SIDECAR READY", result.stdout)

        sidecar["license_spdx"] = "CC0-1.0"
        mismatch = self._run(sidecar)
        self.assertEqual(mismatch.returncode, 1)
        self.assertIn("license_spdx must match manifest route license", mismatch.stdout)


if __name__ == "__main__":
    unittest.main()
