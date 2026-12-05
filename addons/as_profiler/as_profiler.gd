extends Node
class_name ASProfiler
## Lightweight Godot 4 capture helper for the AS vertical-slice runtime gate.
## Captures Godot viewport GPU render time; it is not an external GPU trace profiler.

@export var scenario_id: String = "vertical_slice_worst_case"
@export_range(0.0, 120.0, 1.0) var warmup_seconds: float = 10.0
@export_range(1.0, 600.0, 1.0) var capture_seconds: float = 60.0
@export var output_path: String = "user://as_profile.json"
@export var build_id: String = "replace-with-git-commit"
@export var target_hardware_label: String = "replace-with-exact-device"
@export var gpu_adapter_label: String = "replace-with-exact-gpu-adapter"
@export var system_ram_gb: float = 0.0
@export var display_resolution_label: String = "1280x720"
@export var quality_preset: String = "low"

var _capturing := false
var _start_usec := 0
var _frame_ms: Array[float] = []
var _physics_ms: Array[float] = []
var _gpu_ms: Array[float] = []
var _draw_calls: Array[int] = []
var _primitives: Array[int] = []
var _video_memory_bytes: Array[int] = []
var _texture_memory_bytes: Array[int] = []
var _streaming_hitches_ms: Array[float] = []
var _pipeline_draw: Array[int] = []
var _pipeline_mesh: Array[int] = []
var _pipeline_surface: Array[int] = []


func _ready() -> void:
    RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
    _begin_capture.call_deferred()


func _begin_capture() -> void:
    await get_tree().create_timer(warmup_seconds).timeout
    _capturing = true
    _start_usec = Time.get_ticks_usec()
    print("ASProfiler: capture started: ", scenario_id)


func _process(_delta: float) -> void:
    if not _capturing:
        return

    var frame_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
    var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
    if frame_ms > 0.0:
        _frame_ms.append(frame_ms)
    if physics_ms >= 0.0:
        _physics_ms.append(physics_ms)
    var gpu_ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
    if gpu_ms > 0.0:
        _gpu_ms.append(gpu_ms)

    _draw_calls.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
    _primitives.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))
    _video_memory_bytes.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)))
    _texture_memory_bytes.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)))
    _pipeline_draw.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)))
    _pipeline_mesh.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH)))
    _pipeline_surface.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)))

    var elapsed := float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
    if elapsed >= capture_seconds:
        _finish_capture()


## Call around an instrumented chunk/room load with the measured wall time in ms.
func record_streaming_hitch(duration_ms: float) -> void:
    if _capturing and duration_ms >= 0.0:
        _streaming_hitches_ms.append(duration_ms)


func _finish_capture() -> void:
    _capturing = false
    var memory_info := OS.get_memory_info()
    var detected_ram_bytes := int(memory_info.get("physical", -1))
    var detected_ram_gb := system_ram_gb
    if detected_ram_gb <= 0.0 and detected_ram_bytes > 0:
        detected_ram_gb = float(detected_ram_bytes) / 1073741824.0
    var viewport_size := get_viewport().get_visible_rect().size
    var report := {
        "schema_version": 1,
        "metadata": {
            "scenario_id": scenario_id,
            "build_id": build_id,
            "engine": "Godot",
            "engine_version": Engine.get_version_info(),
            "os": OS.get_name(),
            "cpu": OS.get_processor_name(),
            "logical_cpu_count": OS.get_processor_count(),
            "target_hardware_label": target_hardware_label,
            "gpu_adapter_label": RenderingServer.get_video_adapter_name() if not RenderingServer.get_video_adapter_name().is_empty() else gpu_adapter_label,
            "system_ram_gb": snappedf(detected_ram_gb, 0.01),
            "viewport_resolution": "%dx%d" % [int(viewport_size.x), int(viewport_size.y)],
            "display_resolution": display_resolution_label,
            "quality_preset": quality_preset,
            "renderer": RenderingServer.get_current_rendering_method(),
            "rendering_driver": RenderingServer.get_current_rendering_driver_name(),
            "gpu_adapter_vendor": RenderingServer.get_video_adapter_vendor(),
            "debug_build": OS.is_debug_build(),
            "warmup_seconds": warmup_seconds,
            "capture_seconds": capture_seconds,
            "captured_at_unix": Time.get_unix_time_from_system()
        },
        "metrics": {
            "sample_count": _frame_ms.size(),
            "frame_time_p50_ms": _percentile(_frame_ms, 0.50),
            "frame_time_p95_ms": _percentile(_frame_ms, 0.95),
            "frame_time_p99_ms": _percentile(_frame_ms, 0.99),
            "physics_time_p95_ms": _percentile(_physics_ms, 0.95),
            "draw_calls_max": _maximum_int(_draw_calls),
            "primitives_max": _maximum_int(_primitives),
            "video_memory_peak_bytes": _positive_max(_video_memory_bytes),
            "texture_memory_peak_bytes": _positive_max(_texture_memory_bytes),
            "streaming_hitch_max_ms": _maximum_float(_streaming_hitches_ms),
            "pipeline_compilations_draw_during_capture": _counter_delta(_pipeline_draw),
            "pipeline_compilations_mesh_during_capture": _counter_delta(_pipeline_mesh),
            "pipeline_compilations_surface_during_capture": _counter_delta(_pipeline_surface),
            "gpu_sample_count": _gpu_ms.size(),
            "gpu_frame_time_p95_ms": _percentile(_gpu_ms, 0.95)
        },
        "evidence": {
            "gpu_trace_path": "",
            "navigation_report_path": "",
            "runtime_log_path": ""
        },
        "limitations": [
            "CPU frame time is not GPU frame time.",
            "A zero renderer memory counter is treated as unavailable, not zero.",
            "Streaming hitch values exist only when the project calls record_streaming_hitch().",
            "Navigation pass/fail counts must come from the project's navigation test."
        ]
    }

    var file := FileAccess.open(output_path, FileAccess.WRITE)
    if file == null:
        push_error("ASProfiler: cannot write report: " + output_path)
        return
    file.store_string(JSON.stringify(report, "\t"))
    file.close()
    print("ASProfiler: report written: ", output_path)


func _percentile(values: Array[float], fraction: float) -> Variant:
    if values.is_empty():
        return null
    var sorted := values.duplicate()
    sorted.sort()
    var index := clampi(int(ceil(fraction * sorted.size())) - 1, 0, sorted.size() - 1)
    return snappedf(sorted[index], 0.001)


func _maximum_int(values: Array[int]) -> Variant:
    if values.is_empty():
        return null
    var result := values[0]
    for value in values:
        result = maxi(result, value)
    return result


func _maximum_float(values: Array[float]) -> Variant:
    if values.is_empty():
        return null
    var result := values[0]
    for value in values:
        result = maxf(result, value)
    return snappedf(result, 0.001)


func _positive_max(values: Array[int]) -> Variant:
    var positive: Array[int] = []
    for value in values:
        if value > 0:
            positive.append(value)
    return _maximum_int(positive)


func _counter_delta(values: Array[int]) -> Variant:
    if values.size() < 2:
        return null
    return maxi(0, values[values.size() - 1] - values[0])
