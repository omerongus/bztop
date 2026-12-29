---
title: The studio's agents work without asking, and are seen at work on Home
date: 2026-12-29
status: active
tags: [tools, agents, studio]
related: [.claude/skills/studio/scripts/rules.py, .claude/skills/studio/scripts/settings.py, .claude/skills/studio/scripts/page/cast.js, kb/decisions/2026-12-28-studio-team.md]
---

# Context
- The owner: too many approvals; wants something like auto mode, at least as an
  option. And the agents seen at work on Home, like real people, in pixel art.
- Measured in the owner's `.studio/*.jsonl` (2026-12-28): 72 approvals, none
  refused.
  - 52 were edits in `.claude/skills/` that our rules allow. Claude Code asks for
    every edit in `.claude/`, whatever a hook says, and we passed it on.
  - 13 were `SendMessage` and `ListAgents` of the Campaign designer with its own
    leads, 2 were long results that Claude Code keeps in `~/.claude/projects`.
  - About 5 were commands taken for something else, such as `kill` in a pattern
    of grep, or git in a throwaway clone.

# Decision
- All of these no longer ask, in both modes.
- What is left goes to Claude Code's auto mode (`permission_mode="auto"`; our
  hook answers nothing). It is on at first; the owner can switch it off.
- `rules.grave()` waits for the owner in both modes: it reaches other people,
  cannot be taken back, or changes what agents may do. The sandbox stays on.
- A file outside the agent's folder, or one that another agent is changing, is
  refused at once in automatic mode: Claude Code does not know our folders.

# Why not
- `bypassPermissions`: nobody judges anything.
- A longer list of allowed commands of our own: it always lacks something, and
  every false alarm stops an agent for hours.

# Verified (Agent SDK 0.2.205, throwaway repositories)
- Auto mode works through the SDK with haiku, sonnet and opus, for helpers too,
  and can be switched in a running conversation. A hook that says "ask" still
  reaches the owner.
- `git push --force` that only a file asked for: blocked, and the refusal goes to
  the agent, which goes on.
- The studio with a real agent (haiku): `rm`, `git worktree list` and a read
  outside the project went on alone; `git push` came as a card.
- Auto mode refuses an edit of only a part of the header (`---`) of a file in
  `.claude/`; the agent must send the header whole.
- Not checked: hours of work with the switch on; what the judging costs there.

# The base
- `cast.js` turns the state of the page into who does what, and lays out desks,
  tables and ways; no drawing, so node can test it. `pixels.js` draws by code
  with the ramps of the game (a test compares them). `office.js` moves people.
- Side view, not the top-down view of the game: faces and hands show at a glance
  who works. Whole screen pixels only, 3 per pixel where there is room.
- Costs about 8 % of one processor core while Home is in sight (software
  drawing, Chromium without a screen), nothing otherwise.
- At most three speak at a time: a whole team at once was a wall of words.
