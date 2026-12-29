---
title: Side goals and radio lines beside the steps - how they are built
date: 2026-12-28
status: active
tags: [campaign, tutorial, ui]
related: [tutorial/side_goal.gd, tutorial/radio_line.gd, tutorial/tutorial_director.gd, tutorial/tutorial_checks.gd, tests/test_side_goals.gd, .claude/skills/campaign/SKILL.md]
---

- **A side goal is a step** (`SideGoal extends TutorialStep`): the same goals,
  markers and actions, so nothing is written twice. Its action runs when it
  appears; `reward` is a step of which only the action runs.
- **Kept apart from the steps**: units sent by a side goal or a reward carry
  who sent them (`TutorialActions.SENT_BY`). `TutorialChecks.targets()` is the
  one place that says which enemies a goal means; the checks, the panel and the
  bot use it. Time and delivered scrap count from when the side goal appears.
- **`grant_scrap` is no longer counted as gathered**: a reward would have
  completed `scrap_delivered`. No existing mission has both.
- **Not kept apart**: goals about what the player has (`own`, `mines`...), and
  what a Spawning Pit sent by a side goal hatches later.
- **A side goal is not ticked when no scrap is left**, a step is: only a step
  can lock the mission.
- **Queue in `say()`**: the next line waits for the reading time of the one
  before, 2.5 words a second (assumed, as in campaign.py), at least 4 s. It
  holds for losses and kills in the old missions too. Alerts that are not
  radio lines of the mission (`EventBus.alert_raised`) do not wait.
- The alert feed wraps lines wider than 720 px and keeps a long one until it
  can be read: 35 words did not fit on the screen.
  When there are more than 4 alerts, the one with the least time left goes, so
  short alerts of a fight do not push out a long line.
- Verified: tests/test_side_goals.gd; the bot wins the 4 missions as before
  (runs/20261228-1920-campaign-side-goals, 3 seeds each).
- Not verified: reading speed in a real fight, played by hand.
