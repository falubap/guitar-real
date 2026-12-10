# CLAUDE.md — guitar-real

Guidance for Claude Code (and humans) working in this repository. Read this fully before making changes.
Keep it current: when a phase step is done, tick its checkbox; when a decision changes, update the Decision Log.

---

## 1. Vision

A Windows PC rhythm game in the spirit of guitar rhythm games, but with **realistic note mapping**: instead of
5–6 abstract lanes, the player uses the **whole alphanumeric section of an ISO/IEC 9995 keyboard (48 keys)**
as a fretboard. Every distinct pitch in a song maps to a specific key, so playing a chart feels like playing
the actual guitar part, not a simplified approximation of it.

### Hard constraints
- **Windows only** (Windows 10/11, x64). No Linux/macOS builds, no consoles, no mobile, no web.
- **Keyboard only**: no guitar controllers or gamepads. The keyboard is the instrument.
- **Physical keys, not characters**: gameplay binds to **physical key positions (scancodes)**, so the same
  chart plays identically on QWERTY, QWERTZ, AZERTY, ABNT2, Nordic, etc. The legend shown on screen comes
  from the user's active Windows keyboard layout.
- **Songs are user imports only.** The game ships with **no songs**. The user gives it an audio file (MP3/OGG/
  WAV), and the import pipeline builds the chart. A tab file (Guitar Pro/MIDI) may be added to improve
  accuracy, but it is optional.
- **Never commit user songs, generated stems or charts made from them.** They are copyrighted and live only
  in the git-ignored `library/` folder. Test fixtures are synthesized programmatically.
- **Original presentation**: no names, logos, UI styles or assets of existing commercial rhythm games.

### MVP target song
**Vertical slice (DECIDED, D12): the first solo of *The Temple of Hate* (Angra).**
- Audio: `library/temple-of-hate/song.mp3` (320 kbps, 5:13).
- Tab: `library/temple-of-hate/tab/opensheets-temple-of-hate.gp5`, "Temple Of Hate (1st Solo)": 17 measures,
  1 track, ♩=220, 260 notes, nearly all legato 16ths (tapping), range E3–B5 (31 semitones, so at least one
  window shift).
- The chart is built from the **tab** (accurate notes and techniques), aligned to the MP3 (real timing).
  The tab covers only part of the song, so the importer **locates the excerpt in the recording**
  (subsequence DTW). A song is then played from just before the excerpt to just after it.
  Partial tabs (solos only) are a supported, first-class case.
- The MVP is done when this solo imports end to end and is playable (see §6, "MVP milestone").
- Afterwards: the full song as one part (§2.6), once a complete multi-track tab exists. The user would
  provide it (e.g. the Ultimate Guitar download); Claude never scrapes or downloads tabs.
- Audio transcription is the fallback path for songs without a tab and is **post-MVP**.

---

## 2. Core concept: the keyboard as a fretboard

### 2.1 ISO/IEC 9995 playable key set (48 keys)
ISO 9995-1 names keys by row letter + column number. The playable keys are the four character rows:

| Row | Positions    | Keys | Guitar role |
|-----|--------------|------|-------------|
| E   | E00–E12      | 13   | highest "string" |
| D   | D01–D12      | 12   | 3rd "string" |
| C   | C01–C12      | 12   | 2nd "string" (C12 = ISO key left of Enter) |
| B   | B00–B10      | 11   | lowest "string" (B00 = ISO key right of left Shift) |

Row A (space bar, modifiers) and the function keys are **not** note keys. They are reserved for meta
actions (strum in Pro mode, position shift in Pro mode, pause). Never put notes on modifiers: Windows ties them
to shortcuts and accessibility features (Sticky Keys, Filter Keys, Alt+Tab, Win key, Game Bar).

The canonical key table (ISO position, Godot physical keycode, Windows scancode, physical geometry for
drawing, row, column) lives in `game/data/iso9995_keys.json`. Every system reads key identity from that file.
No hard-coded keycodes anywhere else.

### 2.2 Mapping: isomorphic fourths (DECIDED)
Guitar strings are tuned in fourths (except G→B). We copy that geometry directly:

