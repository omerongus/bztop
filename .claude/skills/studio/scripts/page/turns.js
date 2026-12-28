/* A conversation as turns: what the owner said, the result, and the steps
   folded into one line. */
import { el, text } from '/page/tools.js';

export const thousands = n => n < 1000 ? `${n}` : n < 1e6 ? `${Math.round(n / 1000)}k` : `${(n / 1e6).toFixed(1)}M`;
export const long = s => s < 60 ? `${s} s` : s < 5400 ? `${Math.round(s / 60)} min` : `${(s / 3600).toFixed(1)} h`;
export const clock = s => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;

const VERBS = { Read: 'Reads', Edit: 'Edits', Write: 'Writes', Bash: '', Skill: 'Loads', Grep: 'Searches', Glob: 'Searches', Agent: 'Asks', Task: 'Asks' };
export const action = ({ tool, text, why, who }) => `${who ? who + ': ' : ''}${VERBS[tool] ?? tool + ':'} ${why || text}`.trim();
/* What one agent of a team told another. */
export const told = ({ by, to, text, how }) => el('details', { className: `step told ${how}` },
  el('summary', {}, el('strong', { textContent: `${by} ${{ asks: 'asks', reports: 'reports to' }[how] || 'to'} ${to}: ` }), text.split('\n')[0]),
  el('pre', { textContent: text }));

/* What stays in sight when a turn is over; the rest are steps. */
const RESULT = new Set(['you', 'finish', 'show', 'error', 'info', 'asked', 'handover', 'check', 'plan', 'ready']);

/* The conversation in `list`, inside `box`, which scrolls. `card(line)` draws what is not a step. */
export function conversation(list, box, tools) {
  let turns = [], live = false;
  const atEnd = () => box.scrollHeight - box.scrollTop - box.clientHeight < 80;
  const toEnd = () => { box.scrollTop = box.scrollHeight; };

  function put(line) {
    let turn = turns.at(-1);
    if (!turn || line.kind === 'you' || (turn.end && line.kind !== 'info')) {
      turn = { lines: [], nodes: new Map(), root: el('section', { className: 'turn' }), steps: null, end: null };
      turns.push(turn);
      list.append(turn.root);
    }
    if (line.kind === 'turn') turn.end = line;
    else turn.lines.push(line);
    return turn;
  }

  function node(turn, line) {
    if (!turn.nodes.has(line)) turn.nodes.set(line, line.kind === 'tool' ? step(line) : line.kind === 'team' ? told(line) : tools.card(line, keepAtEnd));
    return turn.nodes.get(line);
  }
  function step(line) {
    return el('details', { className: 'step' }, el('summary', { textContent: action(line) }),
      ...(line.why ? [el('pre', { textContent: line.text })] : []));
  }
  /* A picture that arrives later makes the box longer. */
  function keepAtEnd(img) {
    const down = atEnd();
    img.onload = () => { if (down) toEnd(); };
    return img;
  }

  function draw(turn, last) {
    const working = last && live, words = turn.lines.filter(l => l.kind === 'agent');
    const answer = working ? null : words.at(-1);
    const seen = [], steps = [];
    for (const line of turn.lines) {
      if (line.kind === 'result') {
        const of = turn.lines.find(l => l.kind === 'tool' && l.id === line.id);
        if (of && line.text && !turn.nodes.has(line)) {
          turn.nodes.set(line, el('pre', { className: line.bad ? 'bad' : '', textContent: (line.bad ? 'Failed: ' : '') + line.text }));
          node(turn, of).append(turn.nodes.get(line));
        }
      } else if (RESULT.has(line.kind) || line === answer || (working && line.kind === 'agent')) seen.push(node(turn, line));
      else steps.push(node(turn, line));
    }
    const count = turn.lines.filter(l => l.kind === 'tool').length, talk = turn.lines.filter(l => l.kind === 'team').length;
    if (steps.length) {
      turn.steps ??= el('details', { className: 'steps' }, el('summary'), el('div'));
      turn.steps.firstChild.textContent = [`${count} step${count === 1 ? '' : 's'}`, ...(talk ? [`${talk} messages in the team`] : []),
        ...(turn.end ? [long(turn.end.seconds), `${thousands(turn.end.tokens)} tokens`] : [])].join(', ');
      turn.steps.lastChild.replaceChildren(...steps);
    }
    turn.root.replaceChildren(...seen, ...(steps.length ? [turn.steps] : []));
  }

  return {
    /* All lines anew. */
    fill(lines, working) {
      turns = []; live = working;
      list.replaceChildren();
      for (const line of lines) put(line);
      turns.forEach((t, i) => draw(t, i === turns.length - 1));
      toEnd();
    },
    add(line) {
      const down = atEnd(), before = turns.at(-1), turn = put(line);
      if (before && before !== turn) draw(before, false);
      draw(turn, true);
      if (down || line.kind === 'you') toEnd();
    },
    /* Whether the agent works: its last turn is folded when it ends. */
    working(now) {
      if (now === live) return;
      const down = atEnd();
      live = now;
      if (turns.length) draw(turns.at(-1), true);
      if (down) toEnd();
    },
    follow(change) { const down = atEnd(); change(); if (down) toEnd(); },
    team: () => turns.flatMap(t => t.lines).filter(l => l.kind === 'team'),
    pictures: () => turns.flatMap(t => t.lines).filter(l => l.kind === 'show' && l.picture),
  };
}
