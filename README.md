# guitar-real

A Windows rhythm game that turns a full ISO/IEC 9995 keyboard (48 keys) into a guitar fretboard:
every pitch of a song's guitar part maps to a real key, using an isomorphic layout tuned in fourths.

Status: **Phase 0 (bootstrap)**. See [CLAUDE.md](CLAUDE.md) for the design, roadmap and conventions.

## Setup (WSL/Linux, for development)

```bash
scripts/setup_godot.sh            # pinned Godot for headless tests -> .tools/godot/godot
cd tools && uv sync --extra ml    # Python 3.11 pipeline (+ torch/Demucs)
cd .. && scripts/check.sh         # run every lint and test
```

Open `game/` in the Godot 4.8 editor **on Windows** to run the game.

## Songs

The game ships with no songs. Put your own audio (and optionally a Guitar Pro tab) in
`library/<song-slug>/`. That folder is git-ignored: never commit copyrighted material.
