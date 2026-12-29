---
title: get_meta(name, null) writes an engine error when the key is missing
date: 2026-12-28
status: active
tags: [godot-4.8, logs, tests]
related: [tutorial/tutorial_actions.gd, tests/test_side_goals.gd]
---

- **Symptom**: "The object does not have any 'meta' values with the key ..."
  thousands of times in the player's log, while everything works. Measured by
  the reviewer: 3882 errors, 1.6 MB, in 60 s of mission 1.
- **Cause**: Godot takes a null default for no default at all.
- **Fix**: ask `has_meta()` first (`TutorialActions.sender()`), or give a
  default that is not null.
- **Why nobody noticed**: `tools/run_tests.sh` and the campaign bot only look
  for `SCRIPT ERROR`. A test can count engine errors with a `Logger`
  (`OS.add_logger`): class `Errors` in `tests/test_side_goals.gd`.
- Verified: 0 engine errors in one bot play of each of the 4 missions.
