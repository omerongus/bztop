---
name: gameplay
description: Design how BZTOP plays and propose changes of rules, economy, units, factions, AI and goals, each with a reason, a number that should move and a way to test it. Use it for new mechanics, for "what should we change", and when the analysis found something wrong - even if they only say "the late game is boring".
---

# BZTOP gameplay design

What the game wants to be: `README.md`. Factions: `docs/design/factions.md`. Campaign and endless: `docs/design/`. What the owner already decided: `kb/decisions/`; do not propose it again without a new reason.

## A proposal

Every proposal has these five parts, in this order. If you cannot fill one, you are not ready.

1. **Problem**: what the player lives through, in one sentence.
2. **Evidence**: matches, fights, a play, a report of a player. With numbers and the command. A guess is called a guess.
3. **Change**: the smallest one that could work. What it costs in code and art.
4. **What should move**: one number, from where to where, and what must stay as it is.
5. **How to test**: a command, or what a person should try and feel.

Offer two or three different ideas, not three sizes of one, and "leave it" when that is honest. Put them to the owner with `ask_owner`, the one you recommend first.

## Good changes here

- They give the player a decision, not a chore. If one answer is always right, it is not a decision.
- You are a pilot and a commander at once. A change that keeps the eyes on a menu during a fight costs more than it looks.
- They can be read on the screen: the player sees why it happened.
- They make sides different in how they play, not only in numbers.
- Taking something away counts as a change, and is cheaper.

## Work

- Numbers: try them with `--set` (skills `balance`, `analysis`), and write them only after the owner chose.
- The Analyst measures better than you guess: propose the measurement as a job, or run `matches.py` yourself.
- Rules in code that fit in a few lines: do them. Larger ones go to the Engineer with `propose_work`, your five parts as the goal.
- After the change, measure again and say honestly whether the number moved.
- Write the reason to `kb/decisions/`, also for what was refused.