```
pitch(row, col) = window_base + 5 * row_index + col
row_index: B=0, C=1, D=2, E=3        col: the ISO column number (00..12)
```

- Moving one key right = one fret up (+1 semitone).
- Moving one row up = next string (+5 semitones, a perfect fourth).
- Most pitches have more than one key within a window (e.g. B05 == C00-equivalent). The mapper picks
  among them, just as a guitarist picks a string. Prefer the key that keeps the hand compact and
  minimizes jumps.
- The ISO row stagger makes "same fret" columns lean diagonally, like fanned frets. That is accepted;
  the on-screen keyboard is drawn with the real stagger so the player's eyes and fingers agree.
- One **window** covers `window_base … window_base + 27` (28 semitones, about 2.3 octaves). A guitar covers
  about 4 octaves, so charts include **position shifts** (a new `window_base`), just as a guitarist moves
  their hand along the neck. Shifts appear on the highway ahead of time.
  - Standard mode: shifts happen automatically and are only shown.
  - Pro mode: the player triggers each shift with a meta key.
- The mapping is pitch-based, so it works the same whether notes came from audio transcription or from a
  tab file. Source string/fret data is optional metadata.

### 2.3 Bends, vibrato and slides (DECIDED)
A bend is a continuous pitch change. How it is charted depends on how long the pitch stays at each
semitone it passes through:

- **Fast bend** (the pitch reaches its target in less than `BEND_FAST_MS`, default 150 ms, *or* no
  intermediate/target semitone is held at least `BEND_STEP_MS`): becomes **one long single key**, a sustain
  on the key of the starting pitch. It is drawn with a bend marker showing the target pitch. The player
  only holds the key.
- **Long bend** (the pitch rests on semitones for at least `BEND_STEP_MS`, default 100 ms): **split into
  different keys**, one per semitone that was held long enough, in order. The player moves across them
  legato: each new key must be pressed within the judgement window, without re-picking, while the
  previous key may still be held. Release bends work the same way in reverse.
- **Vibrato** (pitch oscillating about one semitone or less around a center): always one long single key
  with a vibrato marker.
- **Slides** follow the same rule. Fast slides become start key + target key; slow slides become a
  chromatic run of keys.
- The thresholds are tunable per chart (`meta.bend_fast_ms`, `meta.bend_step_ms`). The converter report
  lists every bend and the decision made for it.

### 2.4 Difficulty without breaking realism
Lower difficulties **remove** notes rather than invent fake ones:
- Thin out density (keep downbeats and accents first).
- Reduce chords to the root, or root + fifth.
- Constrain the key spread (for example Easy uses only rows C and D and fewer columns) by octave-folding
  the remaining notes into the allowed area.
- Expert = every note of the merged part.

### 2.6 One part per song (DECIDED)
Each song has exactly **one playable guitar part**. When the source has several guitar tracks (e.g. lead +
rhythm), they are merged. A plain union of both tracks is not allowed: two guitars at once are unplayable
and don't feel like playing a guitar. Merge policy (proposed defaults; tune them by playtesting):
- Decide **per measure** which track is *featured*, and chart only that track's notes in that measure.
- The lead track wins when it has notes in that measure and is not a duplicate of the rhythm track (solos,
  melodies, fills). Otherwise the rhythm track wins.
- If the tracks play the same line (unison), keep one copy. If they play harmonies (e.g. parallel thirds),
  keep the upper voice.
- Avoid switching tracks on every measure: require a minimum run of 2 measures, unless one track is silent.
- Manual overrides are measure ranges → track, stored in `library/<slug>/part_overrides.json`, so the
  merge can be fixed without editing notes.
- The import report lists the chosen track for every measure.

### 2.7 Hardware reality: key rollover
Many keyboards cannot register certain 3+ key combinations (ghosting, limited rollover). Rules:
- Ship a **rollover test screen** (Phase 1). Save the detected limit in the user profile.
- The chart converter checks every chord against a "safe chord" policy. Chords above the user's rollover
  limit are reduced at load time, and the player is told why.

---

## 3. Tech stack

