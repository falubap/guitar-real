"""Phase 0 spike: PyGuitarPro can write and read a GP5 file with notes and a bend."""

from __future__ import annotations

from pathlib import Path

import guitarpro as gp


def _note_pitches(song: gp.Song) -> list[int]:
    track = song.tracks[0]
    tuning = {s.number: s.value for s in track.strings}
    return [
        tuning[note.string] + note.value
        for measure in track.measures
        for voice in measure.voices
        for beat in voice.beats
        for note in beat.notes
    ]


def test_gp5_round_trip_with_bend(tmp_path: Path) -> None:
    song = gp.Song(title="fixture")
    voice = song.tracks[0].measures[0].voices[0]
    beat = gp.Beat(voice, duration=gp.Duration(value=4))
    bend = gp.BendEffect(
        type=gp.BendType.bend,
        value=100,
        points=[gp.BendPoint(0, 0), gp.BendPoint(6, 100), gp.BendPoint(12, 100)],
    )
    beat.notes.append(gp.Note(beat, value=7, string=3, effect=gp.NoteEffect(bend=bend)))
    voice.beats.append(beat)

    path = tmp_path / "fixture.gp5"
    gp.write(song, str(path))
    loaded = gp.parse(str(path))

    assert _note_pitches(loaded) == [55 + 7]  # G string (MIDI 55) fret 7 = D4
    note = loaded.tracks[0].measures[0].voices[0].beats[0].notes[0]
    assert note.effect.bend is not None
    assert note.effect.bend.points[-1].value == 100
