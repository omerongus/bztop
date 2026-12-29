# Log

## 2026-12-29 (studio: automatic mode, the base) - Branch studio-office
- Done: agents work without asking, with a switch; the false alarms of the first
  days are gone; the agents at work as pixel art on Home.
  decisions/2026-12-29-studio-automatic-and-base.md.
- Tests: 266 of the studio. Tried with real agents in throwaway copies.
- Pending: the owner's trial. The studio must be started again to use this.

## 2026-12-28 (side goals) - Job engineer-3
- Done: missions can have side goals and radio lines set off by a place or a
  time; panel, end screen, map marker, bot and campaign.py know them.
  decisions/2026-12-28-side-goals.md.
- Fixed: errors of get_meta() in the player's log
  (gotchas/get-meta-null-default.md), and two graphics tests that failed now
  and then in the studio's check (gotchas/module-tests-need-the-network.md).
- Pending: no mission uses them yet; the Campaign page of the studio does not
  list them. Task 6.9 is not in TODO.md of this copy.

## 2026-12-28 (ten missions planned) - Branch main
- The owner's goal: First Contact with ten missions, more variety, a story with
  more mystery, always in a cold war mood. Tasks 6.8 to 6.13 in TODO.md.
- Proposed as a plan in the studio: story and outline (6.8), three jobs for
  mission rules (6.9), new mission 1 as the pattern (6.10).
- Pending: the owner starts the plan. Missions 2 to 10 are planned when the
  outline is accepted. Assumed: the four missions of today may be reworked or
  dropped.

## 2026-12-28 (campaign team) - Branch campaign-team
- Done: Campaign designer with four leads and twelve specialists, teams in the
  studio (`team.py`), skill `campaign` with a bot that plays missions, module
  Campaign. decisions/2026-12-28-campaign-team.md.
- Found: findings/first-contact-played-by-a-bot.md.
- Pending: the owner's trial with the real models. The studio must be started
  again to use this.

## 2026-12-28 (issue 79 merged) - Branch studio-team
- Done: merged `issue-79` (PR 80) and solved the conflicts in the tank panel,
  its tests and the campaign design. The panel's info line counts down to the
  new tank. Tests: 299 of 299.

## 2026-12-28 (studio team, stage 5) - Branch studio-team
- Done: Gameplay analyst, Gameplay designer, Level designer, Sound; skills
  `analysis`, `gameplay`, `levels`, `sound`; modules Matches, Maps, Sounds.
  decisions/2026-12-28-studio-team.md.
- Pending: the owner's trial of the page. 3 of 5 AI matches
  on map_01 have no winner after 20 min (runs/20261228-1406-matches-stuck).

## 2026-12-28 (studio team, stage 4) - Branch studio-team
- Done: plans that the owner starts, tests and review of every finished job,
  Engineer, Reviewer and the helper scout, skills `engineering` and `review`.
  decisions/2026-12-28-studio-team.md, howto/studio.md.
- Pending: stage 5 (analyst, designer, levels, sound).

## 2026-12-28 (studio team, stage 3) - Branch studio-team
- Done: Home, conversation in turns and as wide as wanted, live line, desktop
  notes, tokens per turn and day, "Continue fresh", a warning about what a new
  job lacks. decisions/2026-12-28-studio-team.md, howto/studio.md.
- Pending: stages 4 (Producer leads), 5 (new members).

## 2026-12-28 (studio team, stage 2) - Branch studio-team
- Done: jobs. Design and Gameplay work in a copy of the project per piece of
  work; the owner accepts it as one commit or drops it.
  decisions/2026-12-28-studio-team.md, howto/studio.md.
- Pending: stages 3 (page), 4 (Producer leads), 5 (new members).

## 2026-12-28 (studio team, stage 1) - Branch studio-team, on top of studio
- Done: agents' commands run in a sandbox and no longer ask, but for deleting,
  git, installing and protected files. Why, tests and limits:
  decisions/2026-12-28-studio-team.md.
- Pending: stages 2 to 5 of that entry. The studio must be started again to use
  this.

## 2026-12-28 (selecting units away) - Branch studio
- Done: five drafts, new screen `away`.
  experiments/2026-12-28-selecting-units-away.md. Fixed a test of screens.py
  that expected the old width of the tank panel.
- Built the owner's choice into the game: squads, cards, roll call, command map.
  decisions/2026-12-28-squads.md. Tests: 290 of 290 (the
  old selection panel and its 7 tests are deleted).
- Pending: a match by hand, co-op.

## 2026-12-28 (tank panel) - Branch studio
- Done: TODO 2.6, first step: hull as a stack of plates, narrower panel,
  respawn countdown visible again. decisions/2026-12-28-tank-panel-gauges.md.
- Tests: 285 of 285. Not committed; the owner ticks the task.

