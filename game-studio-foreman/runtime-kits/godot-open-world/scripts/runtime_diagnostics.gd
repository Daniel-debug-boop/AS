extends Node
class_name ASRuntimeDiagnostics
## Bounded frame-time and custom metric sampler. It does not claim to measure GPU time.

signal budget_exceeded(metric: String, value: float, limit: float)

@export_range(30, 3600, 30) var sample_capacity := 300
@export_range(1.0, 240.0, 1.0) var target_fps := 60.0

var _frame_samples: Array[float] = []
var _metric_samples: Dictionary = {}
var _metric_budgets: Dictionary = {}


func _process(delta: float) -> void:
	_append_sample(_frame_samples, maxf(0.0, delta * 1000.0))
	var frame_budget := 1000.0 / maxf(target_fps, 1.0)
	if delta * 1000.0 > frame_budget:
		budget_exceeded.emit("frame_time_ms", delta * 1000.0, frame_budget)


func set_metric_budget(metric: String, maximum_value: float) -> void:
	if metric.strip_edges().is_empty() or maximum_value <= 0.0:
		return
	_metric_budgets[metric] = maximum_value


func record_metric(metric: String, value: float) -> void:
	if metric.strip_edges().is_empty() or not is_finite(value):
		return
	if not _metric_samples.has(metric):
		_metric_samples[metric] = []
	var samples: Array = _metric_samples[metric]
	_append_sample(samples, value)
	if _metric_budgets.has(metric) and value > float(_metric_budgets[metric]):
		budget_exceeded.emit(metric, value, float(_metric_budgets[metric]))


func get_snapshot() -> Dictionary:
	var snapshot := {
		"sample_count": _frame_samples.size(),
		"target_fps": target_fps,
		"frame_time_ms": _summarize(_frame_samples),
		"custom_metrics": {}
	}
	for metric in _metric_samples:
		snapshot["custom_metrics"][metric] = _summarize(_metric_samples[metric])
	return snapshot


func clear_samples() -> void:
	_frame_samples.clear()
	_metric_samples.clear()


func _append_sample(samples: Array, value: float) -> void:
	samples.append(value)
	while samples.size() > maxi(30, sample_capacity):
		samples.pop_front()


func _summarize(source: Array) -> Dictionary:
	if source.is_empty():
		return {"count": 0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var values: Array[float] = []
	for value in source:
		values.append(float(value))
	values.sort()
	return {
		"count": values.size(),
		"p50": _percentile_sorted(values, 0.50),
		"p95": _percentile_sorted(values, 0.95),
		"p99": _percentile_sorted(values, 0.99),
		"max": values[values.size() - 1]
	}


func _percentile_sorted(values: Array[float], percentile: float) -> float:
	var index := clampi(ceili(float(values.size()) * percentile) - 1, 0, values.size() - 1)
	return values[index]
