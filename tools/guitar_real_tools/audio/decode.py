"""Audio decoding/encoding through libsndfile (MP3, OGG, FLAC, WAV). No ffmpeg required."""

from __future__ import annotations

from pathlib import Path

import numpy as np
import numpy.typing as npt
import soundfile as sf

# libsndfile 1.2.x segfaults when a long OGG/Vorbis buffer is written in a single call.
# Writing in blocks avoids it (regression test: tests/test_audio.py).
_WRITE_BLOCK_FRAMES = 65536

Audio = npt.NDArray[np.float32]
"""Audio buffer shaped (channels, samples), float32 in [-1, 1]."""


def load_audio(path: Path) -> tuple[Audio, int]:
    """Decode an audio file. Returns (audio shaped (channels, samples), sample_rate)."""
    data, sample_rate = sf.read(str(path), dtype="float32", always_2d=True)
    return np.ascontiguousarray(data.T), int(sample_rate)


def write_audio(path: Path, audio: Audio, sample_rate: int) -> None:
    """Encode audio shaped (channels, samples). Format comes from the extension (.ogg = Vorbis)."""
    path.parent.mkdir(parents=True, exist_ok=True)
    peak = float(np.max(np.abs(audio))) if audio.size else 0.0
    if peak > 1.0:  # stems can overshoot slightly after separation; avoid encoder clipping
        audio = audio / peak
    frames = np.ascontiguousarray(audio.T)
    with sf.SoundFile(str(path), "w", samplerate=sample_rate, channels=frames.shape[1]) as out:
        for start in range(0, frames.shape[0], _WRITE_BLOCK_FRAMES):
            out.write(frames[start : start + _WRITE_BLOCK_FRAMES])
