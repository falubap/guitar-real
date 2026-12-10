#!/usr/bin/env bash
# Download the pinned Godot (Linux, for headless tests) into .tools/godot/. Verifies the SHA-512.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/.godot-version")"   # e.g. 4.8-stable
DEST="$ROOT/.tools/godot"
BIN="$DEST/godot"
if [[ -x "$BIN" ]] && "$BIN" --version | grep -q "^${VERSION%-*}\.${VERSION#*-}"; then
  echo "Godot $VERSION already installed at $BIN"; exit 0
fi
mkdir -p "$DEST" && cd "$DEST"
BASE="https://github.com/godotengine/godot/releases/download/$VERSION"
ZIP="Godot_v${VERSION}_linux.x86_64.zip"
curl -sSLf -o "$ZIP" "$BASE/$ZIP"
curl -sSLf -o SHA512-SUMS.txt "$BASE/SHA512-SUMS.txt"
grep " $ZIP\$" SHA512-SUMS.txt | sha512sum -c -
unzip -oq "$ZIP" && rm "$ZIP"
mv "Godot_v${VERSION}_linux.x86_64" godot
"$BIN" --version
