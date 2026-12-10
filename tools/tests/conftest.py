from __future__ import annotations

import importlib.util

import numpy as np
import pytest

HAS_ML = importlib.util.find_spec("torch") is not None and (
    importlib.util.find_spec("demucs") is not None
)


def pytest_collection_modifyitems(config: pytest.Config, items: list[pytest.Item]) -> None:
    if HAS_ML:
        return
    skip = pytest.mark.skip(reason="needs the 'ml' extra: uv sync --extra ml")
    for item in items:
        if "ml" in item.keywords:
            item.add_marker(skip)


def sine(freq: float, seconds: float, sample_rate: int = 44100, channels: int = 2) -> np.ndarray:
    t = np.arange(int(seconds * sample_rate), dtype=np.float32) / sample_rate
    mono = 0.5 * np.sin(2 * np.pi * freq * t).astype(np.float32)
    return np.tile(mono, (channels, 1))
