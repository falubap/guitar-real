"""The shared ISO/IEC 9995 key table (game/data/iso9995_keys.json), seen from the pipeline."""

from __future__ import annotations

import json
from dataclasses import dataclass
from pathlib import Path

DEFAULT_KEY_TABLE = Path(__file__).resolve().parents[3] / "game" / "data" / "iso9995_keys.json"
FORMAT_ID = "iso9995_keys"
VERSION = 1


@dataclass(frozen=True)
class NoteKey:
    id: str  # ISO position, e.g. "C05"
    row: str  # "B".."E"
    col: int
    pitch_offset: int  # semitones above the window base


def load_note_keys(path: Path = DEFAULT_KEY_TABLE) -> list[NoteKey]:
    """The 48 playable keys, with pitch offsets computed from the table's mapping block."""
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("format") != FORMAT_ID or data.get("version") != VERSION:
        raise ValueError(f"unsupported key table: {path}")
    mapping = data["mapping"]
    row_index: dict[str, int] = mapping["row_index"]
    per_row: int = mapping["semitones_per_row"]
    per_col: int = mapping["semitones_per_col"]
    return [
        NoteKey(
            id=k["id"],
            row=k["row"],
            col=k["col"],
            pitch_offset=row_index[k["row"]] * per_row + k["col"] * per_col,
        )
        for k in data["keys"]
        if k["role"] == "note"
    ]
