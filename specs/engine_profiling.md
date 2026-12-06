# Engine Runtime Profiling and Evidence Contract

Static audits answer what is in an asset. They do not answer what a running game costs on the target machine. This document defines the runtime gate.

## Capture identity

Every capture records project commit/build ID, scene/slice ID, engine and exact version, renderer/backend, build type, OS, CPU, GPU/adapter, system RAM, resolution, render scale, quality preset, VSync/frame cap, target frame time, memory budget, route/scenario, camera path, warm-up, duration and sample count. Without this identity the capture is not comparable and cannot pass.

## Metrics

| Metric | Source | Meaning |
|---|---|---|
| CPU/engine frame p50/p95/p99 | Engine frame monitor | p95 must meet target frame-time budget |
| Physics process p95 | Engine physics monitor | Compare with declared physics budget |
| GPU frame p95 | GPU/platform profiler | Never infer from CPU frame time |
| Draw calls/primitives | Renderer counters | Worst observed frame vs budget |
| Texture/video memory peak | Renderer or OS/GPU profiler | Zero/unavailable means unknown, not zero cost |
| Streaming hitch max | Explicit chunk/portal load instrumentation | Compare with hitch budget |
| Navigation | Automated path tests | Attempted/passed/failed counts |
| Missing chunks/assets | Runtime logs | Must be zero |
| Shader warm-up | Warm-up capture and hitch log | Report compilation stutters separately |

Godot's `Performance.TIME_PROCESS` measures engine frame-process time, not GPU time. In Godot 4.4, `RenderingServer.viewport_set_measure_render_time()` enables per-viewport CPU/GPU render-time measurements; `viewport_get_measured_render_time_gpu()` then reports GPU render time in milliseconds. The recorder enables this and samples it directly. RenderingServer also exposes draw calls, primitives, texture memory and video memory counters. Availability and interpretation vary by renderer/build; a zero value may mean unsupported or unavailable. Use an external GPU trace when the API is unavailable or deeper shader/driver diagnostics are required. See the official [Godot Performance](https://docs.godotengine.org/en/4.4/classes/class_performance.html) and [RenderingServer](https://docs.godotengine.org/en/4.4/classes/class_renderingserver.html) references.

## Godot 4 capture

Copy `addons/as_profiler/as_profiler.gd` into the Godot project and add an `ASProfiler` node to the test scene. Set scenario, exact hardware label, build ID, warm-up (10 seconds minimum), capture duration (60 seconds minimum) and output path. Run a release-like export on the actual target device. Debug-only monitors can return zero in release builds; unavailable data must remain unknown.

Capture the same route every time: warm up shaders/assets; stand at the densest street corner; traverse at maximum intended speed; open doors to expose the maximum room cluster; cross chunk boundaries both ways; repeat twice. Capture first-load hitches separately from steady-state performance.

The recorder writes summary percentiles, maxima and sample counts (not raw per-frame arrays), including Godot draw/mesh/surface pipeline compilation deltas. The default project brief sets draw-time compilation max to zero after warm-up. It does not provide universal GPU timing. Attach a RenderDoc/vendor/platform trace when required. Call `record_streaming_hitch(ms)` from the chunk/room loader around actual loads. Navigation pass/fail counts must come from the project's navigation tests, not estimates.

## Validate

```bash
python scripts/validate_engine_profile.py path/to/as_profile.json --budget docs/project-brief.json
```

Example project-owned budget:

```json
{
  "frame_time_p95_ms_max": 16.7,
  "gpu_frame_time_p95_ms_max": 16.7,
  "require_gpu_timing": true,
  "physics_time_p95_ms_max": 4.0,
  "video_memory_peak_mb_max": 1024,
  "draw_calls_max": 1500,
  "primitives_max": 3000000,
  "pipeline_compilations_draw_max": 0,
  "pipeline_compilations_mesh_max": 0,
  "pipeline_compilations_surface_max": 0,
  "streaming_hitch_ms_max": 100,
  "min_samples": 1800,
  "require_gpu_trace": true
}
```

Missing/unsupported metrics fail or remain unverified; they are never substituted with zero. When GPU trace is required, both p95 GPU timing and a real referenced trace file are required.

## Evidence retention

Commit compact JSON summaries and test instructions, not large proprietary captures. Store larger traces in the project's artifact store and reference them from `docs/performance/README.md`. Keep one baseline per hardware tier. A pass applies only to the exact build, hardware, renderer, resolution, quality and scenario captured. If the target machine is unavailable, the gate is unverified.
