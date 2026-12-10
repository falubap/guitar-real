"""`grtools`: guitar-real import pipeline."""

from __future__ import annotations

import argparse
import time
from pathlib import Path

from guitar_real_tools import CHART_FORMAT, CHART_FORMAT_VERSION


def _cmd_separate(args: argparse.Namespace) -> int:
    from guitar_real_tools.audio.decode import load_audio, write_audio
    from guitar_real_tools.audio.separate import separate

    started = time.perf_counter()
    audio, sample_rate = load_audio(args.audio)
    print(f"decoded {args.audio.name}: {audio.shape[1] / sample_rate:.1f}s @ {sample_rate} Hz")
    stems = separate(audio, sample_rate, model=args.model, device=args.device, progress=True)
    out: Path = args.output
    write_audio(out / "guitar.ogg", stems.guitar, stems.sample_rate)
    write_audio(out / "backing.ogg", stems.backing, stems.sample_rate)
    if args.all_stems:
        for name, stem in stems.stems.items():
            write_audio(out / "all" / f"{name}.ogg", stem, stems.sample_rate)
    print(f"stems written to {out} in {time.perf_counter() - started:.1f}s")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="grtools", description=__doc__)
    parser.add_argument(
        "--version",
        action="version",
        version=f"grtools 0.1.0 ({CHART_FORMAT} v{CHART_FORMAT_VERSION})",
    )
    sub = parser.add_subparsers(dest="command")

    sep = sub.add_parser("separate", help="split a song into guitar + backing stems (needs 'ml')")
    sep.add_argument("audio", type=Path)
    sep.add_argument("-o", "--output", type=Path, required=True, help="stems output folder")
    sep.add_argument("--model", default="htdemucs_6s")
    sep.add_argument("--device", default=None, help="cuda | cpu (default: auto)")
    sep.add_argument("--all-stems", action="store_true", help="also write every raw stem")
    sep.set_defaults(func=_cmd_separate)
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    if args.command is None:
        parser.print_help()
        return 0
    result: int = args.func(args)
    return result