| Area | Choice | Why |
|------|--------|-----|
| Game engine | **Godot 4.8-stable** (pinned in `.godot-version`; `scripts/setup_godot.sh` installs it), Windows export only, `gl_compatibility` renderer | Free, light, has an editor, exposes physical keycodes and layout-aware key labels, gives precise audio-clock access, loads MP3/OGG at runtime |
| Game language | **GDScript with static typing everywhere** | No .NET dependency, fast iteration |
| Game tests | **GUT 9.6.1** (vendored in `game/addons/gut`), run headless | CI-friendly; a failing test exits 1 |
| Import pipeline | **Python** in `tools/`, managed with `uv`. **Python 3.11** (pinned in `tools/.python-version`; verified with Demucs 4.1 + torch 2.15. Recheck when basic-pitch is added). Heavy ML packages are in the optional `ml` extra | This is where the music-ML ecosystem lives |
| Audio decode/encode | `soundfile` (bundled libsndfile 1.2.2, decodes MP3 itself). **No ffmpeg needed**: Demucs gets in-memory arrays. Always write OGG in blocks (`write_audio`), because one-shot long writes segfault | Fewer system dependencies on Windows |
| Tab import (**MVP path**) | `PyGuitarPro` for `.gp3/.gp4/.gp5`. For `.gpx`/`.gp` (GP6+): convert with the MuseScore 4 CLI to MusicXML and parse with `music21`, or ask the user to export as GP5 | Accurate notes, tuning, string/fret and techniques (bends, slides, HO/PO, PM, vibrato) |
| Tab ↔ audio alignment | Render the tab to audio (simple Karplus-Strong synth) → chroma/onset features → **DTW** (`librosa.sequence.dtw`) against the guitar stem → warped tempo map | Tab tempos rarely match a real recording exactly |
| Source separation | **Demucs** `htdemucs_6s` (has a guitar stem) | Guitar stem for alignment and muting on a miss |
| Beat/tempo tracking | `librosa` first; `beat_this` as an upgrade if needed | Initial tempo estimate and sanity check for the alignment |
| Note transcription (post-MVP) | **Spotify basic-pitch** (polyphonic, with pitch-bend output) | Fallback for songs without a tab |
| MIDI import | `mido` | Secondary tab source |
| Tool tests | `pytest`, golden-file tests on synthetic audio/MIDI | Deterministic output |
| Lint/format | `gdlint`/`gdformat` (gdtoolkit), `ruff`, `mypy` | |

**Dev environment (WSL2 + Windows):**
- The Python pipeline and the tests run in WSL. CUDA works in WSL (RTX 3050 6 GB): Demucs separates the
  5:13 MVP song in about 40 s on the GPU. The CPU fallback is slower, but acceptable for importing.
- Run the game and the Godot editor **on Windows**, and judge timing, latency and feel only on a native
  Windows build, never under WSLg. If the Windows Godot editor is flaky with files under
  `\\wsl.localhost\...` (file watching, slow imports), move the repo to the Windows filesystem.
- Eventually the shipped game runs the import pipeline as a bundled Windows process (Phase 9). Until then,
  import runs from the CLI.

---

## 4. Planned repository layout

