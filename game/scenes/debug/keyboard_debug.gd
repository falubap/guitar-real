extends Control
## Phase 1 debug screen: live ISO keyboard, legends of the active layout, event log with timestamps.
## Esc returns to the menu.

const MAX_LOG_LINES: int = 14

var _view: KeyboardView
var _header: Label
var _log: Label
var _lines: PackedStringArray = []
var _last_event_usec: int = 0
var _frame_ms_avg: float = 0.0


func _ready() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	add_child(root)

	_header = Label.new()
	root.add_child(_header)

	_view = KeyboardView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.setup(KeyInput.keyboard)
	root.add_child(_view)

	_log = Label.new()
	_log.custom_minimum_size = Vector2(0, 300)
	_log.add_theme_font_size_override("font_size", 16)
	root.add_child(_log)

	KeyInput.key_changed.connect(_on_key_changed)
	KeyInput.focus_lost.connect(_on_focus_lost)


func _process(delta: float) -> void:
	_frame_ms_avg = lerpf(_frame_ms_avg, delta * 1000.0, 0.05)
	var layout := KeyLegends.current_layout_name()
	_header.text = (
		(
			"Layout: %s   |   Key table: %s   |   %d FPS, frame %.1f ms"
			+ " (= input timestamp resolution)   |   Held: %s   |   Esc: back"
		)
		% [
			layout if not layout.is_empty() else "unknown",
			"OK (48 note keys)" if KeyInput.keyboard.is_valid() else "INVALID",
			Engine.get_frames_per_second(),
			_frame_ms_avg,
			" ".join(KeyInput.held_keys()),
		]
	)


func _on_key_changed(ev: KeyEvent) -> void:
	if ev.key_id == "ESC" and ev.pressed:
		get_tree().change_scene_to_file("res://scenes/boot.tscn")
		return
	_view.set_pressed(ev.key_id, ev.pressed)
	var delta_ms := (ev.time_usec - _last_event_usec) / 1000.0 if _last_event_usec > 0 else 0.0
	_last_event_usec = ev.time_usec
	var key := KeyInput.keyboard.get_key(ev.key_id)
	var pitch := " pitch+%d" % key.pitch_offset() if key.is_note() else ""
	_push(
		(
			"%s  %-4s %-5s legend '%s'%s  @ %.4f s  (+%.1f ms)"
			% [
				"▼" if ev.pressed else "▲",
				ev.key_id,
				"down" if ev.pressed else "up",
				_view.legends.get(ev.key_id, "?"),
				pitch,
				ev.time_usec / 1e6,
				delta_ms,
			]
		)
	)


func _on_focus_lost() -> void:
	_view.clear_pressed()
	_push("— focus lost: held keys force-released —")


func _push(line: String) -> void:
	_lines.append(line)
	if _lines.size() > MAX_LOG_LINES:
		_lines = _lines.slice(_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_lines)
