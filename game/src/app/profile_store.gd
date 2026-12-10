class_name ProfileStore
extends Node
## Autoload "Profile". The player's persistent data in user://profile.json (versioned JSON).

const DEFAULT_PATH: String = "user://profile.json"
const VERSION: int = 1

var path: String = DEFAULT_PATH
var data: Dictionary = default_data()


static func default_data() -> Dictionary:
	return {
		"version": VERSION,
		"rollover": {"limit": -1, "failures": [], "tested_at": ""},
	}


func _ready() -> void:
	load_profile()


## Load from `path`. A missing, corrupt or newer-version file leaves the defaults in place.
func load_profile() -> void:
	data = default_data()
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if (
		json.parse(FileAccess.get_file_as_string(path)) != OK
		or typeof(json.data) != TYPE_DICTIONARY
	):
		push_warning("Profile %s is corrupt; using defaults" % path)
		return
	var loaded: Dictionary = json.data
	if int(loaded.get("version", -1)) != VERSION:
		push_warning("Profile %s has unsupported version; using defaults" % path)
		return
	data.merge(loaded, true)


func save_profile() -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "  ", true))
	return OK


## -1 when the rollover test was never run.
func rollover_limit() -> int:
	return int(data["rollover"]["limit"])


func set_rollover(limit: int, failures: Array[Dictionary]) -> Error:
	var stored: Array = []
	for f: Dictionary in failures:
		stored.append({"shape": Array(f["shape"]), "dropped": Array(f["dropped"])})
	data["rollover"] = {
		"limit": limit,
		"failures": stored,
		"tested_at": Time.get_datetime_string_from_system(true),
	}
	return save_profile()
