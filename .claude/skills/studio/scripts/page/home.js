/* Home: what waits for the owner, who works, what comes next, what is done. */
import { el, ask } from '/page/tools.js';
import { office } from '/page/office.js';
import { thousands, long, clock, action } from '/page/turns.js';

const NEXT = 6;                 // tasks shown

export function home(root, { state, open, title }) {
  const rest = root.querySelector('#rest');   // the plans above draw themselves
  const base = office(root.querySelector('#base'), { state, open });
  let tasks = [];
  const job = name => state().jobs.find(j => j.id === name);
  const card = (label, what, more, className, onclick) => el('button', { className: `row-card ${className}`, onclick },
    el('strong', { textContent: label }), el('span', { className: 'what', textContent: what }),
    el('span', { className: 'hint', textContent: more }));
  const row = (name, what, more, className = '') => card(title(name), what, more, className, () => open(name));
  /* A task: what it is, without its status notes. */
  const plan = t => card(t.id, t.text.split(/\*\*(?:Done|Left|Checked|Note)\b/)[0].replaceAll('*', ''), t.size, '',
    () => open(state().modules.find(m => m.name === 'tasks').agent, { id: t.id }));
  const part = (heading, rows, empty) => el('section', {}, el('h2', { textContent: heading }),
    ...(rows.length ? rows : [el('p', { className: 'hint', textContent: empty })]));
  const ago = then => { const s = Math.max(0, Math.floor(Date.now() / 1000) - then); return s < 60 ? 'just now' : `${long(s)} ago`; };

  function draw() {
    const s = state(), name = t => job(t.name)?.title || '';
    const known = q => s.talks.some(t => t.name === q.agent);
    const waiting = [
      ...s.talks.flatMap(t => t.approvals.map(a => row(t.name, `Allow this? ${a.text.split('\n')[0]}`, name(t), 'waits'))),
      ...s.talk.questions.filter(q => !q.answered).map(q => row(known(q) ? q.agent : s.talks[0]?.name, q.text, known(q) ? job(q.agent)?.title || '' : `asked by ${title(q.agent)}`, 'waits')),
      ...s.jobs.filter(j => j.state === 'ready' && s.talks.find(t => t.name === j.id)?.state === 'idle')
        .map(j => row(j.id, j.title, 'ready to accept', 'ready')),
      ...s.talks.filter(t => t.state === 'idle' && job(t.name)?.state === 'open').map(t => row(t.name, name(t), 'answered; your turn')),
    ];
    const busy = s.talks.filter(t => t.state === 'working' || t.state === 'checking').map(t => {
      const r = row(t.name, name(t) || 'Working', '', 'busy');
      r.lastChild.dataset.began = t.began;
      r.lastChild.dataset.doing = t.doing ? action(t.doing) : t.state === 'checking' ? 'being checked' : 'thinking';
      return r;
    });
    const queued = s.talks.filter(t => t.state === 'queued').map(t => row(t.name, name(t), 'in the queue'));
    const over = s.jobs.filter(j => j.closed).slice(0, NEXT).map(j => row(j.id, j.title,
      `${j.state} ${ago(j.closed)}${j.commit ? `, commit ${j.commit.slice(0, 7)}` : ''}`));
    const used = Object.entries(s.today).filter(([, n]) => n);
    rest.replaceChildren(
      part('Waits for you', waiting, s.plans.some(p => p.state === 'proposed') ? 'The plan above.' : 'Nothing. Tell the Producer what you want next, or pick an agent on the left.'),
      part('Working now', [...busy, ...queued], 'Nobody.'),
      part('Next in the plan', tasks.filter(t => !taken(s).has(t.id)).slice(0, NEXT).map(plan), 'No open tasks in TODO.md.'),
      part('Finished jobs', over, 'None yet.'),
      el('p', { className: 'hint', title: 'New tokens and answers. What is read again from the cache is not counted.', textContent: used.length
        ? `Tokens today: ${used.map(([a, n]) => `${title(a)} ${thousands(n)}`).join(', ')}` : 'No tokens used today.' }));
    tick();
    base.draw();
  }
  /* Tasks that a job or a plan works on. */
  const taken = s => new Set([...s.jobs.filter(j => !j.closed).map(j => j.task),
    ...s.plans.filter(p => p.state === 'started').flatMap(p => p.items.map(i => i.task))]);
  function tick() {
    const now = Math.floor(Date.now() / 1000);
    for (const e of rest.querySelectorAll('[data-began]'))
      e.textContent = `${e.dataset.doing} · ${clock(Math.max(0, now - e.dataset.began))}`;
  }
  async function look() {
    if (!state().modules.some(m => m.name === 'tasks')) return;
    const board = await ask('/m/tasks/board');
    tasks = board.tasks.filter(t => !t.done && !t.id.startsWith('line') && !board.handed[t.id]);
  }
  return { draw, tick, hear: base.hear, async show() { draw(); try { await look(); } finally { draw(); } } };
}