```
guitar-real/
├── CLAUDE.md
├── README.md
├── .godot-version
├── .tools/                    # GIT-IGNORED: local Godot binary for headless tests (scripts/setup_godot.sh)
├── scripts/                   # setup_godot.sh, check.sh (runs every lint + test)
├── library/                   # GIT-IGNORED: user songs, stems, generated charts
│   └── temple-of-hate/        # song.mp3, tab_reference.pdf, tab/ (gp5, mid, mscz, ...), stems/{guitar,backing}.ogg
├── game/                      # Godot project root (project.godot lives here)
│   ├── data/iso9995_keys.json # canonical key table (see §2.1)
│   ├── src/
│   │   ├── app/               # autoloads with side effects (ProfileStore → "Profile")
│   │   ├── core/              # pure logic, no nodes: key table, rollover, clock, judgement, chart model
│   │   ├── input/             # KeyInputService (autoload "KeyInput"), KeyLegends
│   │   ├── audio/             # song playback, stems, latency calibration
│   │   ├── gameplay/          # highway, note rendering, scoring HUD
│   │   ├── editor/            # sync-check mode (MVP), full chart editor (post-MVP)
│   │   └── ui/                # menus, song select, import screen, settings
│   ├── scenes/
│   └── tests/                 # GUT tests (synthetic charts only)
├── tools/                     # Python import pipeline
│   ├── guitar_real_tools/
│   │   ├── audio/             # decode, separation (demucs), beat tracking
│   │   ├── importers/         # guitarpro.py (MVP), musicxml.py, midi.py -> NoteEvents per track
│   │   ├── merge/             # multi-track -> single part (§2.6)
│   │   ├── align/             # tab synth render + DTW alignment -> tempo map in audio time
│   │   ├── transcribe/        # post-MVP: basic-pitch wrapper, cleanup, quantization, bend extraction
│   │   ├── mapper/            # pitch -> key + window optimization, bend/slide rule
│   │   ├── difficulty/        # reducers per difficulty
│   │   └── chart_io/          # read/write/validate .grchart
│   └── tests/                 # fixtures are synthesized (sine/pluck tones, generated MIDI)
├── docs/
│   ├── chart-format.md        # authoritative chart spec
│   └── design/
└── .github/workflows/         # CI: lint + GUT headless + pytest; Windows export job
```

Rule: `game/src/core/` holds **pure, deterministic logic** (no scene tree, no rendering, no real time).
Everything timing-critical is unit-tested there.

---

## 5. Chart format (`.grchart`, JSON, v1 draft)

Full spec goes in `docs/chart-format.md` (Phase 3). Sketch:

```jsonc
{
  "format": "grchart", "version": 1,
  "meta": { "title": "", "artist": "", "audio": "song.mp3", "guitar_stem": "stems/guitar.ogg",
            "offset_ms": 0, "source": "guitarpro",   // or "musicxml" / "midi" / "audio-transcription"
            "bend_fast_ms": 150, "bend_step_ms": 100 },
  "tempo_map": [ { "tick": 0, "bpm": 120.0, "ts": [4,4] } ],
  "resolution": 480,                              // ticks per quarter note
  "difficulties": {
    "expert": {
      "windows": [ { "tick": 0, "base_pitch": 40 } ],
      "notes": [
        { "tick": 960, "dur": 240, "pitch": 52, "key": "C02",
          "legato": false,                           // true = no re-pick needed (hammer-on, bend step, slide step)
          "marker": null,                            // "bend:+2" | "vibrato" | "pm" | "harmonic" | null
          "src": { "track": "lead", "string": 5, "fret": 2 },  // origin in the tab (optional)
          "conf": 1.0 }                              // 1.0 for tab notes; transcription confidence otherwise
      ]
    }
  }
}
```
- Time is stored in **ticks** and converted to ms through the tempo map, so a tempo change never makes
  notes drift.
- `key` is always the ISO position code and is computed by the mapper. The game checks that `key`
  matches `pitch` under the active window, and rejects the chart if it doesn't.
- The format is versioned. Loaders must reject unknown major versions with a clear error.

---

## 6. Step-by-step roadmap

Work through the phases in order. Each phase has an **exit criterion**: do not start the next phase until it
is met (small spikes ahead of time are fine if they are labeled as spikes).

### Phase 0: Bootstrap
- [x] `git init`; `.gitignore` covering Godot, Python, **`library/`**, `*.mp3`, `*.wav`, `*.ogg` outside
      `game/assets/sfx/`, plus tab files (`*.gp*`, `*.pdf`)
- [x] Move `The Temple of Hate - ANGRA.mp3` → `library/temple-of-hate/song.mp3`, and confirm git ignores it
- [x] Tab check. `library/temple-of-hate/tab/opensheets-temple-of-hate.gp5` (+ the same content as .mid,
      .mscz, .tg, .ly, .abc, .tab, .pdf) is **GP 5.00, "Temple Of Hate (1st Solo)": an excerpt, not the
      full song.** 17 measures, 1 track, standard tuning, ♩=220, 260 notes (almost all 16ths, about 68 ms
      apart), 253 hammer-on/legato flags (tapping), 1 slide, 0 bends. Range E3–B5 = 31 semitones, more than
      one window (27), so at least one position shift. Mostly on the high E string, max fret 19. The earlier
      `tab_reference.pdf` (full song, raster only, one guitar, ♩=180) can't be imported by a program; it is
      kept as a visual reference
