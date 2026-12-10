class_name KeyDef
extends RefCounted
## One physical key of the ISO/IEC 9995 keyboard, as described in res://data/iso9995_keys.json.

enum Role { NOTE, META, FRAME }

const ROW_INDEX: Dictionary = {"B": 0, "C": 1, "D": 2, "E": 3}
const SEMITONES_PER_ROW: int = 5

## ISO position id for note keys ("E00".."B10"); a symbolic id for the others ("SPACE", "ESC"...).
var id: String = ""
var role: Role = Role.FRAME
## "B".."E" for note keys, "" otherwise.
var row: String = ""
## ISO column number for note keys, -1 otherwise.
var col: int = -1
## Physical keycode matched against InputEventKey.physical_keycode. KEY_NONE for frame keys.
var keycode: Key = KEY_NONE
## Windows set-1 make code, -1 when unknown.
var win_scancode: int = -1
## Fixed legend for meta/frame keys. Note keys get theirs from the OS layout (KeyLegends).
var label: String = ""
## Key outline in key units. Usually one rect; ISO Enter has two.
var rects: Array[Rect2] = []


func is_note() -> bool:
	return role == Role.NOTE


## Semitones above the window base: row_index * 5 + column (isomorphic fourths, CLAUDE.md §2.2).
func pitch_offset() -> int:
	assert(is_note(), "pitch_offset() is only defined for note keys")
	return int(ROW_INDEX[row]) * SEMITONES_PER_ROW + col


func bounds() -> Rect2:
	var total: Rect2 = rects[0]
	for r: Rect2 in rects:
		total = total.merge(r)
	return total
