---
title: Step 6 starts with an art workbench
date: 2026-12-27
status: active
tags: [art, graphics, brood, tools]
related: [TODO.md, docs/design/factions.md, .claude/skills/graphics/scripts/workbench.py, kb/howto/art-workbench.md]
---

- Context: the Brood took 8 review rounds and is still a placeholder. Each
  look meant editing numbers and waiting 22 s for `sf.py card`.
- Options: art workbench; a unit scaffolder (stats, scene, weapon from one
  file); one general map generator. Owner chose the workbench: it serves 6.1
  and 6.2. The other two remain ideas.
- Owner (2026-12-27): it is mainly for agents. So everything the page shows is
  also one command that writes one picture (at most 1568 px wide, so it is not
  shrunk when an agent reads it) and prints numbers.
- Owner (2026-12-27): it must also let them talk to the agent with more than
  text. Questions are pictures to click; notes carry drawings, slider values
  and reference pictures. Files, not a live link: they survive either side
  stopping, and any agent can read them.
- Local page on the Python standard library, no framework: the drawing code is
  Python, and one long-lived process can keep baked sprites.
- `knob()` calls in the part lists instead of a separate parameter file: the
  value stays where it is read, and saving is a one-number diff.
- "Before" loads the part lists of a commit but draws them with today's
  renderer, so only the design differs between the two pictures.
- Notes store unit coordinates and source lines, not pixels: they hold at any
  heading and lead to the code. After later edits the line numbers can drift.
