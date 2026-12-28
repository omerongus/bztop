---
title: First Contact is short and mild for a bot; the Hive Core dies in 8 s
date: 2026-12-28
status: active
tags: [campaign, balance]
related: [runs/20261228-1446-campaign-first, .claude/skills/campaign/scripts/campaign.py, docs/design/campaign.md]
---

Conditions: `campaign.py play --save first`, 5 seeds per mission, commit 4c0cdc1,
all won. Medians. The bot sees all enemies and aims well: people take longer.

| Mission | Minutes | Scrap lost | Lowest health of the base |
|---|---|---|---|
| 1 Silent Survey | 1.3 | 40 | 98 % |
| 2 Dig In | 4.6 | 130 | 98 % |
| 3 Spreading | 1.9 | 90 | 100 % |
| 4 Burn the Hive | 2.5 | 100 | 100 % |

- Mission 2, the defence, is the hardest. Missions 3 and 4 cost less than it.
- The base is never in danger, also in mission 2.
- Mission 4: from the last wave to the death of the Hive Core, 8 s (2 to 9).
- Mission 3: waiting 60 s in step 2 is half of the mission.
- Mission 1, step 6 (bring 80 scrap home): done before it is asked, 0 s.
- Texts shown for less time than reading needs, at an assumed 2.5 words a
  second: missions 1 (steps 1, 7), 2 (1), 3 (1, 3), 4 (8).

Hypothesis: people also find missions 3 and 4 easy. Nobody has played them by
hand yet (TODO.md).
