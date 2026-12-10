from __future__ import annotations

from pathlib import Path

import numpy as np
import pytest

from guitar_real_tools.audio.decode import load_audio, write_audio
from tests.conftest import sine


@pytest.mark.parametrize("ext", ["wav", "ogg", "mp3"])
def test_round_trip_keeps_shape_and_rate(tmp_path: Path, ext: str) -> None:
    audio = sine(440.0, 1.0)
    path = tmp_path / f"tone.{ext}"
    write_audio(path, audio, 44100)

    decoded, rate = load_audio(path)

    assert rate == 44100
    assert decoded.shape[0] == 2
    # lossy codecs add encoder delay/padding; length must stay within ~60 ms
    assert abs(decoded.shape[1] - audio.shape[1]) < 0.06 * 44100
    assert decoded.dtype == np.float32


def test_writer_normalizes_overshoot(tmp_path: Path) -> None:
    audio = sine(220.0, 0.2) * 3.0
    write_audio(tmp_path / "loud.wav", audio, 44100)
    decoded, _ = load_audio(tmp_path / "loud.wav")
    assert np.max(np.abs(decoded)) <= 1.0


def test_song_length_ogg_is_written(tmp_path: Path) -> None:
    """Regression: a one-shot write of ~5 min of OGG crashed libsndfile (SIGSEGV)."""
    audio = sine(440.0, 320.0)
    write_audio(tmp_path / "long.ogg", audio, 44100)
    decoded, _ = load_audio(tmp_path / "long.ogg")
    assert abs(decoded.shape[1] - audio.shape[1]) < 0.06 * 44100


@pytest.mark.ml
def test_separation_returns_guitar_and_backing() -> None:
    from guitar_real_tools.audio.separate import separate

    stems = separate(sine(196.0, 3.0), 44100)

    assert "guitar" in stems.stems
    assert stems.guitar.shape == stems.backing.shape
    assert stems.guitar.shape[0] == 2
