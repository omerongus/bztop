/* The team of the agent in the conversation: who is in it, who works now, and
   what one of them said and heard. */
import { el } from '/page/tools.js';
import { action, told } from '/page/turns.js';

const SHOWN = 40;               // messages of one member

export function team(root, { about, lines }) {
  const summary = root.querySelector('summary'), body = root.lastElementChild;
  let chosen = null, last = '';

  function draw() {
    const a = about(), all = a?.team || [];     // here: who works now
    const members = a?.members || [];
    root.hidden = !members.length;
    if (root.hidden) return;
    const busy = new Map(all.map(t => [t.name, t.doing]));
    const name = m => m.title;
    summary.textContent = busy.size
      ? `Team: ${members.filter(m => busy.has(m.name)).map(name).join(', ')} at work`
      : `Team of ${members.length}, nobody at work`;
    if (!root.open) return;
    const talk = lines().filter(l => l.by === chosen || l.to === chosen).slice(-SHOWN);
    const now = JSON.stringify([a.name, chosen, all, talk.length]);
    if (now === last) return;                   // keeps what is unfolded
    last = now;
    const chip = m => {
      const doing = busy.get(m.name);
      const b = el('button', { type: 'button', className: busy.has(m.name) ? 'busy' : '', title: `${m.description} (${m.model})`,
        onclick: () => { chosen = chosen === name(m) ? null : name(m); draw(); } }, name(m),
        ...(doing ? [el('span', { className: 'hint', textContent: action({ ...doing, who: '' }).slice(0, 60) })] : []));
      b.setAttribute('aria-pressed', chosen === name(m));
      return b;
    };
    const of = lead => members.filter(m => m.reports_to === lead);
    body.replaceChildren(
      el('div', { className: 'groups' }, ...of(a.top).map(lead => el('div', { className: 'group' }, chip(lead), ...of(lead.name).map(chip)))),
      ...(chosen ? [el('h3', { textContent: `${chosen}, said and heard` }),
        ...(talk.length ? talk.map(told) : [el('p', { className: 'hint', textContent: 'Nothing in this conversation yet.' })])]
        : [el('p', { className: 'hint', textContent: 'Each group talks inside itself and with its lead, the leads with each other. Choose one to read what it said and heard.' })]));
  }
  root.ontoggle = () => { last = ''; draw(); };
  return { draw };
}
