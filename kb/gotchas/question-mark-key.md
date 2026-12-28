---
title: A key bound by code is another key on other keyboards
date: 2026-12-28
status: active
tags: [input, ui]
related: [ui/hud/controls_card.gd, project.godot, "issue #79"]
---

- Symptom: "?" does not open or close the controls card on a Spanish keyboard.
- Cause: the action `controls_card` holds KEY_SLASH, where English keyboards
  have "?".
- Fix: `ControlsCard.is_controls_key()` also takes the typed character
  (`InputEventKey.unicode`). Do the same for any other sign that is not a
  letter or a digit.
- Not checked with a real Spanish keyboard: events made in code, with the
  character "?" on the key KEY_APOSTROPHE.
