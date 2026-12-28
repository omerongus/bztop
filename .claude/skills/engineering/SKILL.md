---
name: engineering
description: Write and fix the code of BZTOP, the Godot 4.8 hovertank action-RTS - bugs, features, controls, online play, saving, speed, tests. Use it whenever GDScript of the game changes or somebody reports that something does not work - even if they only say "the harvester gets stuck".
---

# BZTOP engineering

The map of the code is `docs/DEVELOPMENT.md`, section Architecture: read the part you need. What went wrong before is in `kb/gotchas/`.

## A bug

1. Reproduce it. First choice: a test in `tests/` that fails. If it only shows in a match: `playtest` (skill), with `--script` to set up the situation.
2. Find the cause. A fix that hides it, such as a retry or a timer, needs a reason in a comment.
3. Fix it where it is wrong, not where it shows. Look for the same mistake elsewhere.
4. The test passes, then all of them: `tools/run_tests.sh` (25 to 40 s). One suite: `--suite=economy`.
5. If the cause was not obvious, write it to `kb/gotchas/`: symptom, cause, fix.

## Rules of this code

- GDScript with types. The simplest code that works, in the style of its neighbours. No new layer for one use.
- Numbers live in `.tres` files or named constants with their unit, not in the middle of the code.
- Simulation and presentation are apart: rules do not draw, and what draws does not decide.
- Systems talk through `core/event_bus.gd`.
- Tests: every suite in `tests/` needs `@tool`; without it the file is skipped and nothing says so.
- A key is never written in a text: `KeyBindings.fill()` puts in the player's own.
- What the player reads is English, short, and in the voice of the game.

## Online

One game decides, the host's; the guest shows copies (`net/net_sync.gd`, comment at the top).

- New things in the world: does the guest get them? Units, scrap and mines are sent when they appear; anything else needs its own message.
- New state of a unit that can be seen: it goes into the snapshot (`STRIDE` and both ends).
- New orders: the guest sends them, the host checks them.
- Code that changes the match must not run on a guest: `NetSession.is_guest()`.
- Pausing stops only your own machine. Online nothing may pause.

## Performance

`kb/experiments/2026-12-27-performance.md` has what was slow. Look for work done every frame for every unit: spread it out, or use a group instead of a search through the tree.

## Before `finish`

- The new test fails without your change. Say how you checked it.
- Look at it in the game if a player can see it: `screens.py` (skill graphics) for the HUD and menus, `playtest` for a match.
- Say in `unchecked` what only a person can judge: feel, sound, a real second computer, the web version.
