extends SceneTree
## Measures the complete synchronous save path, including backup rotation,
## validation, flushing, read-back and rename. Uses an isolated throwaway slot.

const REFERENCE: JSON = preload("res://tests/save_reference.json")
const WARMUP := 10
const SAMPLES := 100

func _initialize() -> void:
	var path := "user://profile-save-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var store := SaveStore.new(path)
	var now: int = REFERENCE.data.now
	var state := store.import_json(REFERENCE.data.exported, now)
	var timings := PackedInt64Array()
	if not state.is_empty():
		for i: int in WARMUP + SAMPLES:
			state.tapCount += 20
			var start := Time.get_ticks_usec()
			var saved := store.write(state, now + i * 2000)
			var elapsed := Time.get_ticks_usec() - start
			if not saved:
				break
			if i >= WARMUP:
				timings.append(elapsed)
	for suffix: String in ["", ".bak", ".before-import"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	if timings.size() != SAMPLES:
		push_error("A persistence benchmark write failed")
		quit(1)
		return
	timings.sort()
	print("save bytes=%d n=%d p50=%dus p95=%dus p99=%dus max=%dus" % [
		store.export_json(state).to_utf8_buffer().size(), SAMPLES, timings[49],
		timings[94], timings[98], timings[99],
	])
	quit()
