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
	_check_suite("panels")
