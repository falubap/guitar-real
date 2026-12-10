extends GutTest


func test_current_version_is_supported() -> void:
	assert_true(ChartFormat.is_supported_version(ChartFormat.VERSION))


func test_unknown_major_versions_are_rejected() -> void:
	assert_false(ChartFormat.is_supported_version(ChartFormat.VERSION + 1))
	assert_false(ChartFormat.is_supported_version(0))
