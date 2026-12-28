---
title: See HUD, menus, maps and fights now and before (Art module, Screens)
date: 2026-12-28
status: active
tags: [tools, hud, art, studio]
related: [.claude/skills/graphics/scripts/screens.py, .claude/skills/graphics/scripts/screens.toml, kb/howto/studio.md]
---

- Page: Art, "Screens: HUD, menus, maps". Choose a screen and a panel; hold B for
  before. It draws again when the game's files change.
- Command: `uv run .claude/skills/graphics/scripts/screens.py --help`.
- **Drafts**: changed files in `build/drafts/NAME/`, each at its path in the
  project. They show without touching the game, so ideas can be compared.
  Git ignores `build/`: a draft stays on this machine.
- New screen: an entry in `screens.toml`; how to reach it is a `state_` function
  in `screens.gd`.
- Copies: `game.copy_of(version)` of the studio keeps one copy for commits and
  one for drafts in `~/.cache/bztop-balance/`; only changed files are imported.
- Time (12 cores, no GPU): about 10 s for a menu, 15 to 25 s for a match, once
  per version. Pictures are kept in `.studio/screens/`.

# Limits
- One moment, not a clip: for movement use the playtest skill.
- `screens.gd` also runs in old commits: a class it uses that did not exist yet
  gives an error there.
- "No difference" compares pixels, so moving things can hide in it or cause it.