- [x] Create the Godot project in `game/`, pin the version, add a Windows export preset
- [x] Add GUT + gdtoolkit; set up a `tools/` uv project with ruff, mypy, pytest; add a sample passing test
      in each
- [x] Spike: Demucs runs on the MP3 → `stems/guitar.ogg` + `stems/backing.ogg` (`grtools separate`).
      PyGuitarPro reads the real GP5 above, and a generated GP5 (notes + bend) round-trips
- [ ] CI workflow written (`.github/workflows/ci.yml`: Linux checks + Windows export). **Not run yet: no
      git remote.** The Windows export has not been verified locally either (no export templates in WSL)
- [x] Fill in §9 Commands with the real, verified commands
- **Exit:** one command runs every test, CI is green, and the spike reports a working Python version.

### Phase 1: Keyboard input foundation (Windows)
- [x] `game/data/iso9995_keys.json`: 48 note keys + 2 meta keys (Space, Esc) + 13 frame keys (drawn only), with
      ISO id, Godot key name, Windows scancode, row/col, and rects in key units (ISO Enter = 2 rects).
      Codes checked against Godot 4.8's `key_mapping_windows.cpp`. Loaded and validated by
      `IsoKeyboard` (GDScript) and `mapper/key_table.py` (Python), and contract-tested on both sides
- [x] Input service: autoload `KeyInput` (`KeyInputService`): reads `physical_keycode` only, ignores echo,
      emits `KeyEvent`s for press **and** release with µs timestamps from an injectable `clock`
      (Phase 2: song clock). Force-releases held keys on focus loss
- [x] Layout-aware legends (`KeyLegends`), refreshed when the layout changes. Headless fallback = US legends
- [x] Debug scene `scenes/debug/keyboard_debug.tscn`: live staggered keyboard, event log with ISO id, legend,
      pitch offset and timestamp; shows the frame time, which is also the input timestamp resolution
- [x] Rollover test `scenes/debug/rollover_test.tscn` (`RolloverSession`): 11 shapes of 2–6 keys, including
      "3 corners of a rectangle" ghosting triggers; reports dropped keys; saves the limit to the `Profile`
      autoload (`user://profile.json`)
- [x] Windows interference: see `docs/windows-keyboard.md`. Decision: the Win key is **not** blocked (it
      would need a native hook). Focus loss → synthetic releases + `focus_lost` (gameplay pauses on it).
      No notes on modifiers, so Sticky/Filter Keys can't trigger
- [ ] **Exit (needs the user, on Windows):** follow "Verifying on Windows" in `docs/windows-keyboard.md` on
      QWERTY and on the user's own layout. Note: under WSLg/X11, Godot reports physical Comma as
      keypad-period, so legends there are unreliable. Windows uses a different code path

### Phase 2: Timing core
- [ ] **Input timestamp resolution.** Godot delivers input once per main-loop iteration, and `InputEvent`s carry
      no OS timestamp, so a press is timestamped up to one frame late (16.7 ms at 60 Hz with vsync). That's
      too coarse for ±25 ms windows. Measure on Windows, then pick one fix: (a) the Forward+/Mobile
      renderer with `VSYNC_MAILBOX` (the loop runs faster than the display; not available in
      `gl_compatibility`); (b) vsync off + `max_fps` 500+; (c) a GDExtension reading Win32 message times.
      Target: < 2 ms quantization during play
- [ ] Song clock based on the audio playback position (`get_playback_position()` +
      `AudioServer.get_time_since_last_mix()` − `AudioServer.get_output_latency()`), smoothed and monotonic
- [ ] Account for MP3 encoder delay/padding (LAME/gapless header). Measure it, or decode to OGG/WAV on import
- [ ] Tempo map: tick↔ms conversion (pure, unit-tested, including tempo changes)
- [ ] Judgement engine (pure): matches press/release events to notes by key and time; configurable windows
      (default Perfect ±25 ms, Great ±50 ms, Good ±90 ms, otherwise Miss); supports sustains and legato
      notes; never double-counts
