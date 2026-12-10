extends GutTest


func _session(shapes: Array) -> RolloverSession:
	var typed: Array[PackedStringArray] = []
	for s: Array in shapes:
		typed.append(PackedStringArray(s))
	return RolloverSession.new(typed)


func test_default_shapes_use_real_note_keys() -> void:
	var kb := IsoKeyboard.load_default()
	var session := RolloverSession.new()
	assert_gt(session.shapes.size(), 5)
	for shape: PackedStringArray in session.shapes:
		for id: String in shape:
			assert_not_null(kb.get_key(id), "unknown key %s" % id)
			assert_true(kb.get_key(id).is_note())


func test_trial_passes_when_all_keys_registered_together() -> void:
	var s := _session([["C01", "C02"]])
	assert_eq(s.update(["C01"]), RolloverSession.Outcome.PENDING)
	assert_eq(s.update(["C01", "C02"]), RolloverSession.Outcome.PENDING)
	assert_eq(s.update(["C02"]), RolloverSession.Outcome.PENDING)
	assert_eq(s.update([]), RolloverSession.Outcome.PASSED)
	assert_true(s.is_finished())


func test_trial_fails_and_reports_dropped_keys() -> void:
	var s := _session([["C02", "C04", "D02"]])
	s.update(["C02"])
	s.update(["C02", "C04"])  # D02 never arrives: ghosting blocked it
	assert_eq(s.update([]), RolloverSession.Outcome.FAILED)
	assert_eq(s.results[0]["dropped"], PackedStringArray(["D02"]))


func test_releasing_before_pressing_anything_does_not_finish() -> void:
	var s := _session([["C01", "C02"]])
	assert_eq(s.update([]), RolloverSession.Outcome.PENDING)
	assert_eq(s.update(["E05"]), RolloverSession.Outcome.PENDING, "stray key")
	assert_eq(s.update([]), RolloverSession.Outcome.PENDING)
	assert_false(s.is_finished())


func test_limit_is_largest_size_with_all_shapes_passing() -> void:
	var s := _session(
		[["B01", "B02"], ["B01", "B02", "B03"], ["C01", "C02", "C03"], ["D01", "D02", "D03", "D04"]]
	)
	for keys: Array in [["B01", "B02"], ["B01", "B02", "B03"]]:
		s.update(keys)
		s.update([])
	s.update(["C01", "C02"])
	s.update([])  # 3-key shape #2 fails
	s.update(["D01", "D02", "D03", "D04"])
	s.update([])
	assert_eq(s.rollover_limit(), 2)
	assert_eq(s.failures().size(), 1)


func test_skipped_shapes_do_not_lower_the_limit() -> void:
	var s := _session([["B01", "B02"], ["B01", "B02", "B03"]])
	s.update(["B01", "B02"])
	s.update([])
	s.skip()
	assert_true(s.is_finished())
	assert_eq(s.rollover_limit(), 2)


func test_limit_is_zero_when_nothing_passed() -> void:
	var s := _session([["B01", "B02"]])
	s.update(["B01"])
	s.update([])
	assert_eq(s.rollover_limit(), 0)
