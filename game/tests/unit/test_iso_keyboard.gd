extends GutTest

var kb: IsoKeyboard


func before_all() -> void:
	kb = IsoKeyboard.load_default()


func test_default_table_is_valid() -> void:
	assert_true(kb.is_valid(), ", ".join(kb.errors))


func test_has_48_note_keys_in_iso_rows() -> void:
	assert_eq(kb.note_keys().size(), 48)
	assert_eq(kb.row_keys("E").size(), 13)
	assert_eq(kb.row_keys("D").size(), 12)
	assert_eq(kb.row_keys("C").size(), 12)
	assert_eq(kb.row_keys("B").size(), 11)


func test_rows_are_contiguous_iso_columns() -> void:
	var expected_first := {"E": 0, "D": 1, "C": 1, "B": 0}
	for row: String in expected_first:
		var cols: Array[int] = []
		for key: KeyDef in kb.row_keys(row):
			cols.append(key.col)
		var start: int = expected_first[row]
		assert_eq(cols, range(start, start + cols.size()), "row %s columns" % row)


func test_iso_specific_keys_use_godot_windows_codes() -> void:
	assert_eq(kb.get_key("B00").keycode, KEY_SECTION, "ISO key right of left Shift")
	assert_eq(kb.get_key("C12").keycode, KEY_BACKSLASH, "ISO key left of Enter")
	assert_eq(kb.get_key("E00").keycode, KEY_QUOTELEFT)
	assert_eq(kb.get_key("B00").win_scancode, 0x56)
	assert_eq(kb.get_key("C12").win_scancode, 0x2B)


func test_lookup_by_physical_keycode() -> void:
	assert_eq(kb.key_for_keycode(KEY_Q).id, "D01")
	assert_eq(kb.key_for_keycode(KEY_SLASH).id, "B10")
	assert_eq(kb.key_for_keycode(KEY_SPACE).id, "SPACE")
	assert_null(kb.key_for_keycode(KEY_SHIFT), "frame keys are not playable")
	assert_null(kb.key_for_keycode(KEY_F5))


func test_keycodes_are_unique() -> void:
	var seen := {}
	for key: KeyDef in kb.keys:
		if key.keycode != KEY_NONE:
			assert_false(seen.has(key.keycode), "duplicate keycode on %s" % key.id)
			seen[key.keycode] = true


func test_pitch_offsets_follow_isomorphic_fourths() -> void:
	assert_eq(kb.get_key("B00").pitch_offset(), 0)
	assert_eq(kb.get_key("B05").pitch_offset(), 5)
	assert_eq(kb.get_key("C01").pitch_offset(), 6)
	assert_eq(kb.get_key("D01").pitch_offset(), 11)
	assert_eq(kb.get_key("E00").pitch_offset(), 15)
	assert_eq(kb.get_key("E12").pitch_offset(), 27)


func test_window_covers_every_semitone_0_to_27() -> void:
	var covered := {}
	for key: KeyDef in kb.note_keys():
		covered[key.pitch_offset()] = true
	for semitone: int in range(28):
		assert_true(covered.has(semitone), "semitone %d has no key" % semitone)
	assert_eq(covered.size(), 28)


func test_key_rects_do_not_overlap() -> void:
	var rects: Array = []
	for key: KeyDef in kb.keys:
		for r: Rect2 in key.rects:
			for other: Array in rects:
				var hit: bool = r.grow(-0.01).intersects(other[1])
				assert_false(hit, "%s overlaps %s" % [key.id, other[0]])
			rects.append([key.id, r])


func test_stagger_matches_iso_geometry() -> void:
	assert_almost_eq(kb.get_key("E01").rects[0].position.x, 1.0, 0.001)
	assert_almost_eq(kb.get_key("D01").rects[0].position.x, 1.5, 0.001)
	assert_almost_eq(kb.get_key("C01").rects[0].position.x, 1.75, 0.001)
	assert_almost_eq(kb.get_key("B01").rects[0].position.x, 2.25, 0.001)


func _table(keys: Array) -> Dictionary:
	return {"format": "iso9995_keys", "version": 1, "keys": keys}


func test_rejects_wrong_version() -> void:
	var bad := IsoKeyboard.from_dict({"format": "iso9995_keys", "version": 99, "keys": []})
	assert_false(bad.is_valid())


func test_rejects_duplicate_ids_and_unknown_keys() -> void:
	var key := {
		"id": "D01", "role": "note", "row": "D", "col": 1, "godot_key": "Q", "rects": [[0, 0, 1, 1]]
	}
	var unknown := {
		"id": "D02",
		"role": "note",
		"row": "D",
		"col": 2,
		"godot_key": "NoSuchKey",
		"rects": [[1, 0, 1, 1]]
	}
	var bad := IsoKeyboard.from_dict(_table([key, key, unknown]))
	assert_false(bad.is_valid())
	var joined := " | ".join(bad.errors)
	assert_string_contains(joined, "duplicate key id 'D01'")
	assert_string_contains(joined, "unknown godot_key 'NoSuchKey'")
	assert_string_contains(joined, "expected 48 note keys")


func test_rejects_id_that_disagrees_with_row_col() -> void:
	var key := {
		"id": "D01", "role": "note", "row": "C", "col": 1, "godot_key": "Q", "rects": [[0, 0, 1, 1]]
	}
	var bad := IsoKeyboard.from_dict(_table([key]))
	assert_string_contains(" | ".join(bad.errors), "row/col do not match")


func test_missing_file_reports_error() -> void:
	var bad := IsoKeyboard.from_file("res://data/does_not_exist.json")
	assert_false(bad.is_valid())
