---
name: tasks
description: Keep the plan of BZTOP - TODO.md, its tasks, their order and who works on them. Use it whenever somebody asks what is left, what to do next, whether something is done, or wants to add, split, reorder, finish or hand over a task - even if they only say "what now?".
---

# BZTOP tasks

`TODO.md` is the plan. `python3 .claude/skills/tasks/scripts/tasks.py --help` shows the commands; they change the task you name and leave every other line as it is.

## A good task

- One number, one result that a player or a developer notices.
- Size at the end: S (one short session), M (a few), L (a project: split it).
- Source in italics: where it comes from. `*New*` if you propose it.
- `(owner)` if the owner must decide something before any code.
- The order inside a section is the priority.

## Is it done?

Check it, do not believe the box: look for the commit, the test and the behaviour. Then write what you found with `note`: `**Done:** ...` and `**Left:** ...`. Tick a task only if nothing is left. If only a person can check the rest (sound, feel, two homes), say so and leave it open.

## What next?

Recommend one task and give the reason in a sentence: first what blocks others, then what every player sees, then new content. In the studio, propose it with `propose_work`; elsewhere name the agent who should do it.

## In the studio

The Tasks module shows the same file. To point the owner at a task use `show` in `show_owner` or `ask_owner`: `{"id": "5.2"}`. The owner hands tasks over there; `hand` remembers it (`docs/studio/tasks.json`).

Tests: `uv run --with pytest pytest .claude/skills/tasks/tests`.
