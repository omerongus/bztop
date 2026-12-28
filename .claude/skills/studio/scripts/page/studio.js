/* The shell of the studio: agents, conversation and the place of the modules. */
import { el, ask, text } from '/page/tools.js';

const $ = id => document.getElementById(id);
const MODELS = ['opus', 'sonnet', 'haiku'];
let state = null, agent = null, view = null;
const views = {};               // module -> { root, page }
const typing = {};              // agent -> what it is writing now
const drafts = {};              // agent -> { text, pictures, attach }

const draft = () => drafts[agent] ??= { text: '', pictures: [], attach: null };
const about = name => state.agents.find(a => a.name === name);
const module = name => state.modules.find(m => m.name === name);
function fail(e) {
  $('error').hidden = !e;
  $('error').textContent = e ? e.message || e : '';
}
const guard = f => async (...args) => { try { fail(); return await f(...args); } catch (e) { fail(e); } };

/* What a module gets */
function tools(name) {
  const base = `/m/${name}/`;
  return {
    el, fail, guard,
    get: (what, q = {}) => ask(base + what + '?' + new URLSearchParams(q)),
    post: (what, body = {}) => ask(base + what, body),
    url: (what, q = {}) => base + what + '?' + new URLSearchParams(q),
    /* What the owner is pointing at: goes with the next message. text is for
       the agent, data is for show() of this module. null: nothing. */
    attach(what) {
      const d = drafts[module(name).agent] ??= { text: '', pictures: [], attach: null };
      d.attach = what && { ...what, module: name };
      if (agent === module(name).agent) showDraft();
    },
    /* Send a message at once, e.g. for a button of the module. */
    send: (words, attach = null, to = module(name).agent) =>
      ask('/send', { agent: to, text: words, pictures: [], attach: attach && { ...attach, module: name } }),
    write() { $('text').focus(); },
    agents: () => state.agents,
    talk: () => state.talk,
    go: open,
  };
}

/* Agents, on the left */
function showAgents() {
  const words = { idle: 'ready', working: 'working', waiting: 'waits for you' };
  const waits = a => a.approvals.length
    || state.talk.questions.some(q => !q.answered && q.agent === a.name);
  $('agents').replaceChildren(...state.agents.map(a => {
    const m = module(a.module), now = waits(a) ? 'waiting' : a.state;
    const b = el('button', { title: a.description, onclick: () => open(a.name) },
      el('strong', { textContent: m ? m.title : a.title }),
      el('span', { className: `state hint ${now}`, textContent: words[now] }));
    b.setAttribute('aria-current', a.name === agent);
    return b;
  }), ...(state.limit ? [el('p', { className: 'hint', textContent:
    `Usage limit: ${state.limit.status.replaceAll('_', ' ')}` + (state.limit.resets_at
      ? `, until ${new Date(state.limit.resets_at * 1000).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}` : '') })] : []));
  const n = state.agents.filter(waits).length;
  document.title = (n ? `(${n}) ` : '') + 'BZTOP Studio';
  const a = about(agent);
  if (!a) return;
  $('who').textContent = a.title;
  $('model').value = a.model;
  $('memory').textContent = a.context ? `${Math.round(a.context / 1000)}k tokens in mind` : '';
  $('stop').hidden = a.state === 'idle';
}

/* Open an agent and its module, and show something in it */
async function open(name, show = null) {
  const a = about(name);
  if (!a) return;
  if (agent && agent !== name) draft().text = $('text').value;
  const changed = agent !== name;
  agent = name;
  history.replaceState(null, '', '#' + name);
  showAgents(); showCards(); showNotes();
  if (changed) { showDraft(); await showLines(); }
  await openModule(a.module, show);
}
const openModule = guard(async (name, show) => {
  view = name;
  for (const [k, v] of Object.entries(views)) v.root.hidden = k !== name;
  if (!name) return;
  if (!views[name]) {
    const root = el('div', { className: `module-${name}` });
    const v = views[name] = { root };
    $('views').append(root);
    v.ready = (async () => {
      const stamp = Date.now();
      await new Promise(done => {
        const css = el('link', { rel: 'stylesheet', href: `/m/${name}/page.css?${stamp}`, onload: done, onerror: done });
        root.append(css);
      });
      const code = await import(`/m/${name}/page.js?${stamp}`);
      v.page = await code.default(root, tools(name)) || {};
    })();
    try { await v.ready; } catch (e) { root.remove(); delete views[name]; throw e; }
  }
  await views[name].ready;
  if (show && views[name].page.show) await views[name].page.show(show);
});

