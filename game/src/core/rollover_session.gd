class_name RolloverSession
extends RefCounted
## Key-rollover test logic (CLAUDE.md §2.7). Pure: feed it the set of held keys after every change.
##
## For each prompted shape the player presses and holds all its keys, then releases them all.
## A trial passes when every key of the shape was registered at the same time. Keys of the shape
## that never registered together with the rest are reported as dropped.

enum Outcome { PENDING, PASSED, FAILED, SKIPPED }

## Shapes from small to large. Includes "three corners of a rectangle" shapes: the classic
## trigger for matrix ghosting, where keyboards block the third key.
const DEFAULT_SHAPES: Array = [
	["C05", "C06"],
	["B03", "C05"],
	["B03", "C05", "D05"],
	["C02", "C04", "D02"],
	["D03", "D06", "E03"],
	["C02", "C04", "D02", "D04"],
	["B02", "C03", "D04", "E05"],
	["B03", "C05", "D05", "C07", "D08"],
	["B01", "B05", "C03", "D07", "E09"],
	["B02", "C04", "D04", "E06", "D07", "E09"],
	["C01", "C02", "C03", "C04", "D07", "D08"],
]

var shapes: Array[PackedStringArray]
## One entry per finished trial: {shape, outcome, registered, dropped}.
var results: Array[Dictionary] = []

var _index: int = 0
var _best: PackedStringArray = []
var _armed: bool = false


## `p_shapes` empty = DEFAULT_SHAPES.
func _init(p_shapes: Array[PackedStringArray] = []) -> void:
	shapes = p_shapes if not p_shapes.is_empty() else default_shapes()


static func default_shapes() -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for shape: Array in DEFAULT_SHAPES:
		out.append(PackedStringArray(shape))
	return out


func is_finished() -> bool:
	return _index >= shapes.size()


func current_shape() -> PackedStringArray:
	return PackedStringArray() if is_finished() else shapes[_index]


func trial_number() -> int:
	return _index + 1


## Keys of the current shape registered together so far (best moment of this attempt).
func best_registered() -> PackedStringArray:
	return _best


## Call after every key change with every key currently held. Returns the outcome of the trial
## when this update finished it, otherwise PENDING.
func update(held: PackedStringArray) -> Outcome:
	if is_finished():
		return Outcome.PENDING
	var shape := current_shape()
	var hits := PackedStringArray()
	for id: String in shape:
		if held.has(id):
			hits.append(id)
	if hits.size() > _best.size():
		_best = hits
	if not hits.is_empty():
		_armed = true
	if held.is_empty() and _armed:
		return _finish(Outcome.PASSED if _best.size() == shape.size() else Outcome.FAILED)
	return Outcome.PENDING


## Give up on the current shape (e.g. physically awkward). Skipped trials don't affect the limit.
func skip() -> void:
	if not is_finished():
		_finish(Outcome.SKIPPED)


## Largest chord size N such that every tried shape of size <= N passed. 0 when nothing passed.
func rollover_limit() -> int:
	var sizes: Dictionary = {}  # size -> all passed?
	for r: Dictionary in results:
		var outcome: Outcome = r["outcome"]
		if outcome == Outcome.SKIPPED:
			continue
		var n: int = (r["shape"] as PackedStringArray).size()
		sizes[n] = bool(sizes.get(n, true)) and outcome == Outcome.PASSED
	var limit := 0
	var ordered: Array = sizes.keys()
	ordered.sort()
	for n: int in ordered:
		if not sizes[n]:
			break
		limit = n
	return limit


## Shapes that failed, with their dropped keys: [{shape, dropped}].
func failures() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in results:
		if r["outcome"] == Outcome.FAILED:
			out.append({"shape": r["shape"], "dropped": r["dropped"]})
	return out


func _finish(outcome: Outcome) -> Outcome:
	var shape := current_shape()
	var dropped := PackedStringArray()
	for id: String in shape:
		if not _best.has(id):
			dropped.append(id)
	results.append({"shape": shape, "outcome": outcome, "registered": _best, "dropped": dropped})
	_index += 1
	_best = PackedStringArray()
	_armed = false
	return outcome
