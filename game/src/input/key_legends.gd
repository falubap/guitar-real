class_name KeyLegends
extends RefCounted
## Legends (the character printed on a key) for the user's active keyboard layout.
## Gameplay never depends on these: they are display only.


## Legend of every key, by key id.
static func for_keyboard(keyboard: IsoKeyboard) -> Dictionary:
	var result: Dictionary = {}
	for key: KeyDef in keyboard.keys:
		result[key.id] = label_for(key)
	return result


static func label_for(key: KeyDef) -> String:
	if not key.label.is_empty() or key.keycode == KEY_NONE:
		return key.label
	var shown: Key = key.keycode
	# The layout API is unavailable in headless runs (layout count 0): fall back to the US legend.
	if DisplayServer.keyboard_get_layout_count() > 0:
		var localized := DisplayServer.keyboard_get_label_from_physical(key.keycode)
		if localized != KEY_NONE:
			shown = localized
	return legend_for_keycode(shown)


## Printable keys are their unicode character; special keys use Godot's name.
static func legend_for_keycode(keycode: Key) -> String:
	if keycode & KEY_SPECIAL == 0 and keycode >= 32:
		return char(keycode)
	return OS.get_keycode_string(keycode)


## Name of the active layout, e.g. "Portuguese (Brazil ABNT2)", or "" when unknown.
static func current_layout_name() -> String:
	if DisplayServer.keyboard_get_layout_count() == 0:
		return ""
	return DisplayServer.keyboard_get_layout_name(DisplayServer.keyboard_get_current_layout())
