---
title: Studio - from four chats to a team
date: 2026-12-28
status: active
tags: [tools, agents, studio]
related: [kb/decisions/2026-12-28-studio.md, .claude/skills/studio/scripts/sandbox.py, .claude/skills/studio/scripts/rules.py]
---

# Context
- First day of use (logs of Design and Gameplay): 68 approvals, all allowed,
  about 2 h 25 min of waiting; two agents' changes mixed in one folder; Design
  at 323k tokens; the Producer never used.

# Decided by the owner
- Commands are free inside a sandbox. Deleting, git changes, installing and
  protected files still ask.
- The Producer leads: goal -> plan -> owner's OK -> jobs -> checked result.
- One copy of the project (git worktree) per job; the owner accepts it.
- Page: wider conversation, clearer turns, an overview, notifications, tokens.
- New members: Engineer, Reviewer, Level designer, Sound, Gameplay designer,
  Gameplay analyst.

# Stages
- [x] 1 sandbox  [ ] 2 jobs  [ ] 3 page  [ ] 4 Producer leads  [ ] 5 members

# Stage 1, sandbox: what was tried (Claude Code 2.1.358, real agents, `haiku`)
- Writes outside the project, to `.git`, `.github`, the agents and the studio
  fail. Writes to the home folder go to an empty stand-in that vanishes, so a
  script does not notice. Private keys and the session bus are out of reach.
- Game tests, tool tests, `uv` and recording a play work inside.
- A hook that says "ask" still asks, and helpers (subagents) pass the hook.
- Xvfb cannot start inside: it wants a lock file in `/tmp`. The studio runs one
  outside and passes `STUDIO_DISPLAY`; `game.screen()` uses it.
- The 68 logged actions, with `/tmp` as the scratch folder: 5 still ask (four
  git, one delete).

# Limits
- A script can delete files of the project without asking.
- Claude Code itself refuses commands that write in `.claude/skills`; Edit and
  Write work there.
- The virtual screen needs local sockets, so commands can also reach other
  sockets that are not in the home folder or `/run/user`.
- Linux only (bubblewrap, socat). Without them an agent does not start.