/* The conversation */
const names = { you: 'You', agent: 'Agent' };
async function showLines() {
  const mine = agent;
  const lines = await ask('/history?agent=' + mine);
  if (mine !== agent) return;
  $('lines').replaceChildren();
  for (const line of lines) addLine(line);
  showTyping();
  $('lines').scrollTop = $('lines').scrollHeight;
}
function addLine(line) {
  const box = $('lines'), down = box.scrollHeight - box.scrollTop - box.clientHeight < 80;
  const last = $('typing')?.previousElementSibling ?? ($('typing') ? null : box.lastElementChild);
  if (line.kind === 'tool' || line.kind === 'result') {
    let work = last?.matches('details.work') ? last : null;
    if (line.kind === 'result') {
      const row = work?.querySelector(`[data-id="${CSS.escape(line.id)}"]`) || box.querySelector(`[data-id="${CSS.escape(line.id)}"]`);
      if (row && line.text) row.append(el('pre', { textContent: (line.bad ? 'Failed: ' : '') + line.text }));
      return;
    }
    if (!work) {
      work = el('details', { className: 'work' }, el('summary'), el('div'));
      insert(work);
    }
    const row = el('div', { textContent: `${line.tool}: ${line.text}` });
    row.dataset.id = line.id;
    work.lastChild.append(row);
    const n = work.lastChild.childElementCount;
    work.firstChild.textContent = `${n} action${n > 1 ? 's' : ''}, last: ${line.text || line.tool}`.slice(0, 90);
  } else if (line.kind === 'approval') {
    insert(el('div', { className: 'approval', textContent: `${line.allowed ? 'You allowed' : 'Not allowed'}: ${line.text.split('\n')[0]}` + (line.reason ? ` (${line.reason})` : '') }));
  } else {
    const node = el('div', { className: line.kind });
    if (line.attach) node.append(pointer(line.attach));
    if (line.kind === 'agent') node.append(...text(line.text));
    else node.append(line.text || '');
    for (const p of line.pictures || (line.picture ? [line.picture] : []))
      node.append(el('a', { href: '/picture?name=' + p, target: '_blank' }, el('img', { src: '/picture?name=' + p, alt: line.text || 'Picture', onload: () => { if (down) box.scrollTop = box.scrollHeight; } })));
    if (line.show) node.append(el('button', { textContent: 'Show it in the module', onclick: () => open(agent, line.show) }));
    insert(node);
  }
  if (down) box.scrollTop = box.scrollHeight;
}
function insert(node) {
  if ($('typing')) $('typing').before(node); else $('lines').append(node);
}
function pointer(attach) {
  const owner = module(attach.module)?.agent;
  return el('div', { className: 'about' }, attach.text, ' ', ...(attach.data && owner ? [el('button', { type: 'button', textContent: 'Show', onclick: () => open(owner, attach.data) })] : []));
}
function showTyping() {
  const now = typing[agent];
  if (!now) return $('typing')?.remove();
  const box = $('lines'), down = box.scrollHeight - box.scrollTop - box.clientHeight < 80;
  if (!$('typing')) box.append(el('div', { id: 'typing', className: 'agent' }));
  $('typing').replaceChildren(...text(now));
  if (down) box.scrollTop = box.scrollHeight;
}

/* Questions and approvals: what waits for the owner */
function showCards() {
  const open_ = state.talk.questions.filter(q => !q.answered && (q.agent === agent || !about(q.agent)));
  const sig = JSON.stringify([agent, open_, about(agent)?.approvals]);
  if (sig === showCards.last) return;             // keeps a half-written answer
  showCards.last = sig;
  $('cards').replaceChildren(...(about(agent)?.approvals || []).map(approval), ...open_.map(question));
}
function approval(card) {
  const reason = el('input', { placeholder: 'Reason, if you refuse (optional)' });
  reason.setAttribute('aria-label', 'Reason');
  const say = (allowed, always = false) => guard(() => ask('/approve', { agent, id: card.id, allowed, always, reason: reason.value }));
  return el('section', { className: 'card' }, el('h2', { textContent: `Allow this? (${card.tool})` }),
    el('pre', { textContent: card.text }), el('p', { className: 'hint', textContent: card.why }), reason,
    el('div', { className: 'row' }, el('button', { className: 'good', textContent: 'Allow', onclick: say(true) }),
      ...(card.repeat ? [el('button', { textContent: 'Allow, don’t ask again', title: 'For exactly this command, in this conversation', onclick: say(true, true) })] : []),
      el('button', { className: 'bad', textContent: 'Refuse', onclick: say(false) })));
}
function question(q) {
  const comment = el('input', { placeholder: q.options.length ? 'Comment (optional)' : 'Your answer' });
  comment.setAttribute('aria-label', 'Answer');
  const say = choice => guard(() => ask('/answer', { id: q.id, choice, comment: comment.value }));
  comment.onkeydown = e => { if (e.key === 'Enter' && !q.options.length) say(null)(); };
  const place = module(q.module)?.agent || agent;
  return el('section', { className: 'card' }, el('h2', { textContent: q.text }),
    ...q.options.map((o, i) => el('div', { className: 'option' }, el('strong', { textContent: o.title }),
      ...(o.detail ? [el('div', { className: 'hint', textContent: o.detail })] : []),
      ...(o.picture ? [el('a', { href: '/picture?name=' + o.picture, target: '_blank' }, el('img', { src: '/picture?name=' + o.picture, alt: o.title }))] : []),
      el('div', { className: 'row' }, ...(o.show ? [el('button', { textContent: 'Look', onclick: () => open(place, o.show) })] : []),
        el('button', { textContent: 'Choose this', onclick: say(i) })))),
    comment, el('button', { textContent: q.options.length ? 'None of these' : 'Answer', onclick: say(null) }));
}

