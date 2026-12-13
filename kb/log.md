# Log

## 2026-12-13 - Why the GitHub Pages build has no sound (fixed in v0.1.3)
- Found: the SFX bus added at runtime silences the web Master output. The
  project-declared bus (`default_bus_layout.tres`) does not. Measured with
  a headless Chromium tap on throwaway clones (see gotchas/web-build-no-sound.md).
- Ruled out: the default playback type (Stream 1 in both variants).
- Fix: `default_bus_layout.tres` declares SFX; regression test in
  `tests/test_sound.gd`.
- Tests: headless `--script` runner: 221 passed, 38 failed. The same 38
  fail on clean main, so they are not from this change. Runner limits (class
  names and autoloads not resolved in `--script` mode) are the likely cause.
- Pending: confirm sound by ear on the Pages build; the 38 failures need the
  godot-ai editor runner (not run here).
- Not tracked: `scratch/` (untracked, not part of the fix).
