---
name: review
description: Review a finished change of BZTOP before the owner accepts it - what to look for in each kind of change and what is worth stopping it. Use it to check a job, a diff, a branch or a pull request of the game or its tools.
---

# BZTOP review

Read the whole diff first, then the code around it. The studio already ran the tests: do not repeat them, ask what they do not cover.

## Must be fixed

Only what you can show: where, in which situation, what happens.

- Something breaks for a player: a crash, a match that cannot be won, lost progress, a key that does nothing.
- It does not do what the owner asked, or does more than was asked.
- The report says something that is not true, or hides that something was not checked.
- Online breaks: see the section Online of the skill `engineering`.
- A bug was fixed without a test that fails without the fix, though a test was possible.
- Another part used the old behaviour and was forgotten. Search for it.

Everything else is a suggestion (`must: false`), three at most. Taste is the owner's.

## What to ask for each kind

| Change | Ask |
|---|---|
| Game code | What if the unit is dead, freed, packed or on the other side? With the game paused, at another speed, in every mode (skirmish, campaign, endless, tutorial, online)? |
| AI | Can a unit stand still for ever? What if the target disappears? |
| Numbers in `data/` | Did the owner choose them? Were fights measured (`runs/`, `kb/experiments/`)? Do cost and build menu agree? |
| HUD and menus | Small window, long texts, other keys, colour-blind palette? Does the mouse still reach what is behind? |
| Art | Pictures of before and after at game size? Team colour easy to see? |
| Maps | Both sides equal? Scrap reachable? Did the map tool pass? |
| Sound | Loudness close to the others, no clipping, not too often? |
| Tools and skills | Does `--help` still tell the truth? Would an agent without this conversation understand the text? |

## In the terminal

Asked for a review by a person: the same list, most serious first, each with `file:line`. If you find nothing, say so in one line.
