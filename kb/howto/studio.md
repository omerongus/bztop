---
title: Work with the agents in BZTOP Studio
date: 2026-12-29
status: active
tags: [tools, agents, studio]
related: [.claude/skills/studio/SKILL.md, kb/decisions/2026-12-28-studio.md, .claude/skills/studio/tests/test_studio.py]
---

- Start: `python3 .claude/skills/studio/scripts/studio.py page`, then
  http://localhost:8020. Adding a module: `.claude/skills/studio/SKILL.md`.
- Design and Gameplay work in jobs: What changed, Accept (one commit), Drop. A
  job starts from the last commit: what is not committed is not in it.
- To get something done, tell the Producer the goal. It proposes a plan; change
  it and press Start. Jobs start in order, are tested and reviewed, and wait for
  Accept. The Producer hears how it ended and brings TODO.md up to date.
- Members: Producer (plans), Engineer, Design, Gameplay analyst (measures),
  Gameplay designer (proposes and changes), Campaign designer, Level designer,
  Sound, Tester, Reviewer. Nobody has heard or felt what they report: AI matches say nothing
  about the controls, and the Sound agent cannot hear.
- The Campaign designer leads a team of its own: four leads (story, mechanics,
  progression, evaluation), three specialists under each. You talk only with the
  Campaign designer. "Team" above the conversation shows who works; click on
  somebody to read what they said and heard.
- A team costs more than one agent: the smallest task with two groups used 190k
  tokens. For one line of text say "only the story group".
- "Work without asking" (left, below the agents) is on at first: agents go on
  alone and Claude Code judges what is unusual. Only leaving the sandbox,
  publishing (`git push`, `gh`), administrator rights, secrets and the files
  that decide what agents may do wait for you. Off: everything unusual waits.
  It counts for running conversations at once.
- The base on Home shows them at work: lit desks work, dark ones are off duty,
  people walk to whom they talk with, and stand in front when they need you (`!`
  a question or approval, a crate: a job to accept, `?` your turn). Point at
  somebody to read what they do; a click opens the conversation. It folds away.
- Home shows what waits for you, who works, the next tasks and the tokens used
  today: new tokens and answers, not what is read again from the cache.
- A desktop note comes when an agent asks, answers, finishes or fails, and at a
  usage limit; never while a page of the studio is in front. A click opens the
  conversation. Needs `notify-send`.
- From 150k tokens the page offers "Continue fresh": the agent writes its notes
  and a new conversation starts from them.
- Bring back a job after its end: `git branch again refs/studio/design-3`.
- Conversations, jobs and recorded plays are in `.studio/` (this computer, not in
  git). Notes and questions are in `docs/studio/` (in git: commit them).
- The Claude process of an agent ends after 30 min without work; the next
  message resumes the conversation. So does a restart of the studio.
- A stopped or crashed agent keeps its conversation. "New conversation" forgets.

# Checked with real agents (model `haiku`, 2026-12-28)
- Several turns, a marked picture, a question, a refused `git push`, Stop,
  a restart of the server in between, a play recorded and shown.

# Limits found
- The Agent SDK refuses messages over 1 MB by default, and a picture read by an
  agent is a message: the conversation broke. `max_buffer_size` in `agents.py`.
- A conversation made on another computer cannot be resumed: a new one starts
  and says so.
- Recorded plays (1 to 5 MB each) are never removed by the tool.
- Not checked: Firefox, phones, two browsers open at once.

# Keep it running without a terminal
- `systemd-run --user --unit=lr-bztop-studio --working-directory="$PWD" --setenv=PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin" /usr/bin/python3 .claude/skills/studio/scripts/studio.py page --no-browser`
- Log: `journalctl --user -u lr-bztop-studio -f`. Stop: `systemctl --user stop
  lr-bztop-studio`. It does not start again with the computer; conversations
  resume when the page is started by hand.
