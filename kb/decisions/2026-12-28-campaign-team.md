---
title: Campaign designer - a team inside the team, and a bot that plays missions
date: 2026-12-28
status: active
tags: [tools, agents, studio, campaign]
related: [.claude/skills/studio/scripts/team.py, .claude/skills/campaign/scripts/campaign.py, .claude/skills/campaign/scripts/bot.gd, kb/decisions/2026-12-28-studio-team.md]
---

# Decided by the owner
- A Campaign designer with story, mechanics, progression and evaluation: a small
  team for the campaigns.
- The leader talks with the owner and with a lead of each group. Each group has
  very specialised agents, who talk only to each other and to their lead. The
  leads talk to each other and to the leader.

# How
- 1 leader, 4 leads, 12 specialists: files in `.claude/agents/campaign.md` and
  `.claude/agents/campaign/`. One field, `reports_to`, holds the whole order;
  who may start and talk to whom follows from it (`team.py`).
- The studio enforces it, not the instructions: an action that breaks the order
  is refused with a reason. Who acts comes from Claude Code (`agent_type` of the
  hook), so nobody can speak in another's name.
- Helpers are Claude Code subagents of one conversation, two levels deep. The
  other way, a conversation per member, would need a process for each and the
  owner would see 17 agents.
- Messages are pushed with the next action (hook PostToolUse), at the start, and
  once before an agent ends. Listening ends when nobody could answer. At most 80
  messages in a turn.
- Helpers no longer run in the background, also `scout`: the turn ended before
  they did.
- Tokens of a turn now include helpers (difference of the conversation's total,
  `model_usage`). Before, those of `scout` were missing.
- Models: leader opus, leads and most specialists sonnet; canon keeper, mission
  player and newcomer haiku.
- The evaluators cannot use Edit or Write, and get no explanations: who made a
  thing does not judge it.
- Specialists write files under `docs/design/campaigns/SLUG/`, so that an agent
  that starts from zero can go on.

# The bot
- Before, nobody could try a mission: a play recording only shows its start.
- `bot.gd` drives the player's tank with the brain of an AI tank, lets the
  commander AI of the skirmishes run the base, and goes where the step points.
  4 missions, 5 times each: 30 s.
- It sees through the fog, does not read, bail out, steal, lay mines or use the
  mortar. Steps with such goals are skipped, and the result says so.

# Checked
- 18 tests of teams and their tokens, 12 of the campaign tool, among them a mission really
  played. The page in Chromium, with the stand-in.
- Real agents (all `haiku`) in a throwaway clone: shorten two texts of mission 3
  and propose a better step 2. Leader, 3 leads and 2 specialists, 113 s, 193k
  tokens, no approval asked. The leads of story and mechanics disagreed about
  the goal of step 2, settled the text in one exchange, and left the goal to the
  owner. Stop while three worked: all ended, nothing went on.
- Found by it: the newcomer had been given the view with goals and markers.
  Their file and that of their lead now forbid it.

# Not checked
- The team with the models of its files (opus, sonnet), on a whole campaign, and
  the quality of what it writes.
- That a specialist of `haiku` is good enough for its task.

# Limits
- `tutorial/campaign_catalog.gd` knows one campaign. A second one needs a change
  in the game (Engineer).
- Reading speed (2.5 words a second in a mission) is assumed, not measured.
