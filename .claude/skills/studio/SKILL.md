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

An agent with `copy: yes` in its file changes the game, and works in **jobs**: a message to it starts one, with a copy of the project (a git worktree in `~/.cache/bztop-studio/`) and a conversation of its own. The studio saves the copy after every turn. The agent ends with the tool `finish`; the owner looks at what changed and accepts it as one commit on the branch of the owner's folder, or drops it. The steps of both stay in git: `git branch again refs/studio/design-3`.

- At most two jobs work at once, the others queue: `STUDIO_JOBS=3` changes it.
- If the project changed in the same places, Accept sends the conflict to the agent of the job.
- An agent without `copy` has one conversation, in the owner's folder, and may write only `TODO.md`, `kb/`, `runs/` and `build/`.
- The module of a job runs from its copy. In a tool, the version `HEAD` is where the job began: use `game.commit()`.

## What belongs where

| Folder | What |
|---|---|
| `.claude/agents/NAME.md` | Who the agent is: title, model, its skill, how it works |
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
5. `.claude/agents/NAME.md` with `skills: SKILL` and, if it changes the game, `copy: yes`, and a section "In the studio" in the skill that says what `show` takes.
6. Tests in `SKILL/tests/`, and look at the page with `--stand-in`.

`studio` also has: `post(name, body)`, `url(name, query)`, `send(text, attach, agent, title)`, `write()` (cursor to the message), `agents()`, `talk()` (notes and questions), `go(agent, show)`. `attach` may have `picture`, a name from `places.files()`: the agent sees it.

The module runs in its own process and starts again when code of its skill changes, so you can work on it while the page is open; reload the page for `page.js`.

## What agents may do alone

Two parts, each with a test for every promise:

- `scripts/sandbox.py`, the wall: commands write only in the project, the game's copy and `$TMPDIR`; they do not see the home folder and reach no network but the Python packages. Not even there may they write `.git`, the agents, the studio or the settings.
- `scripts/rules.py`, what asks: deleting outside `build/` and `$TMPDIR`, git changes, installing, stopping programs, protected files, leaving the sandbox.

This stops mistakes. A script can still delete files of the project without asking.

A tool that opens a window uses `game.screen(size)`: Xvfb cannot start in the sandbox.

## Changing the shared part

`studio.py` server and commands, `agents.py` agents and conversations, `jobs.py` jobs and their copies, `rules.py` permissions, `sandbox.py` where commands run, `talk.py` notes and questions, `modules.py` and `host.py` the module processes, `game.py` the copy of the game that tools run, `notify.py` desktop notes, `page/` the page (`studio.js`, `turns.js` the conversation, `home.js` Home). Tests: `uv run --with pytest pytest .claude/skills/studio/tests`; they use `stand_in.py`, no tokens.