/* Notes: kept in the project, for later or for the other computer */
function showNotes() {
  const mine = state.talk.notes.filter(n => n.agent === agent), open_ = mine.filter(n => !n.done);
  $('notes').hidden = !mine.length;
  $('notes').querySelector('summary').textContent = `Notes (${open_.length} open)`;
  $('notes').querySelector('ul').replaceChildren(...mine.toReversed().map(n => {
    const box = el('input', { type: 'checkbox', checked: n.done });
    box.onchange = guard(() => ask('/done', { id: n.id, done: box.checked }));
    return el('li', { className: n.done ? 'done' : '' }, el('label', {}, box, ` ${n.id} done`),
      ...(n.attach ? [pointer(n.attach)] : []), el('div', { textContent: n.text }),
      ...(n.reply ? [el('div', { textContent: 'Reply: ' + n.reply })] : []),
      ...(n.done || n.read ? [] : [el('button', { textContent: 'Send to the agent now', onclick: guard(() => ask('/send-note', { id: n.id })) })]));
  }));
}

/* Writing a message */
function showDraft() {
  const d = draft();
  $('text').value = d.text;
  showAttached();
}
function showAttached() {
  const d = draft();
  $('attached').replaceChildren(
    ...(d.attach ? [el('div', { className: 'about' }, 'About: ' + d.attach.text,
      el('button', { type: 'button', textContent: '×', title: 'Leave it out', onclick: () => { d.attach = null; showAttached(); } }))] : []),
    ...d.pictures.map((p, i) => el('img', { src: p, alt: 'Picture to send; click to remove', title: 'Click to remove', onclick: () => { d.pictures.splice(i, 1); showAttached(); } })));
}
const deliver = path => guard(async () => {
  const d = draft();
  const words = $('text').value;
  if (!words.trim() && !d.pictures.length && (path === '/note' || !d.attach)) return $('text').focus();
  if (path === '/note' && d.pictures.length) throw new Error('A note cannot hold pictures. Send them, or remove them.');
  $('text').value = '';
  try { await ask(path, { agent, text: words, pictures: d.pictures, attach: d.attach }); }
  catch (e) { $('text').value = words; throw e; }
  drafts[agent] = null;
  showDraft();
});
$('form').onsubmit = e => { e.preventDefault(); deliver('/send')(); };
$('later').onclick = deliver('/note');
$('text').onkeydown = e => {
  if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); deliver('/send')(); }
};
$('stop').onclick = guard(() => ask('/stop', { agent }));
$('fresh').onclick = guard(async () => {
  if (confirm('Start a new conversation? The agent forgets this one, but not what is in the project.')) await ask('/fresh', { agent });
});
$('model').append(...MODELS.map(m => el('option', { textContent: m })));
$('model').onchange = guard(() => ask('/model', { agent, model: $('model').value }));
function addPictures(files) {
  for (const f of files) {
    if (!f.type.startsWith('image/')) continue;
    const r = new FileReader(), d = draft();
    r.onload = () => { d.pictures.push(r.result); showAttached(); };
    r.readAsDataURL(f);
  }
}
$('file').onchange = () => { addPictures($('file').files); $('file').value = ''; };
addEventListener('paste', e => addPictures(e.clipboardData.files));

/* What happens */
function hear(e) {
  if (e.type === 'typing') {
    typing[e.agent] = (typing[e.agent] || '') + e.text;
    if (e.agent === agent) showTyping();
  } else if (e.type === 'line') {
    if (e.line.kind !== 'result') delete typing[e.agent];
    if (e.agent === agent) { showTyping(); addLine(e.line); }
  } else if (e.type === 'agents') {
    state.agents = e.agents; state.limit = e.limit;
    for (const a of e.agents) if (a.state === 'idle') delete typing[a.name];
    showTyping(); showAgents(); showCards();
  } else if (e.type === 'talk') {
    state.talk = e.talk;
    showAgents(); showCards(); showNotes();
    for (const v of Object.values(views)) v.page?.talk?.(state.talk);
  } else if (e.type === 'code' && views[e.module]) {
    views[e.module].page?.close?.();
    views[e.module].root.remove();
    delete views[e.module];
    if (view === e.module) openModule(view);
  }
}
async function load() {
  state = await ask('/state');
  if (!state.agents.length) return fail('There are no agents in .claude/agents/.');
  const asked = location.hash.slice(1);
  agent = null;
  const first = state.modules.map(m => m.agent).find(about) || state.agents[0].name;
  await open(about(asked) ? asked : first);
}
const events = new EventSource('/events');
let away = false;
events.onopen = () => { if (!away) return; away = false; load().then(() => fail(), fail); };
events.onmessage = e => { if (state) hear(JSON.parse(e.data)); };
events.onerror = () => { away = true; fail('The studio is not running. This page continues by itself when it is back.'); };
load().catch(fail);
