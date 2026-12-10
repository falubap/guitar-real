class_name KeyboardView
extends Control
## Draws the staggered ISO keyboard with the active layout's legends.
## Note keys carry a stripe in their row ("string") colour; pressed and hinted keys light up.

const ROW_COLORS: Dictionary = {
	"E": Color("e06c75"),
	"D": Color("e5c07b"),
	"C": Color("98c379"),
	"B": Color("61afef"),
}
const NOTE_COLOR: Color = Color(0.22, 0.23, 0.28)
const OTHER_COLOR: Color = Color(0.14, 0.15, 0.18)
const META_PRESSED_COLOR: Color = Color(0.85, 0.85, 0.9)
const OUTLINE_COLOR: Color = Color(0.05, 0.05, 0.07)
const TEXT_COLOR: Color = Color(0.92, 0.92, 0.95)
const DIM_TEXT_COLOR: Color = Color(0.55, 0.56, 0.62)
const LIT_TEXT_COLOR: Color = Color(0.08, 0.08, 0.1)
const GAP: float = 0.08  # gap between keys, in key units
const LAYOUT_POLL_SECONDS: float = 0.5
const MIN_UNIT_PX: float = 12.0

@export var show_iso_ids: bool = true

var keyboard: IsoKeyboard
var legends: Dictionary = {}  # key id -> String

var _pressed: Dictionary = {}  # key id -> true
var _hints: Dictionary = {}  # key id -> Color
var _layout_index: int = -2
var _layout_poll: float = 0.0


func setup(p_keyboard: IsoKeyboard) -> void:
	keyboard = p_keyboard
	refresh_legends()


func refresh_legends() -> void:
	if keyboard != null:
		legends = KeyLegends.for_keyboard(keyboard)
	queue_redraw()


func set_pressed(key_id: String, down: bool) -> void:
	if down:
		_pressed[key_id] = true
	else:
		_pressed.erase(key_id)
	queue_redraw()


func clear_pressed() -> void:
	_pressed.clear()
	queue_redraw()


func set_hint(key_id: String, color: Color) -> void:
	_hints[key_id] = color
	queue_redraw()


func clear_hints() -> void:
	_hints.clear()
	queue_redraw()


func _process(delta: float) -> void:
	# The user may switch layout (e.g. Win+Space) while the game runs: keep legends current.
	_layout_poll -= delta
	if _layout_poll > 0.0:
		return
	_layout_poll = LAYOUT_POLL_SECONDS
	var current := DisplayServer.keyboard_get_current_layout()
	if current != _layout_index:
		_layout_index = current
		refresh_legends()


func _draw() -> void:
	if keyboard == null or keyboard.keys.is_empty():
		return
	var area := keyboard.bounds()
	var unit := minf(size.x / area.size.x, size.y / area.size.y)
	if unit < MIN_UNIT_PX:
		return  # not laid out yet, or too small to be readable
	var origin := (size - area.size * unit) * 0.5 - area.position * unit
	var font := get_theme_default_font()
	for key: KeyDef in keyboard.keys:
		_draw_key(key, origin, unit, font)


func _draw_key(key: KeyDef, origin: Vector2, unit: float, font: Font) -> void:
	var fill := _fill_color(key)
	var inset := GAP * unit * 0.5
	var outline := _outline_points(key, origin, unit, inset)
	draw_colored_polygon(outline, fill)
	outline.append(outline[0])
	draw_polyline(outline, OUTLINE_COLOR, 2.0)
	var first := Rect2(origin + key.rects[0].position * unit, key.rects[0].size * unit).grow(-inset)
	if key.is_note():
		var stripe := Rect2(first.position.x, first.end.y - unit * 0.1, first.size.x, unit * 0.1)
		draw_rect(stripe, ROW_COLORS.get(key.row, Color.WHITE))
	var lit := _pressed.has(key.id) or _hints.has(key.id)
	var legend: String = legends.get(key.id, key.label)
	var font_size := int(unit * (0.4 if key.is_note() else 0.24))
	var text_pos := first.position + Vector2(0, first.size.y * 0.5 + font_size * 0.35)
	draw_string(
		font,
		text_pos,
		legend,
		HORIZONTAL_ALIGNMENT_CENTER,
		first.size.x,
		font_size,
		LIT_TEXT_COLOR if lit else TEXT_COLOR
	)
	if show_iso_ids and key.is_note():
		var id_size := int(unit * 0.2)
		draw_string(
			font,
			first.position + Vector2(unit * 0.08, id_size * 1.1),
			key.id,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			id_size,
			LIT_TEXT_COLOR if lit else DIM_TEXT_COLOR
		)


## Key outline in pixels. One rect, or the ISO Enter L-shape (top rect + narrower,
## right-aligned bottom rect), inset by `inset` on every side.
func _outline_points(key: KeyDef, origin: Vector2, unit: float, inset: float) -> PackedVector2Array:
	var top := Rect2(origin + key.rects[0].position * unit, key.rects[0].size * unit)
	if key.rects.size() == 1:
		var r := top.grow(-inset)
		return PackedVector2Array(
			[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		)
	var bottom := Rect2(origin + key.rects[1].position * unit, key.rects[1].size * unit)
	return PackedVector2Array(
		[
			Vector2(top.position.x + inset, top.position.y + inset),
			Vector2(top.end.x - inset, top.position.y + inset),
			Vector2(bottom.end.x - inset, bottom.end.y - inset),
			Vector2(bottom.position.x + inset, bottom.end.y - inset),
			Vector2(bottom.position.x + inset, top.end.y - inset),
			Vector2(top.position.x + inset, top.end.y - inset),
		]
	)


func _fill_color(key: KeyDef) -> Color:
	if _pressed.has(key.id):
		return ROW_COLORS.get(key.row, META_PRESSED_COLOR)
	if _hints.has(key.id):
		return _hints[key.id]
	return NOTE_COLOR if key.is_note() else OTHER_COLOR
