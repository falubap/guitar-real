class_name KeyInputService
extends Node
## Autoload "KeyInput". Turns physical key presses into KeyEvents for note and meta keys.
##
## - Reads InputEventKey.physical_keycode only (layout independent), ignores auto-repeat (echo).
## - Timestamps come from `clock` (microseconds). Phase 2 swaps in the song clock.
## - On focus loss (Win key, Alt+Tab...) every held key gets a synthetic release, because the real
##   release will never reach the game. `focus_lost` lets gameplay pause.
## - Events are not consumed: UI still receives them.

signal key_changed(event: KeyEvent)
signal focus_lost
signal focus_gained

var keyboard: IsoKeyboard
var clock: Callable = Callable(Time, "get_ticks_usec")

var _held: Dictionary = {}  # key_id -> press time (usec)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if keyboard == null:
		keyboard = IsoKeyboard.load_default()
	if not keyboard.is_valid():
		push_error("Invalid key table: %s" % ", ".join(keyboard.errors))


func _input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event != null:
		handle_key(key_event.physical_keycode, key_event.pressed, key_event.echo, clock.call())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all(clock.call())
		focus_lost.emit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focus_gained.emit()


## Core of the service, callable directly from tests.
## Returns the emitted event, or null when the key change is ignored.
func handle_key(physical_keycode: int, pressed: bool, echo: bool, time_usec: int) -> KeyEvent:
	if echo or keyboard == null:
		return null
	var key := keyboard.key_for_keycode(physical_keycode)
	if key == null:
		return null
	if pressed == _held.has(key.id):
		return null  # press while already down, or release of a key pressed before focus
	if pressed:
		_held[key.id] = time_usec
	else:
		_held.erase(key.id)
	var ev := KeyEvent.new(key.id, pressed, time_usec)
	key_changed.emit(ev)
	return ev


## Emit a synthetic release for every held key (sorted by id for determinism).
func release_all(time_usec: int) -> Array[KeyEvent]:
	var released: Array[KeyEvent] = []
	var ids: Array = _held.keys()
	ids.sort()
	for id: String in ids:
		_held.erase(id)
		var ev := KeyEvent.new(id, false, time_usec, true)
		released.append(ev)
		key_changed.emit(ev)
	return released


func is_held(key_id: String) -> bool:
	return _held.has(key_id)


## Ids of every key currently held, sorted.
func held_keys() -> PackedStringArray:
	var ids := PackedStringArray(_held.keys())
	ids.sort()
	return ids
