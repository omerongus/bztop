# Knowledge base index

- `gotchas/web-build-no-sound.md` - Web build silent: runtime-added SFX bus silences Master on web; fixed by declaring the bus in default_bus_layout.tres
- `gotchas/pages-wasm-empty-body.md` - Pages stuck on the loading screen: index.wasm served empty to gzip clients; fixed by a fresh deploy (v0.1.4)
- `howto/run-tests.md` - `tools/run_tests.sh`: every test headless, in parallel (about 40 s); also runs in CI
- `howto/test-web-input-grab.md` - Test the web build with real keystrokes (Xvfb, xdotool, Chromium, Firefox), and what was checked, online included
- `findings/brood-team-colour.md` - Brood units went from 2-7 % to 16-21 % team colour (Core Guard 22-32 %) with back plates and skull lines; limits
- `howto/art-workbench.md` - Design units: one-call pictures for agents (before/now, sweeps, spot to source line) and a live page; timings and limits
- `decisions/2026-12-27-art-workbench.md` - Why step 6 (content) starts with an art workbench, and how it is built
- `decisions/2026-12-27-web-input-grab.md` - Ctrl+W on the web: fullscreen, keyboard lock and a locked mouse with a software cursor
- `decisions/2026-12-27-remove-first-person.md` - First-person view removed; kept on branch first-person-view
- `decisions/2026-12-27-godot-4.8.md` - Project and CI moved from Godot 4.7.2 to 4.8
- `decisions/2026-12-27-todo-owner-calls.md` - Choices made for the owner in TODO 1-5: speed, picks, upgrades, modifiers, directional damage
- `experiments/2026-12-27-balance-duels.md` - Equal-scrap duels before and after the balance pass; sniping; wall corners
- `experiments/2026-12-27-performance.md` - Frame times in big fights, what was slow and what is left
- `decisions/2026-12-28-issue-79.md` - Salvador's playtest: new tank for a stranded pilot, build limits per step, mission 1 without hard lock
- `gotchas/units-get-stuck.md` - Harvesters that stop for ever: two causes, the fixes and how it was measured
- `gotchas/question-mark-key.md` - "?" and other signs: compare the typed character, not the key code