- [ ] Calibration screens: audio offset (tap to clicks) and visual offset, saved per profile
- **Exit:** unit tests cover early/late/chord/sustain/legato/overlapping-note cases, and a metronome test
  chart is judged within ±5 ms of expected on a native Windows build.

### Phase 3: Chart format & loader
- [ ] Write `docs/chart-format.md` (v1) and a JSON Schema
- [ ] GDScript loader + validator (schema, key↔pitch consistency, ordering, overlaps)
- [ ] Python `chart_io` with the same validation (both sides share the schema)
- [ ] Synthetic test charts: a scale, chords, a window shift, a fast bend, a long bend, vibrato
- **Exit:** both loaders accept the valid charts and reject a broken-chart test set with clear errors.

### Phase 4: Gameplay (synthetic charts)
- [ ] Highway: **horizontal scrolling "tab"**. Four lanes = rows E/D/C/B (top to bottom = high to low).
      Each note gem shows its key legend; sustains are drawn as tails; bend/vibrato markers are drawn
      on tails. Upcoming window shifts are shown as markers.
- [ ] A staggered on-screen keyboard under the highway highlights the next keys to press
- [ ] Hit/miss feedback, combo, score, accuracy %, results screen
- [ ] Guitar stem muted on a miss (when a stem exists), backing track keeps playing
- **Exit:** the synthetic test charts play at 60+ FPS with no drift, and scoring matches the judgement
  unit tests.

### Phase 5: Tab + audio import pipeline (Python CLI) — MVP path
- [ ] Decode and normalize the audio; save a decoded WAV/OGG in the song folder (this avoids MP3 decoder delay)
- [ ] Separation: Demucs `htdemucs_6s` → `stems/guitar.ogg` + `stems/backing.ogg` (all other stems mixed).
      Cache it by audio hash
- [ ] Tab importer → `NoteEvent`s **per track**: tick, duration, pitch (from tuning + string + fret), tie
      handling, tempo changes and repeats unrolled, and techniques (bend points, slides, HO/PO, vibrato, PM,
      harmonics, dead notes)
- [ ] Tab bend points (offset in the note + value) converted to a time-based pitch curve, then the §2.3 rule
      applied
- [ ] **Merge** lead + rhythm into one part (§2.6), honoring `part_overrides.json`, with a per-measure report
- [ ] **Alignment**: render the tab (merged or rhythm track) with a pluck synth, then run DTW against
      `stems/guitar.ogg` on chroma + onset features. Build a warped tempo map in which tab ticks map to
      audio time. Flag measures where the alignment cost spikes (often a tab error, a missing repeat or a
      tempo mismatch)
- [ ] **Partial tabs**: when the tab is shorter than the song, use *subsequence* DTW to find where it
      starts and ends in the recording. Store `meta.excerpt = {start_ms, end_ms}`; the game plays from a
      short lead-in before the excerpt to a short tail after it. If the best match is ambiguous (repeated
      sections), list the candidates in the report, and allow `--excerpt-start <mm:ss>` to override
- [ ] **Mapper**: chooses windows and keys with dynamic programming (Viterbi-style). The cost function
      penalizes window shifts, hand stretch within short time spans, unsafe chords and fast jumps between
      rows
- [ ] Difficulty reducers (§2.4) produce Hard/Medium/Easy from Expert
- [ ] CLI: `grtools import <audio> --tab <file> -o library/<slug>/` writes the chart, stems and
      `import_report.md` (tracks found, chosen track per measure, alignment confidence per measure, every
      bend decision, shifts per minute, reduced chords)
- [ ] Tests: a generated GP5/MIDI fixture + its synthesized audio with a known tempo offset/drift → the
      expected chart (with tolerances); merge-policy unit tests; mapper tests
- **Exit:** synthetic fixtures pass, and Temple of Hate imports without errors. The alignment report shows
  no unflagged drift greater than 30 ms.

