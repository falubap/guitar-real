extends Control
## Rollover test (CLAUDE.md §2.7): prompts chord shapes, detects dropped keys, saves the limit.

const HINT_COLOR: Color = Color(0.55, 0.45, 0.1)
const DROPPED_COLOR: Color = Color(0.6, 0.12, 0.12)

var _session: RolloverSession
var _view: KeyboardView
var _info: Label
var _skip: Button


func _ready() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	add_child(root)

	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 22)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_info)

	_view = KeyboardView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.setup(KeyInput.keyboard)
	root.add_child(_view)

	var buttons := HBoxContainer.new()
	root.add_child(buttons)
	_skip = _add_button(buttons, "Skip shape", _on_skip)
	_add_button(buttons, "Restart", _start)
	_add_button(buttons, "Back", _back)

	KeyInput.key_changed.connect(_on_key_changed)
	KeyInput.focus_lost.connect(_view.clear_pressed)
	_start()


func _start() -> void:
	_session = RolloverSession.new()
	_view.clear_pressed()
	_show_current("")


func _on_key_changed(ev: KeyEvent) -> void:
	if ev.key_id == "ESC" and ev.pressed:
		_back()
		return
	_view.set_pressed(ev.key_id, ev.pressed)
	if _session.is_finished():
		return
	var shape := _session.current_shape()
	var number := _session.trial_number()
	var outcome := _session.update(KeyInput.held_keys())
	if outcome == RolloverSession.Outcome.PASSED:
		_show_current("Shape %d passed." % number)
	elif outcome == RolloverSession.Outcome.FAILED:
		var dropped: PackedStringArray = _session.results[-1]["dropped"]
		_show_current(
			(
				"Shape %d FAILED: %s never registered together with the rest (%s)."
				% [number, " ".join(dropped), " ".join(shape)]
			)
		)


func _on_skip() -> void:
	_session.skip()
	_show_current("Shape skipped.")


func _show_current(previous: String) -> void:
	_view.clear_hints()
	if _session.is_finished():
		_finish(previous)
		return
	var shape := _session.current_shape()
	for id: String in shape:
		_view.set_hint(id, HINT_COLOR)
	var legends: PackedStringArray = []
	for id: String in shape:
		legends.append(_view.legends.get(id, id))
	_info.text = (
		"%s\nShape %d/%d (%d keys): press and HOLD all highlighted keys  [ %s ]  then release them all."
		% [
			previous,
			_session.trial_number(),
			_session.shapes.size(),
			shape.size(),
			" ".join(legends)
		]
	)


func _finish(previous: String) -> void:
	_skip.disabled = true
	var limit := _session.rollover_limit()
	var failures := _session.failures()
	for f: Dictionary in failures:
		for id: String in f["dropped"]:
			_view.set_hint(id, DROPPED_COLOR)
	var saved := Profile.set_rollover(limit, failures) == OK
	_info.text = (
		"%s\nDone. Reliable chord size: %d keys. %d shape(s) failed (dropped keys in red). %s"
		% [
			previous,
			limit,
			failures.size(),
			"Saved to profile." if saved else "Could not save profile!"
		]
	)


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/boot.tscn")


func _add_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE  # keys are for the test, not for UI navigation
	button.custom_minimum_size = Vector2(180, 44)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
