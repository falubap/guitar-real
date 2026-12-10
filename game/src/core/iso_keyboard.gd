class_name IsoKeyboard
extends RefCounted
## The ISO/IEC 9995 key table: identity, geometry and pitch mapping of every key.
## Load with IsoKeyboard.load_default(); check is_valid() / errors before use.

const DEFAULT_PATH: String = "res://data/iso9995_keys.json"
const FORMAT_ID: String = "iso9995_keys"
const VERSION: int = 1
const NOTE_KEY_COUNT: int = 48
const ROW_SIZES: Dictionary = {"E": 13, "D": 12, "C": 12, "B": 11}
const ROLES: Dictionary = {
	"note": KeyDef.Role.NOTE, "meta": KeyDef.Role.META, "frame": KeyDef.Role.FRAME
}

var keys: Array[KeyDef] = []
var errors: PackedStringArray = []

var _by_id: Dictionary = {}  # String -> KeyDef
var _by_keycode: Dictionary = {}  # int -> KeyDef (note + meta keys)


static func load_default() -> IsoKeyboard:
	return from_file(DEFAULT_PATH)


static func from_file(path: String) -> IsoKeyboard:
	if not FileAccess.file_exists(path):
		var missing := IsoKeyboard.new()
		missing.errors.append("key table not found: %s" % path)
		return missing
	var json := JSON.new()
	if (
		json.parse(FileAccess.get_file_as_string(path)) != OK
		or typeof(json.data) != TYPE_DICTIONARY
	):
		var broken := IsoKeyboard.new()
		broken.errors.append("key table is not a valid JSON object: %s" % path)
		return broken
	return from_dict(json.data)


static func from_dict(data: Dictionary) -> IsoKeyboard:
	var kb := IsoKeyboard.new()
	if data.get("format") != FORMAT_ID or int(data.get("version", -1)) != VERSION:
		kb.errors.append("unsupported key table format/version")
		return kb
	for raw: Variant in data.get("keys", []):
		if typeof(raw) == TYPE_DICTIONARY:
			kb._add_key(raw)
		else:
			kb.errors.append("key entry is not an object")
	kb._validate_layout()
	return kb


func is_valid() -> bool:
	return errors.is_empty()


func get_key(id: String) -> KeyDef:
	return _by_id.get(id)


## The note/meta key for a physical keycode, or null.
func key_for_keycode(keycode: int) -> KeyDef:
	return _by_keycode.get(keycode)


func note_keys() -> Array[KeyDef]:
	var result: Array[KeyDef] = []
	for k: KeyDef in keys:
		if k.is_note():
			result.append(k)
	return result


## Note keys of one row ("B".."E"), ordered by column.
func row_keys(row: String) -> Array[KeyDef]:
	var result: Array[KeyDef] = []
	for k: KeyDef in keys:
		if k.is_note() and k.row == row:
			result.append(k)
	result.sort_custom(func(a: KeyDef, b: KeyDef) -> bool: return a.col < b.col)
	return result


## Bounding box of every key, in key units.
func bounds() -> Rect2:
	if keys.is_empty():
		return Rect2()
	var total := keys[0].bounds()
	for k: KeyDef in keys:
		total = total.merge(k.bounds())
	return total


func _add_key(raw: Dictionary) -> void:
	var key := KeyDef.new()
	key.id = str(raw.get("id", ""))
	if key.id.is_empty() or _by_id.has(key.id):
		errors.append("missing or duplicate key id '%s'" % key.id)
		return
	var role_name := str(raw.get("role", ""))
	if not ROLES.has(role_name):
		errors.append("%s: unknown role '%s'" % [key.id, role_name])
		return
	key.role = ROLES[role_name]
	key.label = str(raw.get("label", ""))
	if raw.get("win_scancode") != null:
		key.win_scancode = str(raw["win_scancode"]).hex_to_int()
	for r: Variant in raw.get("rects", []):
		if r is Array and (r as Array).size() == 4:
			key.rects.append(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
	if key.rects.is_empty():
		errors.append("%s: no valid rects" % key.id)
		return
	if key.role != KeyDef.Role.FRAME:
		var name := str(raw.get("godot_key", ""))
		key.keycode = OS.find_keycode_from_string(name) as Key
		if key.keycode == KEY_NONE:
			errors.append("%s: unknown godot_key '%s'" % [key.id, name])
			return
		if _by_keycode.has(key.keycode):
			errors.append("%s: keycode '%s' already used" % [key.id, name])
			return
		_by_keycode[key.keycode] = key
	if key.is_note():
		key.row = str(raw.get("row", ""))
		key.col = int(raw.get("col", -1))
		if not ROW_SIZES.has(key.row) or key.id != "%s%02d" % [key.row, key.col]:
			errors.append("%s: row/col do not match the ISO id" % key.id)
			return
	_by_id[key.id] = key
	keys.append(key)


func _validate_layout() -> void:
	var notes := note_keys()
	if notes.size() != NOTE_KEY_COUNT:
		errors.append("expected %d note keys, found %d" % [NOTE_KEY_COUNT, notes.size()])
	for row: String in ROW_SIZES:
		var count := row_keys(row).size()
		if count != int(ROW_SIZES[row]):
			errors.append("row %s: expected %d keys, found %d" % [row, ROW_SIZES[row], count])