### Phase 6: Sync check & part tuning (MVP-sized)
- [ ] In-game "sync check" mode: plays the song with every note's sound (a pluck) layered on top, so
      alignment errors are audible. Toggle a metronome click from the tempo map
- [ ] Per-section nudge: a small `alignment_overrides.json` (measure → ms offset) applied after DTW
- [ ] Iterate on `part_overrides.json` for Temple of Hate until the merged part feels right to play
- **Exit:** the full song sounds in sync in sync-check mode, and the merged part is approved by the user.

### ★ MVP milestone (vertical slice)
The Temple of Hate **first solo** (GP5 excerpt + MP3) is imported, located in the recording, and playable on
Expert and at least one lower difficulty, with the guitar stem muting on misses, on a native Windows build.

### ★ Milestone 2: full song
The whole song, playable as one part from a complete multi-track tab (§2.6 merge). This needs a full tab
from the user.

### Phase 6b: Full chart editor (post-MVP)
- [ ] Waveform + spectrogram of the guitar stem under the highway; low-confidence notes highlighted
- [ ] Add/delete/move notes, change pitch (the key is re-mapped automatically), change duration, toggle
      legato and markers, reassign measures to a track
- [ ] Loop a section at 50–100% speed with pitch preserved; play the stem solo
- [ ] Save as `chart.grchart`, keeping `chart.auto.grchart` as the untouched original

### Phase 6c: Audio-only import (post-MVP, for songs without a tab)
- [ ] Beat tracking → tempo map
- [ ] basic-pitch on the guitar stem → notes with confidence + pitch-bend curves
- [ ] Cleanup: confidence threshold, remove ghost/octave-error notes, merge fragments, quantize to the grid
- [ ] Bend/vibrato/slide extraction → §2.3 rule; then mapper and reducers as in Phase 5
- [ ] Validation: transcribe Temple of Hate from audio only, then score it against the tab-based chart
      (precision and recall of notes). Track this number over time

### Phase 7: Library, menus, persistence
- [ ] Import screen in-game (calls the pipeline, shows progress and the report)
- [ ] Song select from `library/` with difficulty picker and best scores
- [ ] Settings: offsets, scroll speed, meta-key rebinding, legend style, judgement windows
- [ ] Profile save in `user://` (versioned JSON)

### Phase 8: Techniques & Pro mode
- [ ] Hammer-on/pull-off: legato flag from the tab (MVP); detection from onset strength for audio-only imports
- [ ] Palm mute and harmonics (markers + their own sounds)
- [ ] **Pro mode**: strum key (Space) required for non-legato notes; manual window shifts via meta keys
- [ ] Practice mode: section loop, slowdown, wait-for-note

### Phase 9: Packaging & release (Windows)
- [ ] Bundle the import pipeline as a Windows executable (PyInstaller or an embedded Python), called by the
      game; first-run model download with a progress bar
- [ ] Performance budget: fixed 60+ FPS, input-to-judgement < 1 frame, no allocation spikes during play
- [ ] Installer or zip build; test on a clean Windows 10 and Windows 11 machine
- [ ] Third-party licenses file (Godot, Demucs, basic-pitch, ffmpeg, etc.)

---

## 7. Coding conventions
- GDScript: static typing everywhere, `snake_case` files/functions, `PascalCase` classes (`class_name`),
  one class per file. Signals for cross-node communication. Autoloads are limited to `KeyInput`,
  `Profile`, and later `SongClock` and `Settings`. An autoload's name differs from its `class_name`
  (`KeyInput` → `KeyInputService`).
- UI screens build their node tree in code (`_ready`), and `.tscn` files stay a root node + script.
  That keeps them diffable and reviewable.
- Time values: integers in **microseconds** inside `core/`; convert to seconds only at the rendering edge.
  Ticks for chart positions.
- Gameplay logic never depends on frame time. The judgement engine works only with song-clock timestamps.
- Python: typed (`mypy --strict` clean), `ruff` formatted, deterministic output (fixed seeds, sorted keys,
  stable ordering) so golden tests remain valid. ML steps are cached per song (keyed by a hash of the audio
  file) so re-running the mapper doesn't re-run Demucs.
