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

Needs `uv` and Claude Code. Left: the agents. Middle: the module. Right: the conversation. What the owner points at in a module goes with the next message.

## What belongs where

| Folder | What |
|---|---|
| `.claude/agents/NAME.md` | Who the agent is: title, model, its skill, how it works |
| `.claude/skills/SKILL/` | What it knows and its command line tool |
| `.claude/skills/SKILL/module/` | The page of that tool |
| `docs/studio/` | Notes, questions and who has a task. In git |
| `.studio/` | Conversations, pictures, recorded plays. This computer only |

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
5. `.claude/agents/NAME.md` with `skills: SKILL`, and a section "In the studio" in the skill that says what `show` takes.
6. Tests in `SKILL/tests/`, and look at the page with `--stand-in`.

`studio` also has: `post(name, body)`, `url(name, query)`, `send(text, attach, agent)`, `write()` (cursor to the message), `agents()`, `talk()` (notes and questions), `go(agent, show)`. `attach` may have `picture`, a name from `places.files()`: the agent sees it.

The module runs in its own process and starts again when code of its skill changes, so you can work on it while the page is open; reload the page for `page.js`.

## What agents may do alone

`scripts/rules.py`, one function, with a test for every promise. Free: reading the project, editing it, running its tools and tests. Everything else waits for the owner; deleting, pushing and installing ask every time. An agent cannot change the rules, the agents or the studio without asking. This stops mistakes, it is not a sandbox: an agent can edit a project script and then run it.

A new tool in `.claude/skills/*/scripts/*.py` is free by its place. So it must not delete or publish anything by itself.

## Changing the shared part

`studio.py` server and commands, `agents.py` conversations, `rules.py` permissions, `talk.py` notes and questions, `modules.py` and `host.py` the module processes, `game.py` the copy of the game that tools run, `page/` the page. Tests: `uv run --with pytest pytest .claude/skills/studio/tests`; they use `stand_in.py`, no tokens.
