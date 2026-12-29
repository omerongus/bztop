---
name: studio
description: BZTOP Studio, the local page where the owner works with the agents of the game - conversation, approvals, questions, notes, and one module per kind of work (Art, Balance, Tasks, Playtest). Use it to start the page, to ask the owner something or read their notes from a terminal, and to add or change a module or an agent - even if they only say "open the tool" or "we need a tool for maps".
---

# BZTOP studio

```bash
S="python3 .claude/skills/studio/scripts/studio.py"
$S page                    # http://localhost:8020, uses the Claude login of this computer
$S page --stand-in         # agents that are not Claude: to try the page without tokens
$S notes                   # from a terminal: open notes and questions
$S ask "Which one?" --option "As now" --option "Bigger|+20 %|b.png" --wait
```

Needs `uv`, Claude Code, `bubblewrap` and `socat`; Xvfb for pictures of the game. Left: Home, the agents and their jobs. Middle: Home or the module. Right: the conversation; drag its edge, or press Wide. What the owner points at in a module goes with the next message.

## Jobs

An agent with `copy: yes` in its file changes the game, and works in **jobs**: a message to it starts one, with a copy of the project (a git worktree in `~/.cache/bztop-studio/`) and a conversation of its own. The studio saves the copy after every turn. The agent ends with the tool `finish`, the studio checks the job, and the owner looks at what changed and accepts it as one commit on the branch of the owner's folder, or drops it. The steps of both stay in git: `git branch again refs/studio/design-3`.

- At most two jobs work at once, the others queue: `STUDIO_JOBS=3` changes it.
- If the project changed in the same places, Accept sends the conflict to the agent of the job.
- An agent without `copy` has one conversation, in the owner's folder, and may write only `TODO.md`, `kb/`, `runs/` and `build/`.
- The module of a job runs from its copy. In a tool, the version `HEAD` is where the job began: use `game.commit()`.

**Checks** (`checks.py`): the tests of what changed (the game, or the skills), in a sandbox, then the Reviewer in a conversation of its own that nobody answers. Problems go back to the agent, twice at most; after that the owner sees the job with what is left. A job that changes only notes is not checked. To test something else, add it to `commands()`.

**Plans** (`plans.py`): an agent proposes jobs with the tool `propose_work`; the owner changes and starts them on Home. A job starts when those it comes after are accepted. The agent that proposed the plan hears how it ended.

**Teams** (`team.py`): an agent file with `reports_to: NAME` is not on the page; it works for the agent NAME, and may itself lead others. The studio lets an agent start only those that report to it, and talk (`team_say`, `team_listen`) only with its lead, with those of the same lead, and with its own; the owner hears only the one at the top. Messages arrive with the next action of who gets them. The conversation shows who works and what they told each other. The Campaign designer has such a team, in `.claude/agents/campaign/`. In a terminal nobody enforces this, and there is no `team_say`.

## What belongs where

| Folder | What |
|---|---|
| `.claude/agents/NAME.md`, `.claude/agents/TEAM/NAME.md` | Who the agent is: title, model, its skill, how it works |
| `.claude/skills/SKILL/` | What it knows and its command line tool |
| `.claude/skills/SKILL/module/` | The page of that tool |
| `docs/studio/` | Notes, questions and who has a task. In git. One for all copies |
| `.studio/` | Conversations, jobs, pictures, recorded plays. This computer only. One for all copies |

## Add a module

No change to the shared part is needed. Start with the command line tool in `scripts/`: agents use it, the module only shows it.

1. `module/module.toml`: `title`, `agent`, `order` (place in the list), `requires` (Python packages), `live` (files the module reloads itself).
2. `module/module.py`: two dictionaries, `GET` and `POST`, of `name: function`. A function gets a dictionary and returns something for JSON, or `(bytes, "image/png")`. Raise `ValueError` with a sentence the owner understands.
3. `module/page.js`:

```js
export default async function open(root, studio) {
  const { el, guard } = studio;                 // make elements; show errors
  const maps = await studio.get('maps');        // GET['maps'] of module.py
  root.append(...maps.map(m => el('button', { textContent: m.title, onclick: () =>
    studio.attach({ text: `the map ${m.title}`, data: { map: m.key } }) })));
  return {
    show(data) { /* the same data, from a "Show" button */ },
    close() {},
  };
}
```

4. `module/page.css`, optional: every rule starts with `.module-SKILL`. Colours are variables in `scripts/page/studio.css`.
5. `.claude/agents/NAME.md` with `skills: SKILL` (the first is loaded at once, others when needed), `order` on the page and, if it changes the game, `copy: yes`, and a section "In the studio" in the skill that says what `show` takes. An agent with `helper: yes` is not on the page: only other agents use it (`scout` searches the project). A member of a team has `reports_to`, and `tools` with `mcp__studio__team_say, mcp__studio__team_listen`; a lead needs `Agent` as well.
6. Tests in `SKILL/tests/`, and look at the page with `--stand-in`.

`studio` also has: `post(name, body)`, `url(name, query)`, `send(text, attach, agent, title)`, `write()` (cursor to the message), `agents()`, `talk()` (notes and questions), `go(agent, show)`. `attach` may have `picture`, a name from `places.files()`: the agent sees it.

The module runs in its own process and starts again when code of its skill changes, so you can work on it while the page is open; reload the page for `page.js`.

## What agents may do alone

Two parts, each with a test for every promise:

- `scripts/sandbox.py`, the wall: commands write only in the project, the game's copy and `$TMPDIR`; they do not see the home folder and reach no network but the Python packages. Not even there may they write `.git`, the agents, the studio or the settings.
- `scripts/rules.py`, what asks: deleting outside `build/` and `$TMPDIR`, git changes, installing, stopping programs, protected files, leaving the sandbox.

**Automatic mode** (`settings.py`, the switch "Work without asking" on the left, on at first): what `rules.py` would ask is left to Claude Code's auto mode, which allows it or refuses it to the agent. `rules.grave()` still waits for the owner: leaving the sandbox, publishing, administrator rights, secrets, protected files. Files outside the agent's folder, or being changed by another agent, are refused, not asked. With the switch off everything unusual asks. What the rules allow never reaches the owner, also where Claude Code would ask by itself, as in `.claude/`.

This stops mistakes. A script can still delete files of the project without asking.

A tool that opens a window uses `game.screen(size)`: Xvfb cannot start in the sandbox.

## The base on Home

The agents as people at work, in the colours of the game (`graphics` skill). Everybody has a desk; an agent with a team has a room, with one table per group. A lit desk works, a dark one is off duty. Somebody walks to whom they talk with, a job being checked stands at the Reviewer's desk, and who needs the owner comes to the front. A new agent gets a place by itself; its head and what stands on its desk are in `TRADE` and `THINGS` of `pixels.js`.

## Changing the shared part

`studio.py` server and commands, `agents.py` agents and conversations, `team.py` who starts and talks to whom, `jobs.py` jobs and their copies, `checks.py` tests and review, `plans.py` plans, `rules.py` permissions, `sandbox.py` where commands run, `talk.py` notes and questions, `modules.py` and `host.py` the module processes, `game.py` the copy of the game that tools run, `notify.py` desktop notes, `page/` the page (`studio.js`, `turns.js` the conversation, `team.js` the team in it, `home.js` and `plans.js` Home; the base on it: `cast.js` who does what and sits where, `pixels.js` the drawings, `office.js` the movement). Tests: `uv run --with pytest pytest .claude/skills/studio/tests`; they use `stand_in.py`, no tokens.
