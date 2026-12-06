import unittest
from pathlib import Path

from scripts.validate_engine_profile import normalize_budget, validate


class EngineProfileTests(unittest.TestCase):
    def setUp(self):
        self.profile = {
            "metadata": {
                "scenario_id": "slice-worst-case", "build_id": "abc123",
                "engine": "Godot", "engine_version": {"major": 4, "minor": 4},
                "os": "Windows", "cpu": "Intel Core i5",
                "gpu_adapter_label": "Intel Iris Xe", "system_ram_gb": 8,
                "target_hardware_label": "ThinkPad test device",
                "renderer": "mobile", "display_resolution": "1280x720", "quality_preset": "low"
            },
            "metrics": {
                "sample_count": 2000, "frame_time_p95_ms": 28.0,
                "physics_time_p95_ms": 3.0, "video_memory_peak_bytes": 512 * 1024 * 1024,
                "draw_calls_max": 500, "primitives_max": 800000,
                "streaming_hitch_max_ms": 50.0, "gpu_frame_time_p95_ms": 12.5, "gpu_sample_count": 2000,
                "pipeline_compilations_draw_during_capture": 0,
                "pipeline_compilations_mesh_during_capture": 0,
                "pipeline_compilations_surface_during_capture": 0
            },
            "evidence": {"gpu_trace_path": ""}
        }
        self.budget = {
            "min_samples": 1800, "frame_time_p95_ms_max": 33.3,
            "gpu_frame_time_p95_ms_max": 33.3, "require_gpu_timing": True,
            "physics_time_p95_ms_max": 8.0, "video_memory_peak_mb_max": 768,
            "draw_calls_max": 900, "primitives_max": 1500000,
            "pipeline_compilations_draw_max": 0, "pipeline_compilations_mesh_max": 0,
            "pipeline_compilations_surface_max": 0,
            "streaming_hitch_ms_max": 100, "require_gpu_trace": False
        }

    def test_budget_can_be_read_directly_from_project_brief(self):
        normalized = normalize_budget({
            "performance_budget": {
                "frame_time_p95_ms_max": 33.3,
                "gpu_frame_time_p95_ms_max": 33.3,
                "require_gpu_timing": True,
                "min_profile_samples": 1800
            }
        })
        self.assertEqual(normalized["min_samples"], 1800)
        self.assertTrue(normalized["require_gpu_timing"])

    def test_valid_runtime_capture_passes_with_measured_gpu_time(self):
        checks = validate(self.profile, self.budget, Path("profile.json"))
        self.assertTrue(all(item["passed"] is True for item in checks))

    def test_missing_memory_counter_does_not_pass_as_zero(self):
        self.profile["metrics"]["video_memory_peak_bytes"] = None
        checks = validate(self.profile, self.budget, Path("profile.json"))
        memory = next(item for item in checks if item["check"] == "video_memory_peak_bytes")
        self.assertFalse(memory["passed"])

    def test_gpu_required_without_gpu_trace_does_not_pass(self):
        self.budget["require_gpu_trace"] = True
        checks = validate(self.profile, self.budget, Path("profile.json"))
        gpu = next(item for item in checks if item["check"] == "gpu_trace")
        self.assertFalse(gpu["passed"])

    def test_draw_time_shader_compilation_over_budget_fails(self):
        self.profile["metrics"]["pipeline_compilations_draw_during_capture"] = 1
        checks = validate(self.profile, self.budget, Path("profile.json"))
        pipeline = next(item for item in checks if item["check"] == "pipeline_compilations_draw_during_capture")
        self.assertFalse(pipeline["passed"])

    def test_missing_gpu_timing_fails_when_required(self):
        self.profile["metrics"]["gpu_frame_time_p95_ms"] = None
        checks = validate(self.profile, self.budget, Path("profile.json"))
        gpu = next(item for item in checks if item["check"] == "gpu_frame_time_p95_ms")
        self.assertFalse(gpu["passed"])

    def test_example_hardware_label_is_not_accepted(self):
        self.profile["metadata"]["target_hardware_label"] = "replace-with-exact-device"
        checks = validate(self.profile, self.budget, Path("profile.json"))
        hardware = next(item for item in checks if item["check"] == "target_hardware_confirmation")
        self.assertFalse(hardware["passed"])

    def test_required_gpu_metric_and_trace_pass_when_both_exist(self):
        import tempfile

        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            (root / "gpu.trace").write_text("trace", encoding="utf-8")
            self.profile["metrics"]["gpu_frame_time_p95_ms"] = 12.5
            self.profile["evidence"]["gpu_trace_path"] = "gpu.trace"
            self.budget["require_gpu_trace"] = True
            checks = validate(self.profile, self.budget, root / "profile.json")
        gpu = next(item for item in checks if item["check"] == "gpu_trace")
        self.assertTrue(gpu["passed"])


if __name__ == "__main__":
    unittest.main()
