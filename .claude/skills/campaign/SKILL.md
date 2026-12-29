---
name: campaign
description: Develop the campaigns of BZTOP as a small team - story and radio lines, what each mission asks, what is learned and how hard it gets, and playing the missions with a bot. Use it for a new campaign or mission, for changes to one, and to judge them - even if they only say "mission 3 is dull" or "what happens next in the story".
---

# BZTOP campaigns

```bash
C="uv run -q python .claude/skills/campaign/scripts/campaign.py"
$C show                  # all missions: story, waves in scrap, what is new
$C show 2                # one, step by step
$C story                 # only what the player reads
$C check                 # text too long for its time, too much new at once...
$C play 2 --seeds 5      # a bot plays it: time per step, losses, dead ends
$C play --save new --against last
```

The bot drives the player's tank, builds a base and attacks. It wins if the mission can be won by simple means. It sees all enemies, does not read, does not get out of the tank, and says which steps it skipped. A person takes longer.

## The team

| Lead | Answers for | Its group |
|---|---|---|
| story-lead | The player wants to know what happens next | plot, voices, canon |
| mechanics-lead | Every mission has a decision of its own | goals, encounters, ground |
| progression-lead | It grows: learning, difficulty, scrap | teaching, difficulty, economy |
| evaluation-lead | It is judged by who did not make it | player (bot), newcomer, critic |

- The Campaign designer talks with the owner and with the leads. The leads talk with each other. A group talks inside itself and with its lead. The studio refuses the rest.
- Who starts an agent tells it everything: goal, files to read, file to write. It sees the project, not the conversation.
- Nobody in a group is started for a task that does not need them. Every start costs tokens.

## Files of a campaign

`docs/design/campaigns/SLUG/`, each written by one group: `brief.md` (Campaign designer: the idea, what the owner decided), `story.md`, `missions.md`, `progression.md`, `evaluation.md`. Short: they are read by all the others. `docs/design/campaigns/canon.md` holds the facts of all campaigns.

The first campaign, "First Contact" (4 missions, in the game), is described in `docs/design/campaign.md`. Ideas for the factions: `docs/design/factions.md`.

## How the work goes

1. **Brief.** What the owner wants, what is decided (`kb/decisions/`, factions.md), what is open.
2. **Pitches.** story-lead and mechanics-lead together: two or three campaigns that differ in idea. The owner chooses (`ask_owner`).
3. **Outline.** One line per mission from story, mechanics and progression, talking to each other. evaluation-lead reads it before it is shown. The owner says yes, and that job is finished.
4. **One mission at a time**, each a job of its own: ground, steps, lines; then `play`, `check` and evaluation; fix; finish. Do not build the second before the first is liked.
5. **The whole**, when all missions are there: `play` all, compare the curve with `progression.md`.

For a small change, use the one lead that it concerns, then evaluation.

Work for others goes to the owner as a plan (`propose_work`): new units and art (Design, Gameplay designer), new goals, events or a menu for a second campaign (Engineer; today `tutorial/campaign_catalog.gd` knows one campaign), sounds.

## Missions in the game

- `campaign/missions/*.tres`: title, briefing, scrap, map, outro, lines for losses and kills, steps. A step: text, goal, marker, event, build limit. Listed in `tutorial/campaign_catalog.gd`.
- Goals: `tutorial/tutorial_checks.gd`. Events: `tutorial/tutorial_actions.gd`. If you add a goal, teach it to the bot (`scripts/bot.gd`).
- Maps: `tools/gen_campaign_maps.py`, skill `levels`.
- **Side goals** (`side_goals`, a list of `tutorial/side_goal.gd`): optional, beside the steps, never needed to win. Written like a step (short `text`, `goal`, `marker`, an `action` when it appears) plus `from_step`, `done_line` and `reward`: a step of which only the action counts, e.g. `grant_scrap` with `action_count = 60`. The panel shows them small under the main goal, the end screen lists them.
  - They do not mix with the steps: time and delivered scrap count from when they appear, and enemies they send count only for them. So `targets_destroyed` and `steal` need an action of their own that sends the enemies or the empty tank. `destroyed_named` without one means what is on the map.
  - Goals about what the player has (`own`, `deployed`, `mines`) see the same things as the steps: ask for something else, or for more.
- **Radio lines** (`radio_lines`, a list of `tutorial/radio_line.gd`): said once in the alert feed, without holding up a step. `step` and `after`: seconds after that step began. With a `marker`: when the player's tank comes within `radius` of it, from that moment on. Lines that come together are said one after the other, also those of losses and kills.
- The bot does not seek side goals; `play` says how often they were done on the way.
- The suite `campaign` of the game's tests checks that every mission can be loaded, its markers exist (also those of side goals and radio lines) and its lines are well formed: `tools/run_tests.sh`.

## Before you finish

`check` and `play` on the missions you touched, the tests of the game, and evaluation. Say which numbers moved. Say as well what only a person can judge: whether it is fun, and whether the text can be read in the heat of a fight.
