extends GutTest

const TEST_PATH := "user://test_profile.json"

var store: ProfileStore


func before_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	store = ProfileStore.new()
	store.path = TEST_PATH
	add_child_autofree(store)


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_defaults_when_no_file() -> void:
	assert_eq(store.rollover_limit(), -1)


func test_rollover_round_trip() -> void:
	var failures: Array[Dictionary] = [
		{"shape": PackedStringArray(["C02", "C04", "D02"]), "dropped": PackedStringArray(["D02"])}
	]
	assert_eq(store.set_rollover(4, failures), OK)

	var reloaded := ProfileStore.new()
	reloaded.path = TEST_PATH
	add_child_autofree(reloaded)
	assert_eq(reloaded.rollover_limit(), 4)
	assert_eq(reloaded.data["rollover"]["failures"][0]["dropped"], ["D02"])
	assert_ne(reloaded.data["rollover"]["tested_at"], "")


func test_corrupt_file_falls_back_to_defaults() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	store.load_profile()
	assert_eq(store.rollover_limit(), -1)


func test_unknown_version_falls_back_to_defaults() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 999, "rollover": {"limit": 6}}))
	f.close()
	store.load_profile()
	assert_eq(store.rollover_limit(), -1)