- Every bug in timing, judgement, transcription cleanup or mapping gets a regression test before it is fixed.

## 8. Working agreements for Claude
- Stay inside the current phase unless asked otherwise. Tick checkboxes in §6 when a step is done and
  verified.
- Never stage or commit anything under `library/`, nor any audio except tiny synthesized fixtures and
  original SFX. Check `git status` before every commit.
- Do not use names, logos, UI styles or assets of existing commercial rhythm games.
- Changes to `iso9995_keys.json`, the chart schema, the mapping formula or the bend rule are **breaking**.
  Update `docs/chart-format.md`, bump versions, and record the change in the Decision Log.
- Timing and feel are verified only on native Windows. Say so when reporting results from WSL.

## 9. Commands
Verified in Phase 0 (run from the repo root unless noted):
```
scripts/setup_godot.sh                     # one-time: pinned Godot into .tools/godot/godot
cd tools && uv sync --extra ml             # one-time: Python deps (drop --extra ml for lint/tests only)
scripts/check.sh                           # EVERYTHING: gdlint/gdformat, ruff, mypy, pytest, GUT

# individually
.tools/godot/godot --headless --path game -s addons/gut/gut_cmdln.gd     # GUT (reads game/.gutconfig.json)
uv run --project tools gdlint game/src game/scenes game/tests
uv run --project tools gdformat game/src game/scenes game/tests           # auto-format GDScript
cd tools && uv run pytest -q               # tests marked `ml` are skipped without the ml extra
cd tools && uv run ruff check . && uv run ruff format . && uv run mypy

# pipeline
cd tools && uv run grtools separate ../library/<slug>/song.mp3 -o ../library/<slug>/stems
# (Phase 5) cd tools && uv run grtools import ../library/<slug>/song.mp3 --tab <file> -o ../library/<slug>/
```

## 10. Decision Log
| # | Decision | Status |
|---|----------|--------|
| D1 | Godot 4 + GDScript for the game; Python for the import pipeline (Rust+Bevy rejected: unstable API, no editor, weak UI tooling) | **Accepted** 2026-12-10 |
| D2 | 48 note keys = ISO rows B–E; modifiers/space/F-keys are meta-only | Proposed |
| D3 | Isomorphic fourths mapping (row = +5, column = +1) with chart-defined windows | **Accepted** 2026-12-10 |
| D4 | MVP highway = horizontal tab-style 4 lanes | Proposed |
| D5 | Chart time in ticks + tempo map; engine time in integer µs | Proposed |
| D6 | Windows 10/11 x64 only | **Accepted** 2026-12-10 |
| D7 | Bends: fast → one long single key; long → split into one key per held semitone (§2.3) | **Accepted** 2026-12-10 |
| D8 | Songs are user imports only (audio required, tab optional); nothing bundled | **Accepted** 2026-12-10 |
| D9 | MVP song: "The Temple of Hate" (Angra), kept local in `library/`, never committed | **Accepted** 2026-12-10 |
| D10 | MVP charts come from a Guitar Pro tab aligned to the audio by DTW; audio-only transcription is post-MVP | **Accepted** 2026-12-10 |
| D11 | One playable part per song; multiple guitar tracks merged per measure (§2.6) | **Accepted** 2026-12-10 (merge heuristics still Proposed) |
| D12 | MVP = vertical slice on the Temple of Hate first solo (partial GP5 tab); full song is Milestone 2 | **Accepted** 2026-12-10 |

## 11. Open questions
- Full-song tab for Milestone 2: the Ultimate Guitar GP download, or the reference PDF copied by hand into
  a tab editor. Optical recognition of the PDF has been rejected (raster + watermark).
- Tempo disagreement: the GP5 says ♩=220 and the PDF says ♩=180. Alignment to the recording decides.
- Does the tab match the album recording (repeats, solo lengths, tuning)? Check with the alignment report.
- Are the merge heuristics right (lead priority, harmonies → upper voice, 2-measure minimum)? Validate them
  by playing.
- What are the default values for `BEND_FAST_MS` / `BEND_STEP_MS`? Tune them by playtesting the
  Temple of Hate solos.
