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
- [x] 1 sandbox  [x] 2 jobs  [x] 3 page  [x] 4 Producer leads  [x] 5 members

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

# Stage 2, jobs: how and why
- A git worktree per job (0.3 s, 80 MB, plus the game's import cache). Options:
  one shared folder with warnings (what we had); full clones (branches would
  have to be fetched).
- The studio commits, not the agent: `.git` stays closed to the sandbox, and
  every turn can be undone.
- Accept: the project is merged into the copy, then the copy's files become one
  commit on top of the owner's branch, moved forward only (`merge --ff-only`).
  So the owner's own changes are never touched: if they are in the same file,
  Accept stops and says which.
- `TODO.md`, `kb/` and `docs/studio/` that both sides changed: the owner's part
  first goes into a commit "Notes and tasks". `kb/log.md` and `kb/INDEX.md`
  merge by joining lines (`.gitattributes`).
- A job that waits for the owner leaves its place in the queue.
- Checked with a real agent (`haiku`) in a throwaway clone, from message to
  commit, and the page in Chromium with the stand-in: two jobs in the same file,
  conflict, drop, a task handed over.

# Stage 3, the page: how and why
- A turn is the owner's message, its result and one line for all steps; while
  the agent works its words stay in sight.
- Tokens leave out cache reads: they are repeated in every step, cost a tenth
  and would hide the rest.
- "Continue fresh" was checked with a real agent (`haiku`): the new conversation
  knew what only the old one had been told. Its first turn still costs the
  fixed part, 17k tokens in that trial.
- Messages are refused while the notes are written, or they would be lost.
- Desktop notes come from the server, not the browser: they need no permission
  and arrive with the page closed.

# Stage 4, the Producer leads: how and why
- The studio runs the tests itself, so nobody has to believe a report. They are
  code of an agent: they run in `bwrap`, without network, writing only in the
  copy. The game tests take 25 s.
- The Reviewer starts from zero every time and sees what the owner asked, the
  report and the changes. It cannot write, and what needs a permission is
  refused.
- Two rounds at most, or two agents could argue on the owner's account.
- Plans are data of the studio, not a conversation: they survive a restart and
  the owner changes them without asking an agent.
- Helper agents (Agent tool) are free now: what they do passes the same rules.
- Checked with real agents in a throwaway clone (Producer, Engineer, Reviewer on
  `sonnet`): one goal, plan, job, tests, review, commit, TODO.md; 122 s and 95k
  tokens for a fix of 4 lines.

# Stage 5, the members: how and why
- Each new member has a tool that measures, not only instructions: `matches.py`
  (whole AI matches, about 40 times real time), `maps.py` (routes, scrap,
  mirror image), `sounds.py` (loudness in dB(A), brightness, saturation).
- Analyst and Gameplay designer are two agents: who measures does not defend a
  proposal. The Analyst works in the main folder and changes nothing.
- Ways to the enemy: the widest path is found, closed at its narrowest place,
  and searched again. The shortest path alone does not show flanking routes.
- A field with less than 10 % difference between both ways belongs to nobody;
  before, ties made the maps look unfair.
- Checked with real agents (`haiku`) in a throwaway clone, one question each to
  Analyst, Level designer and Sound; the modules in Chromium.
- First finding of the Analyst's tool: units that stay in one place, 4 of 5
  matches on map_02 (runs/20261228-1406-matches-stuck).

# Limits
- `matches.py` needs a full clone: in one made with `--shared` git does not
  find its objects inside the sandbox.
- After Accept merges a job with newer work, the tests do not run again.
- The module of a job runs outside the sandbox, with code of the copy.
- A script can delete files of the project without asking.
- Claude Code itself refuses commands that write in `.claude/skills`; Edit and
  Write work there.
- The virtual screen needs local sockets, so commands can also reach other
  sockets that are not in the home folder or `/run/user`.
- Linux only (bubblewrap, socat). Without them an agent does not start.