## 2026-12-28 - Studio: Art shows the whole game, not only units
- Art module: new half "Screens" (HUD, menus, maps, fights from the real game,
  now and before), panels to click, drafts in `build/drafts/`. howto/game-screens.md.
- Agents: harmless commands no longer ask (`which`, `mkdir` and `cp` inside the
  project, `S=folder; cat $S/x`). Works after the studio is started again.
- Pending: restart the studio when no agent is working.

## 2026-12-28 (Brood balance) - Branch studio
- Done: Blend applied to the Brood; endless and mission waves rescaled to keep
  the difficulty. experiments/2026-12-28-brood-balance.md.
- Tests: 283 of 283 game tests, 27 of 27 balance tests. Brood committed as
  aefbd3c, the rockets in the commit after 88bbe97.
- Rockets: direct hits can splash (`WeaponData.splash_radius`), 60 px chosen by
  the owner. experiments/2026-12-28-rocket-splash.md. 286 of 286 game tests.
- Pending: missions by hand.

## 2026-12-28 (studio) - Branch studio, on top of balance-skill
- Done: BZTOP Studio, one page for the conversation with four agents (Design,
  Gameplay, Producer, Tester), approvals, questions and notes, with modules Art,
  Balance, Tasks and Playtest. New skills `studio`, `tasks`, `playtest`.
  Why: decisions/2026-12-28-studio.md. How: howto/studio.md.
- Brood balance (5.2) measured with mixed armies: -0.64 now. Three candidates
  wait for the owner as question 1 in the studio; no game number changed.
  experiments/2026-12-28-brood-balance.md.
- Pending: the old page `graphics/scripts/workbench.html` is not used any more
  and can be deleted. A maps module. Merge of the branch.

## 2026-12-28 (balance skill) - Branch balance-skill, on top of todo-endless-coop
- Done: balance skill with headless battles, page with table, replays, notes and
  questions. First table: every Core Guard tank beats every Brood unit at equal
  scrap by 0.35 to 0.87. Rockets do not counter Heavy Tanks (experiment corrected).
- Tests: 283 of 283 game tests, 29 of 29 balance tests. Page tried in Chromium.
- Pending: Brood balance (5.2). No game number changed yet.

## 2026-12-28 (issue 79) - Branch issue-79, from main
- Done: every point of Salvador's playtest. decisions/2026-12-28-issue-79.md,
  gotchas/units-get-stuck.md, gotchas/question-mark-key.md.
- Pending: play it by hand (campaign 1 and 2, training 3), online, a real
  Spanish keyboard. Not pushed, the issue is not answered.

## 2026-12-27 (TODO sections 1-5) - Branch todo-endless-coop
- Done: tests in CI, key rebinding, volume and speed sliders, skirmish setup,
  end-screen graph, hit marker, endless rewards, upgrades and modifiers, co-op
  awareness and picks, directional damage, balance, faster big fights.
- Choices: decisions/2026-12-27-todo-owner-calls.md. Measurements: the two
  entries in experiments/.
- Tests: 282 of 282. Web build: menu, match, rebinding, 1v1, co-op with a
  desktop host, Firefox fullscreen.
- Pending: a playtest by hand (balance, on foot, sliders, a real GPU, two
  monitors), Core Guard against the Brood (TODO 5.2), and online between two homes (TODO 1.1, 1.4). Not pushed.

## 2026-12-27 (skulls and spikes) - 6.1, draft rejected by the owner
- Tried: chitin growing from the shoulders over the back of the skull (Stalker,
  Brute, Gorger), covering 20 % or 50 % of it, together with legs without hooks
  and fewer flank ribs. Owner's answer (question 4): keep it as it was. The
  draft is undone; the art is that of 8e4c9f4.
- So "fuse the skull into the body", asked for by the art reviewers, is dropped.
- The question mixed skull and spikes, so it does not tell whether smoother legs
  alone would be welcome.
- Owner: the Brood should be slim, not bulky; no bigger sac; legs and ribs stay
  (docs/design/factions.md).
- Measured (mean luminance 0-255, game size): chitin 37-47, as dark as rubble 39,
  lake 42, high ground 46, rock 52; swamp 66, plain ground 24.
- Lighter chitin (two ramps, 'lift' and 'strong') shown on four terrains: owner
  keeps it as it is (question 5).
- Built, chosen by the owner (questions 6 and 7): the Skitter's fingers splay
  28 degrees, the Brute's scythes open 12 degrees. Exported (only those two).
- Checked in Godot 4.8 with the game's shaders (still moments, not a match).
  Tests: game 264 of 264, workbench 27 of 27.
- Faster than the whole export (90 s): `sf.py export skitter brute --damage -o
  assets/gfx/sprites` and `sf.py icons -o assets/gfx/icons`.
- Leaner Brute, chosen by the owner (question 8): `BRUTE_WIDTH = .8`. Its team
  colour went from 17.3 % to 14.6 % (heading 0; the tests ask for 14 %), so any
  further cut needs longer plates. Exported; same checks and results as above.
