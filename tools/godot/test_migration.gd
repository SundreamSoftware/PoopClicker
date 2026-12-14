extends GutTest

# The same suites also run without editor plugins via the native smoke runner.
func _check_suite(suite_name: String) -> void:
	var path := "res://tests/%s_suite.gd" % suite_name
	var suite := load(path) as GDScript
	assert_not_null(suite, "Load %s" % path)
	if suite != null:
		var failures: Array[String] = suite.call("run")
		assert_eq(failures.size(), 0, "\n".join(failures))


func test_economy() -> void:
	_check_suite("economy")


func test_persistence() -> void:
	_check_suite("persistence")


func test_progression() -> void:
	_check_suite("progression")


func test_platform() -> void:
	_check_suite("platform")


func test_session() -> void:
	_check_suite("session")


func test_panels() -> void:
	var before := Node.get_orphan_node_ids()
	_check_suite("panels")
	# Controls may be detached from their emitting button callback. Let the
	# SceneTree drain queue_free before asserting there are no leaked nodes.
	await get_tree().process_frame
	var leaks := 0
	for id: int in Node.get_orphan_node_ids():
		if not before.has(id):
			leaks += 1
	assert_eq(leaks, 0, "Panel navigation released all detached controls")
