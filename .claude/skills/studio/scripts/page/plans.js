/* Plans on Home: one that waits for the owner, to change and start, and those
   that run. */
import { el, ask, text } from '/page/tools.js';

export function plans(root, { state, open, title, guard }) {
  let drawn = '';
  const job = name => state().jobs.find(j => j.id === name);
  const names = numbers => numbers.length > 1 ? `jobs ${numbers.join(' and ')}` : `job ${numbers[0]}`;
  const act = (plan, what, more = {}) => guard(() => ask('/plan', { id: plan.id, do: what, ...more }));

  function field(tag, label, value, more = {}) {
    const input = el(tag, { value, ...more });
    return [input, el('label', {}, el('span', { className: 'hint', textContent: label }), input)];
  }
  /* What the owner can change before it starts. */
  function proposal(plan) {
    const able = state().agents.filter(a => a.copy);
    const rows = plan.items.map((item, i) => {
      const keep = el('input', { type: 'checkbox', checked: true });
      const [name, l1] = field('input', 'Title', item.title);
      const who = el('select', {}, ...able.map(a => el('option', { value: a.name, textContent: a.title })));
      who.value = item.agent;
      const [goal, l2] = field('textarea', 'What the agent is told', item.goal, { rows: 5 });
      const [done, l3] = field('textarea', 'Done when', item.done, { rows: 2 });
      const heading = el('strong', { textContent: item.title });
      name.oninput = () => { heading.textContent = name.value; };
      const row = el('div', { className: 'plan-job' },
        el('label', { className: 'plan-line' }, keep, ` ${i + 1}. `, heading),
        el('div', { className: 'row' }, who, el('span', { className: 'hint', textContent:
          [item.after.length ? `after ${names(item.after)}` : '', item.task ? `task ${item.task}` : ''].filter(Boolean).join(', ') })),
        el('details', {}, el('summary', { textContent: 'Read or change' }), l1, l2, l3));
      keep.onchange = () => row.classList.toggle('out', !keep.checked);
      who.setAttribute('aria-label', `Who does job ${i + 1}`);
      return { row, read: () => ({ title: name.value, agent: who.value, goal: goal.value, done: done.value, keep: keep.checked }) };
    });
    return el('section', { className: 'card' }, el('h2', { textContent: `${title(plan.by)} proposes a plan` }), ...text(plan.why),
      ...rows.map(r => r.row),
      el('div', { className: 'row' },
        el('button', { className: 'main', textContent: 'Start', onclick: () => act(plan, 'start', { items: rows.map(r => r.read()) })() }),
        el('button', { textContent: 'Not this plan', onclick: act(plan, 'refuse') }),
        el('span', { className: 'hint', textContent: 'For another plan, write to the agent.' })));
  }
  function running(plan) {
    const line = (item, i) => {
      const j = job(item.job), lost = item.after.filter(n => job(plan.items[n - 1].job)?.state === 'dropped');
      const words = item.state === 'removed' ? 'left out' : j ? { open: 'at work', checking: 'being checked', ready: 'ready to accept' }[j.state] || j.state
        : item.job ? 'over' : lost.length ? `cannot start: ${names(lost)} was dropped` : `after ${names(item.after)}`;
      return el('li', { className: item.state === 'removed' ? 'out' : '' },
        j && !j.closed ? el('button', { textContent: item.title, onclick: () => open(j.id) }) : item.title, ` ${title(item.agent)}, ${words} `,
        ...(item.state === 'waiting' ? [el('button', { textContent: 'Start it now', onclick: act(plan, 'go', { n: i + 1 }) }),
          el('button', { textContent: 'Leave it out', onclick: act(plan, 'skip', { n: i + 1 }) })] : []));
    };
    return el('section', {}, el('h2', { textContent: 'Plan at work' }), ...text(plan.why), el('ol', { className: 'plan' }, ...plan.items.map(line)));
  }
  return {
    /* Only when something changed: the owner may be writing in it. */
    draw() {
      const all = state().plans, jobs = all.flatMap(p => p.items.map(i => job(i.job)?.state));
      const now = JSON.stringify([all, jobs]);
      if (now === drawn) return;
      drawn = now;
      const waiting = all.filter(p => p.state === 'proposed');
      const old = new Map([...root.children].map(c => [c.dataset.plan, c]));
      root.replaceChildren(...waiting.map(p => {
        const known = old.get(`p${p.id}`);
        if (known) return known;
        const card = proposal(p);
        card.dataset.plan = `p${p.id}`;
        return card;
      }), ...all.filter(p => p.state === 'started').map(running));
    },
  };
}
