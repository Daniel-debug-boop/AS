#!/usr/bin/env python3
"""Validate runtime evidence captured by the AS Godot profiler or an adapted engine exporter."""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from typing import Any


def load_json(path: Path) -> dict[str, Any]:
    value = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(value, dict):
        raise ValueError(f"{path} must contain a JSON object")
    return value


def percentile_value(metrics: dict, key: str) -> float | None:
    value = metrics.get(key)
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    value = float(value)
    return value if math.isfinite(value) and value >= 0 else None



def normalize_budget(budget_doc: dict) -> dict:
    budget = budget_doc.get("performance_budget", budget_doc)
    if not isinstance(budget, dict):
        raise ValueError("budget must be an object or a project brief with performance_budget")
    budget = dict(budget)
    if "min_profile_samples" in budget and "min_samples" not in budget:
        budget["min_samples"] = budget["min_profile_samples"]
    return budget


def validate(profile: dict, budget: dict, report_path: Path) -> list[dict]:
    metrics = profile.get("metrics") if isinstance(profile.get("metrics"), dict) else {}
    metadata = profile.get("metadata") if isinstance(profile.get("metadata"), dict) else {}
    evidence = profile.get("evidence") if isinstance(profile.get("evidence"), dict) else {}
    checks: list[dict] = []

    def add(name: str, value: Any, cap: Any, passed: bool | None, detail: str) -> None:
        checks.append({"check": name, "value": value, "cap": cap, "passed": passed, "detail": detail})

    required_meta = ("scenario_id", "build_id", "engine", "engine_version", "os", "cpu", "gpu_adapter_label", "target_hardware_label", "renderer", "display_resolution", "quality_preset")
    missing_meta = [key for key in required_meta if not metadata.get(key)]
    add("capture_identity", missing_meta or "complete", "all required metadata", not missing_meta,
        "missing: " + ", ".join(missing_meta) if missing_meta else "capture identity present")

    system_ram_gb = metadata.get("system_ram_gb")
    ram_valid = isinstance(system_ram_gb, (int, float)) and not isinstance(system_ram_gb, bool) and system_ram_gb > 0
    add("system_ram_gb", system_ram_gb, "positive hardware value", ram_valid,
        f"{system_ram_gb} GB" if ram_valid else "missing or invalid system RAM metadata")

    sample_count = metrics.get("sample_count")
    min_samples = int(budget.get("min_samples", 1))
    valid_samples = isinstance(sample_count, int) and not isinstance(sample_count, bool) and sample_count >= min_samples
    add("sample_count", sample_count, min_samples, valid_samples,
        f"{sample_count if isinstance(sample_count, int) else 'missing'} / at least {min_samples} samples")

    for key, budget_key in (
        ("frame_time_p95_ms", "frame_time_p95_ms_max"),
        ("physics_time_p95_ms", "physics_time_p95_ms_max"),
    ):
        value = percentile_value(metrics, key)
        cap = budget.get(budget_key)
        valid_cap = isinstance(cap, (int, float)) and not isinstance(cap, bool) and cap > 0
        passed = value is not None and value > 0 and valid_cap and value <= cap
        add(key, value, cap, passed,
            f"{value} ms / {cap} ms" if value is not None and valid_cap else "missing or invalid metric/budget")

    for key, budget_key, divisor, suffix in (
        ("video_memory_peak_bytes", "video_memory_peak_mb_max", 1024 * 1024, " MB"),
        ("draw_calls_max", "draw_calls_max", 1, ""),
        ("primitives_max", "primitives_max", 1, ""),
        ("streaming_hitch_max_ms", "streaming_hitch_ms_max", 1, " ms"),
    ):
        raw = metrics.get(key)
        minimum = 0 if key == "streaming_hitch_max_ms" else 1
        valid_raw = isinstance(raw, (int, float)) and not isinstance(raw, bool) and math.isfinite(float(raw)) and raw >= minimum
        cap = budget.get(budget_key)
        valid_cap = isinstance(cap, (int, float)) and not isinstance(cap, bool) and cap >= 0
        value = float(raw) / divisor if valid_raw else None
        passed = value is not None and valid_cap and value <= cap
        add(key, value, cap, passed,
            f"{value} / {cap}{suffix}" if value is not None and valid_cap else "missing or unavailable; cannot pass")

    for metric_key, budget_key in (
        ("pipeline_compilations_draw_during_capture", "pipeline_compilations_draw_max"),
        ("pipeline_compilations_mesh_during_capture", "pipeline_compilations_mesh_max"),
        ("pipeline_compilations_surface_during_capture", "pipeline_compilations_surface_max"),
    ):
        if budget_key in budget:
            raw_count = metrics.get(metric_key)
            cap_count = budget.get(budget_key)
            count_valid = isinstance(raw_count, int) and not isinstance(raw_count, bool) and raw_count >= 0
            cap_valid = isinstance(cap_count, int) and not isinstance(cap_count, bool) and cap_count >= 0
            passed = count_valid and cap_valid and raw_count <= cap_count
            add(metric_key, raw_count, cap_count, passed,
                f"{raw_count} / {cap_count}" if count_valid and cap_valid else "missing/invalid pipeline compilation metric or budget")
        else:
            add(metric_key, metrics.get(metric_key), "reported; no budget configured", True,
                "reported for diagnostics; this project has not set a hard cap")

    gpu_ms = percentile_value(metrics, "gpu_frame_time_p95_ms")
    gpu_cap = budget.get("gpu_frame_time_p95_ms_max")
    gpu_timing_required = bool(budget.get("require_gpu_timing", True))
    gpu_cap_valid = isinstance(gpu_cap, (int, float)) and not isinstance(gpu_cap, bool) and gpu_cap > 0
    gpu_sample_count = metrics.get("gpu_sample_count")
    min_gpu_samples = max(1, int(budget.get("min_samples", 1) * 0.8))
    gpu_samples_valid = isinstance(gpu_sample_count, int) and not isinstance(gpu_sample_count, bool) and gpu_sample_count >= min_gpu_samples
    add("gpu_sample_count", gpu_sample_count, min_gpu_samples,
        gpu_samples_valid if gpu_timing_required else True,
        f"{gpu_sample_count if isinstance(gpu_sample_count, int) else 'missing'} / at least {min_gpu_samples} GPU samples")
    gpu_timing_passed = (gpu_ms is not None and gpu_ms > 0 and gpu_cap_valid and gpu_ms <= gpu_cap and gpu_samples_valid) if gpu_timing_required else True
    add("gpu_frame_time_p95_ms", gpu_ms, gpu_cap,
        gpu_timing_passed,
        f"{gpu_ms} ms / {gpu_cap} ms" if gpu_ms is not None and gpu_cap_valid else
        ("required GPU timing unavailable" if gpu_timing_required else "GPU timing not required; CPU frame time is not a substitute"))

    gpu_trace = evidence.get("gpu_trace_path", "")
    trace_path = Path(gpu_trace) if isinstance(gpu_trace, str) and gpu_trace else None
    if trace_path is not None and not trace_path.is_absolute():
        trace_path = report_path.parent / trace_path
    trace_exists = trace_path is not None and trace_path.exists()
    trace_required = bool(budget.get("require_gpu_trace", False))
    add("gpu_trace", str(trace_path) if trace_path else None,
        "existing trace file" if trace_required else "optional external trace",
        trace_exists if trace_required else True,
        "GPU trace file found" if trace_exists else
        ("required GPU trace file missing" if trace_required else "external trace not required by this budget"))

    label = metadata.get("target_hardware_label", "")
    if not label or str(label).startswith("replace-") or str(label).lower() == "unknown":
        add("target_hardware_confirmation", label, "confirmed hardware", False,
            "replace the example hardware label with the exact tested device")
    gpu_label = metadata.get("gpu_adapter_label", "")
    if not gpu_label or str(gpu_label).startswith("replace-") or str(gpu_label).lower() == "unknown":
        add("gpu_adapter_confirmation", gpu_label, "exact GPU adapter", False,
            "record the actual GPU/adapter used for the capture")

    return checks


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", type=Path)
    parser.add_argument("--budget", required=True, type=Path)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    try:
        profile = load_json(args.profile)
        budget_doc = load_json(args.budget)
        budget = normalize_budget(budget_doc)
        checks = validate(profile, budget, args.profile)
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    failed = [item for item in checks if item["passed"] is not True]
    result = {"profile": str(args.profile), "budget": budget, "checks": checks,
              "passed": not failed, "failed_or_unverified": len(failed)}
    if args.json:
        print(json.dumps(result, indent=2))
    else:
        for item in checks:
            status = "PASS" if item["passed"] is True else "FAIL/UNVERIFIED"
            print(f"{status:16} {item['check']:<34} {item['detail']}")
        print(f"\n{'PASS' if not failed else 'NOT PASSED'}: {len(failed)} failed or unverified check(s)")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
