"""Contract with the game: same 48 keys, same isomorphic-fourths pitch offsets."""

from guitar_real_tools.mapper.key_table import load_note_keys


def test_48_unique_note_keys() -> None:
    keys = load_note_keys()
    assert len(keys) == 48
    assert len({k.id for k in keys}) == 48
    assert {k.row for k in keys} == {"B", "C", "D", "E"}


def test_pitch_offsets_match_game_formula() -> None:
    by_id = {k.id: k.pitch_offset for k in load_note_keys()}
    assert by_id["B00"] == 0
    assert by_id["C01"] == 6
    assert by_id["D01"] == 11
    assert by_id["E00"] == 15
    assert by_id["E12"] == 27


def test_window_covers_28_semitones() -> None:
    assert {k.pitch_offset for k in load_note_keys()} == set(range(28))
