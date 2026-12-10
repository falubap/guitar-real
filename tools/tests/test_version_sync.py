"""The Python tools and the game must agree on the chart format version."""

import re
from pathlib import Path

from guitar_real_tools import CHART_FORMAT_VERSION

GAME_CHART_FORMAT = (
    Path(__file__).resolve().parents[2] / "game" / "src" / "core" / "chart_format.gd"
)


def test_chart_format_version_matches_game() -> None:
    source = GAME_CHART_FORMAT.read_text(encoding="utf-8")
    match = re.search(r"const VERSION: int = (\d+)", source)
    assert match is not None, "VERSION constant not found in chart_format.gd"
    assert int(match.group(1)) == CHART_FORMAT_VERSION


def test_cli_runs() -> None:
    from guitar_real_tools.cli import main

    assert main([]) == 0
