"""Source separation with Demucs. Needs the `ml` extra (torch + demucs)."""

from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from guitar_real_tools.audio.decode import Audio

DEFAULT_MODEL = "htdemucs_6s"  # 6-stem model: drums, bass, other, vocals, guitar, piano
GUITAR_STEM = "guitar"


@dataclass(frozen=True)
class Stems:
    sample_rate: int
    stems: dict[str, Audio]

    @property
    def guitar(self) -> Audio:
        return self.stems[GUITAR_STEM]

    @property
    def backing(self) -> Audio:
        """Every stem except guitar, mixed together."""
        others = [audio for name, audio in self.stems.items() if name != GUITAR_STEM]
        mixed: Audio = np.sum(others, axis=0, dtype=np.float32)
        return mixed


def separate(
    audio: Audio,
    sample_rate: int,
    model: str = DEFAULT_MODEL,
    device: str | None = None,
    progress: bool = False,
) -> Stems:
    """Split a mix into stems. `device` defaults to CUDA when available."""
    import torch  # lazy: keeps the core package importable without the ml extra
    from demucs.api import Separator

    if device is None:
        device = "cuda" if torch.cuda.is_available() else "cpu"
    separator = Separator(model=model, device=device, progress=progress)
    with torch.inference_mode():
        _, raw = separator.separate_tensor(torch.from_numpy(audio), sample_rate)
    stems = {name: t.detach().cpu().numpy().astype(np.float32) for name, t in raw.items()}
    return Stems(sample_rate=int(separator.samplerate), stems=stems)
