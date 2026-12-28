/* Tasks: TODO.md as a list to tick, order, write and hand over.
   show({ id }) opens a task. */
import { text as markdown } from '/page/tools.js';

const LOOK_AGAIN = 3000;        // ms; agents change the file too

export default async function open(root, studio) {
  const { el, guard } = studio;
  const list = el('div'), all = el('input', { type: 'checkbox' });
  const left = el('span', { className: 'hint' });
  root.append(el('header', {}, el('h1', { textContent: 'Tasks' }),
    el('label', {}, all, ' show what is done'), left));
  let board = null, chosen = null, writing = null, timer = null, closed = false;

  const place = el('select', { ariaLabel: 'Section' });
  const fresh = el('input', { type: 'text', placeholder: 'New task', ariaLabel: 'New task' });
  root.append(el('form', { className: 'row', onsubmit: guard(async e => {
    e.preventDefault();
    const out = await studio.post('add', { section: place.value, text: fresh.value });
    fresh.value = '';
    draw(out);
    choose(out.id);
  }) }, fresh, place, el('button', { textContent: 'Add' })), list);

  const main = text => text.split(/(?=\*\*(?:Done|Left|Checked|Note)\b)/);
  const button = (textContent, onclick, more = {}) =>
    el('button', { type: 'button', textContent, onclick: guard(onclick), ...more });
  const change = async (what, body) => { draw(await studio.post(what, body)); };

  function draw(next = board) {
    board = next;
    const open = board.tasks.filter(t => !t.done).length;
    left.textContent = `${open} open, ${board.tasks.length - open} done, in TODO.md`;
    list.replaceChildren(...board.sections.flatMap(name => {
      const mine = board.tasks.filter(t => t.section === name && (all.checked || !t.done || t.id === chosen));
      return mine.length ? [el('section', {}, el('h2', { textContent: name }),
        ...mine.map((t, i) => row(t, mine[i - 1], mine[i + 1], mine[i + 2])))] : [];
    }));
  }

  function row(t, above, below, after) {
    const who = board.handed[t.id], name = who && (studio.agents().find(a => a.name === who.agent)?.title || who.agent);
    const box = el('input', { type: 'checkbox', checked: t.done, ariaLabel: `${t.id} is done`,
      onchange: guard(() => change('tick', { id: t.id, raw: t.raw, done: box.checked })) });
    const [words, ...rest] = main(t.text);
    const title = el('button', { type: 'button', className: 'title', onclick: () => choose(t.id === chosen ? null : t.id) },
      ...markdown(words));
    title.setAttribute('aria-expanded', t.id === chosen);
    const head = el('div', { className: 'task' + (t.done ? ' done' : '') }, box,
      el('span', { className: 'number', textContent: t.id.startsWith('line') ? '' : t.id }), title,
      el('span', { className: 'tags' },
        ...(name ? [el('span', { className: 'who', textContent: `with ${name}` })] : []),
        ...(t.owner && !t.done ? [el('span', { className: 'yours', textContent: 'you decide' })] : [])));
    if (t.id !== chosen) return head;

    const agent = el('select', { ariaLabel: 'Agent' }, ...studio.agents().map(a => el('option', { value: a.name, textContent: a.title })));
    if (who) agent.value = who.agent;
    const words2 = el('input', { type: 'text', placeholder: 'What to do or watch for (optional)', className: 'wish' });
    const body = el('div', { className: 'body' }, ...rest.flatMap(markdown));
    if (writing === t.id) {
      const area = el('textarea', { value: t.text, rows: 6, ariaLabel: 'Text of the task' });
      body.replaceChildren(area, el('div', { className: 'row' },
        button('Save', async () => { writing = null; await change('edit', { id: t.id, raw: t.raw, text: area.value }); }),
        button('Cancel', () => { writing = null; draw(); })));
    } else body.append(
      el('div', { className: 'row' }, 'Hand it to', agent, words2, button('Hand over', () => hand(t, agent.value, words2.value))),
      el('div', { className: 'row' },
        button('Edit text', () => { writing = t.id; draw(); }),
        button('Up', () => change('move', { id: t.id, raw: t.raw, before: above.id }), { disabled: !above }),
        button('Down', () => change('move', { id: t.id, raw: t.raw, before: after ? after.id : null }), { disabled: !below }),
        ...(who ? [button('Take it back', () => change('hand', { id: t.id, agent: null }))] : [])));
    return el('div', { className: 'open' }, head, body);
  }

  /* The chosen task goes with the next message to the producer. */
  function choose(id) {
    chosen = id; writing = null;
    const t = board.tasks.find(x => x.id === id);
    studio.attach(t ? about(t) : null);
    draw();
  }
  const about = t => ({ text: `task ${t.id} of TODO.md: ${t.text}`, data: { id: t.id } });

  async function hand(t, agent, wish) {
    const out = await studio.send(`Please do task ${t.id} of TODO.md. Read what it points to first. `
      + 'Ask me before you decide something that is a matter of taste. When it is done and checked, tell me; '
      + 'I tick it.' + (wish.trim() ? `\n\n${wish.trim()}` : ''), about(t), agent,
      `${t.id} ${main(t.text)[0].replaceAll('*', '').split(/[.:] /)[0]}`);
    studio.attach(null);
    await change('hand', { id: t.id, agent });
    await studio.go(out.agent);
  }

  all.onchange = () => draw();
  async function watch() {
    if (closed) return;
    if (root.offsetParent && !root.querySelector('input[type=text]:focus, textarea, select:focus')) try {
      const next = await studio.get('board');
      if (JSON.stringify(next) !== JSON.stringify({ sections: board.sections, tasks: board.tasks, handed: board.handed })) draw(next);
    } catch { /* the next look may work */ }
    timer = setTimeout(watch, LOOK_AGAIN);
  }
  draw(await studio.get('board'));
  place.append(...board.sections.map(x => el('option', { value: x.match(/^\d+/)[0], textContent: x })));
  timer = setTimeout(watch, LOOK_AGAIN);
  return {
    async show(data) {
      draw(await studio.get('board'));
      if (board.tasks.find(t => t.id === data.id)) { chosen = data.id; draw(); root.querySelector('.open')?.scrollIntoView({ block: 'center' }); }
    },
    close() { closed = true; clearTimeout(timer); },
  };
}
