extends GutTest

var service: KeyInputService


func before_each() -> void:
	service = KeyInputService.new()
	service.keyboard = IsoKeyboard.load_default()
	add_child_autofree(service)
	watch_signals(service)


func test_press_and_release_emit_timestamped_events() -> void:
	var down := service.handle_key(KEY_Q, true, false, 1_000)
	var up := service.handle_key(KEY_Q, false, false, 1_250)
	assert_eq(down.key_id, "D01")
	assert_true(down.pressed)
	assert_eq(down.time_usec, 1_000)
	assert_false(up.pressed)
	assert_eq(up.time_usec, 1_250)
	assert_signal_emit_count(service, "key_changed", 2)


func test_echo_is_ignored() -> void:
	service.handle_key(KEY_A, true, false, 0)
	assert_null(service.handle_key(KEY_A, true, true, 30_000))
	assert_signal_emit_count(service, "key_changed", 1)


func test_unknown_and_frame_keys_are_ignored() -> void:
	assert_null(service.handle_key(KEY_SHIFT, true, false, 0))
	assert_null(service.handle_key(KEY_F5, true, false, 0))
	assert_signal_not_emitted(service, "key_changed")


func test_double_press_and_orphan_release_are_ignored() -> void:
	assert_null(service.handle_key(KEY_Z, false, false, 0), "release without press")
	service.handle_key(KEY_Z, true, false, 10)
	assert_null(service.handle_key(KEY_Z, true, false, 20), "press while held")
	assert_signal_emit_count(service, "key_changed", 1)


func test_chords_track_held_keys() -> void:
	service.handle_key(KEY_Z, true, false, 0)
	service.handle_key(KEY_D, true, false, 1)
	service.handle_key(KEY_SECTION, true, false, 2)
	assert_eq(service.held_keys(), PackedStringArray(["B00", "B01", "C03"]))
	service.handle_key(KEY_D, false, false, 3)
	assert_eq(service.held_keys(), PackedStringArray(["B00", "B01"]))
	assert_true(service.is_held("B01"))
	assert_false(service.is_held("C03"))


func test_release_all_emits_sorted_synthetic_releases() -> void:
	service.handle_key(KEY_P, true, false, 0)
	service.handle_key(KEY_1, true, false, 0)
	var released := service.release_all(500)
	assert_eq(released.size(), 2)
	assert_eq(released[0].key_id, "D10")
	assert_eq(released[1].key_id, "E01")
	for ev: KeyEvent in released:
		assert_true(ev.synthetic)
		assert_false(ev.pressed)
		assert_eq(ev.time_usec, 500)
	assert_eq(service.held_keys().size(), 0)


func test_focus_loss_releases_held_keys_and_notifies() -> void:
	service.handle_key(KEY_M, true, false, 0)
	service._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false(service.is_held("B07"))
	assert_signal_emitted(service, "focus_lost")


func test_input_event_path_uses_physical_keycode() -> void:
	service.clock = func() -> int: return 42
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	ev.keycode = KEY_Z  # e.g. AZERTY: the logical key differs; must be ignored
	ev.pressed = true
	service._input(ev)
	assert_true(service.is_held("D02"))
	var params: Array = get_signal_parameters(service, "key_changed")
	assert_eq((params[0] as KeyEvent).time_usec, 42)
