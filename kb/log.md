# Log

## 2026-12-27 - Tests checked on Godot 4.8, kb completed
- Sound on the Pages build: the user confirms the fix works. Closed.
- Tests on Godot 4.8 (system package 4.8-1), commit 1b67c35: 259 of 259 pass in
  headless `--script` mode. In the headless editor 250 of 250 pass, but
  `test_team_palette.gd` (9 tests) was silently skipped: it had no `@tool`.
  Added it; the 9 now pass in the editor too.
- The 38 failures of 2026-12-13 did not reproduce. Cause not established.
- Added howto/run-tests.md; indexed gotchas/pages-wasm-empty-body.md.
- Pending: decide whether to move the project from Godot 4.7 to 4.8 (CI pin,
  `config/features`, docs, 289 `.import` files that 4.8 rewrites on import).
- Not tracked: `scratch/` (co-op, endless and HUD probes; results not in kb).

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

## 2026-12-13 (later) - Released v0.1.3
- PR #74 merged (merge commit 1b67c35). Tag v0.1.3 run: build, release and pages all succeeded.
- Live Pages build (`index.pck`) contains `res://default_bus_layout.tres`.
- Pending: listen to the Pages build in a match (not done here).

## 2026-12-13 (later still) - Pages stuck on loading
- Live index.wasm returns an empty body to gzip clients (verified). The wasm is byte-identical to v0.1.2 and to a local export that works.
- Pages job re-run failed (duplicate github-pages artifact). Live site unchanged.
- Options in gotchas/pages-wasm-empty-body.md; no change applied yet.
- Resolved by tag v0.1.4 (fresh deploy). Live wasm now downloads in full with gzip; the live page reaches the main menu headless.
