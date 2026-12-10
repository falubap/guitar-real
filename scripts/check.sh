#!/usr/bin/env bash
# Run every lint + test in the repo. Usage: scripts/check.sh   (exit code != 0 on any failure)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$ROOT/.tools/godot/godot}"
cd "$ROOT"

step() { printf '\n\033[1m== %s ==\033[0m\n' "$1"; }

step "GDScript lint"
uv run --project tools gdlint game/src game/scenes game/tests
uv run --project tools gdformat --check game/src game/scenes game/tests

step "Python lint + types"
(cd tools && uv run ruff check . && uv run ruff format --check . && uv run mypy)

step "Python tests"
(cd tools && uv run pytest -q)

step "Godot import + GUT"
"$GODOT" --headless --path game --import >/dev/null 2>&1
"$GODOT" --headless --path game -s addons/gut/gut_cmdln.gd

printf '\n\033[32mAll checks passed.\033[0m\n'