- 6.1 closed in TODO.md; the new art was never seen in a running match.
- Owner: the Bulwark Pact (6.2, and 6.3 with it) goes last; first balance the
  Core Guard against the Brood (5.2).

## 2026-12-27 (breathing glow) - Workbench polish and the owner's note #2
- Workbench: a note sent while no `--wait` was running was never shown to the
  agent (each `--wait` took what was there as already seen). Now a read list
  shared by all commands; also `--reply`, `--film`, moving pictures, `--at` with
  a negative X, "last commit" follows new commits. Previews add the glow on top
  of the sprite, as the game does.
- Brood: material `glowhide` (back plates, Skitter's hide, Pit's petals) glows
  and the unit's whole glow breathes: `BREATH` in palette.py -> `breath` in the
  sprite's JSON -> `UnitVisual.breath()`. Units are out of step.
- The glow adds one shade darker than the hide, or it bleaches to white and the
  side's colour is lost.
- Checked in Godot 4.8 (sheets with the game's shaders and `UnitVisual.breath`,
  not a running match): six units, blue and red, undamaged and damaged.
- Tests: game 264 of 264, workbench 27 of 27. Page: Chromium only.
- Owner chose the soft glow (question 3), which is what is built and exported.
- Pending in 6.1: fuse the skull into the body, fewer spikes, lumpier team
  sac, body brighter than the ground, Skitter's fingers, Brute's scythes.

## 2026-12-27 (Brood team colour) - First step of 6.1
- Skull lines, back plates and torn petals in team-coloured hide; owner
  approved on the workbench page. Numbers: findings/brood-team-colour.md.
- Exported: only the Brood's sheets and icons changed.
- Checked in Godot 4.8 with the game's shader: skitter, stalker, brute, gorger
  and spawning_pit, undamaged, in all 7 team colours. Every Brood sheet
  (damage too) scanned for blended markers.
- Fixed: a second `Studio` in one process could reuse the old part lists of an
  earlier one (`library_at`); it made a test depend on the order.
- Tests: game 263 of 263, workbench 21 of 21.
- Pending in 6.1: fuse the skull into the body, fewer spikes, lumpier team
  sac, body brighter than the ground, Skitter's fingers, Brute's scythes.

## 2026-12-27 (art workbench) - Tool for step 6 of TODO.md
- Added `workbench.py` / `workbench.html` / `sfgfx/knobs.py` to the graphics
  skill (howto/art-workbench.md); 16 knobs on the four Brood units.
- Fixed: `sf.py` previews drew the Brood without its wet rim, so earlier review
  pictures differed from the game. Exported sprites did not change: 49 files of
  skitter, stalker, brute, gorger and scout are pixel-identical.
- Agent commands: --shot, --set, --sweep, --save, --at, --notes,
  --ask, --wait. The page takes drawings and reference pictures.
- Seen on the Brute: at game size its team colour is about 1% of the pixels.
- Tests: 17 of 17 (`.claude/skills/graphics/tests`), not in CI. Page checked in
  Chromium only.
- Pending: 6.1, the Brood art pass, using the tool.

## 2026-12-27 (release) - Released v0.1.5
- PR #76 merged (9f7945a), tag v0.1.5: build, release and pages succeeded, so
  all four platforms export on Godot 4.8.
- Live site: `index.wasm` arrives in full with gzip (32012415 bytes unpacked)
  and `index.pck` contains the grab script.
- Proposed work list in `TODO.md`, waiting for the owner's review.
- Pending: play it in a normal desktop browser; fullscreen in Firefox; online
  play on 4.8.

## 2026-12-27 (later) - Godot 4.8, first person removed, web input grab
- Branches, stacked: `kb-and-test-fix` -> `godot-4.8` -> `remove-first-person`
  -> `web-input-grab`. Local, not pushed. `first-person-view` keeps the old view.
- Tests: 248 of 248 pass (12 tests of the first-person view and its models went, one
  web grab test came). Web export: pck 12.0 MB -> 3.1 MB.
- Web build checked in Chromium with real keystrokes, including sound.
- Pending: play it in a normal desktop browser (fullscreen with a window
  manager); check fullscreen in Firefox; CI has not run on 4.8 yet; the Linux,
  Windows and macOS exports were not built on 4.8.

## 2026-12-27 - Tests checked on Godot 4.8, kb completed
- Sound on the Pages build: the user confirms the fix works. Closed.
- Tests on Godot 4.8 (system package 4.8-1), commit 1b67c35: 259 of 259 pass in
  headless `--script` mode. In the headless editor 250 of 250 pass, but
  `test_team_palette.gd` (9 tests) was silently skipped: it had no `@tool`.
  Added it; the 9 now pass in the editor too.
- The 38 failures of 2026-12-13 did not reproduce. Cause not established.
- Added howto/run-tests.md; indexed gotchas/pages-wasm-empty-body.md.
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
