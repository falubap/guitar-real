# Windows keyboard interference

Gameplay uses only the 48 character keys (ISO rows B–E) plus Space and Esc as meta keys.
These are the Windows features that could still get in the way, and how the game handles each one.

| Feature | Trigger | Affects us? | Handling |
|---|---|---|---|
| Win key / Start menu, Alt+Tab, Win+G (Game Bar), notifications stealing focus | Win, Alt+Tab, external | Yes: the window loses focus mid-song | `KeyInput` force-releases every held key (synthetic release events) and emits `focus_lost`. Gameplay must pause on it (Phase 4). The Win key is **not** blocked: that would need a native low-level keyboard hook (GDExtension), which is out of scope for now |
| Sticky Keys prompt | Shift pressed 5× | No: Shift is never used | None. Don't use Shift for any action |
| Filter Keys prompt | Right Shift held 8 s | No | None |
| Toggle Keys | Num Lock held 5 s | No | None |
| Layout switch | Alt+Shift, Ctrl+Shift, Win+Space | Legends only: gameplay uses physical keys | `KeyboardView` polls the active layout every 0.5 s and refreshes legends |
| IME (CJK input methods) | Active text field | Only if a text field is focused during play | Gameplay screens must not contain focused `LineEdit`/`TextEdit` |
| F10 / Alt menu activation | F10, Alt | No: not used | Never use F10 or Alt as meta keys |
| Key repeat | Holding a key | No | Echo events are ignored |

## Keyboard-specific notes
- **ISO key B00** (right of left Shift, scancode `0x56`) arrives in Godot as `KEY_SECTION`. **C12** (left of
  Enter, `0x2B`) arrives as `KEY_BACKSLASH`. Both are in `game/data/iso9995_keys.json`.
- **ABNT2/JIS extra key B11** (scancode `0x73`, next to right Shift) is not mapped by Godot 4.8 and can't
  be played. It is not part of the 48-key set.
- **ANSI keyboards** (no B00, with C12 moved up to row D) lack one key and move another. Out of scope:
  the game targets ISO. The rollover test shows the user which keys work.
- **Laptop keyboards** often have 2–3 key rollover on some combinations. Run the in-game rollover test.

## Verifying on Windows (Phase 1 exit)
1. Open `game/` in Godot 4.8 on Windows, run the project and choose **Keyboard test**.
2. Press every key of the four character rows. Each must light the matching key, with the ISO id in the log.
   The legend must match what's printed on the physical keyboard for the active layout.
3. Switch layout (Win+Space) and check that the legends update within a second.
4. Hold a few keys and press Win: the log must show "focus lost" and the keys must be released.
5. Run **Rollover test** and note the reported chord size.
