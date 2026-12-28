/* The shell of the studio: agents, conversation and the place of the modules. */
import { el, ask, text } from '/page/tools.js';

const $ = id => document.getElementById(id);
const MODELS = ['opus', 'sonnet', 'haiku'];
let state = null, agent = null, view = null;
const views = {};               // module, or module@job -> { root, page }
const typing = {};              // agent -> what it is writing now
const drafts = {};              // agent -> { text, pictures, attach }

const draft = () => drafts[agent] ??= { text: '', pictures: [], attach: null };
/* `agent` is a conversation: a job, or an agent. An agent that works in jobs
   has none of its own: a message to it starts a job. */
const job = name => state.jobs.find(j => j.id === name);
const talkOf = name => state.talks.find(t => t.name === name);
const person = name => state.agents.find(a => a.name === (job(name)?.agent || name));
const isOpen = j => j.state === 'open' || j.state === 'ready';
const about = name => person(name) && { ...person(name), state: 'idle', approvals: [], context: 0, ...talkOf(name), title: person(name).title };
const module = name => state.modules.find(m => m.name === name?.split('@')[0]);
/* The module of a job runs in its copy. */
const moduleOf = name => { const m = person(name)?.module, j = job(name); return m && j && isOpen(j) ? `${m}@${name}` : m; };
function fail(e) {
  $('error').hidden = !e;
  $('error').textContent = e ? e.message || e : '';
}
const guard = f => async (...args) => { try { fail(); return await f(...args); } catch (e) { fail(e); } };

/* What a module gets */
function tools(name) {
  const base = `/m/${name}/`, mine = name.split('@')[1] || module(name).agent;
  const plain = name.split('@')[0];
  return {
    el, fail, guard,
    get: (what, q = {}) => ask(base + what + '?' + new URLSearchParams(q)),
    post: (what, body = {}) => ask(base + what, body),
    url: (what, q = {}) => base + what + '?' + new URLSearchParams(q),
    /* What the owner is pointing at: goes with the next message. text is for
       the agent, data is for show() of this module. null: nothing. */
    attach(what) {
      const d = drafts[mine] ??= { text: '', pictures: [], attach: null };
      if (agent === mine) d.text = $('text').value;
      d.attach = what && { ...what, module: plain };
      if (agent === mine) showDraft();
    },
    /* Send a message at once, e.g. for a button of the module. If it starts
       a job, title is its name, and the answer's `agent` the conversation. */
    send: (words, attach = null, to = mine, title = '') =>
      ask('/send', { agent: to, title, text: words, pictures: [], attach: attach && { ...attach, module: plain } }),
    write() { $('text').focus(); },
    agents: () => state.agents,
    talk: () => state.talk,
    go: open,
  };
}

/* Agents, on the left */
function showAgents() {
  const words = { idle: 'your turn', queued: 'in the queue', working: 'working', waiting: 'waits for you', ready: 'ready to accept' };
  const waits = t => t.approvals.length
    || state.talk.questions.some(q => !q.answered && q.agent === t.name);
  const button = (name, title, tip, now, more = '') => {
    const b = el('button', { title: tip, className: more, onclick: () => open(name) }, el('strong', { textContent: title }),
      ...(now ? [el('span', { className: `state hint ${now}`, textContent: words[now] })] : []));
    b.setAttribute('aria-current', name === agent);
    return b;
  };
  const now = t => waits(t) ? 'waiting' : t.state === 'idle' && job(t.name)?.state === 'ready' ? 'ready' : t.state;
  $('agents').replaceChildren(...state.agents.flatMap(a => {
    const t = talkOf(a.name);
    return [button(a.name, a.title, a.description, t && t.state !== 'idle' || t && waits(t) ? now(t) : ''),
      ...state.jobs.filter(j => j.agent === a.name && isOpen(j) && talkOf(j.id)).reverse()
        .map(j => button(j.id, j.title, `${j.id}: ${j.title}`, now(talkOf(j.id)), 'job'))];
  }), ...(state.limit ? [el('p', { className: 'hint', textContent:
    `Usage limit: ${state.limit.status.replaceAll('_', ' ')}` + (state.limit.resets_at
      ? `, until ${new Date(state.limit.resets_at * 1000).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}` : '') })] : []));
  const n = state.talks.filter(t => now(t) === 'waiting' || now(t) === 'ready').length;
  document.title = (n ? `(${n}) ` : '') + 'BZTOP Studio';
  const a = about(agent);
  if (!a) return;
  const j = job(agent);
  $('who').textContent = a.title;
  $('model').hidden = $('fresh').hidden = !talkOf(agent);
  $('job').hidden = !j && !a.copy;
  $('job-title').textContent = j ? j.title : 'New job';
  $('job-state').textContent = j ? isOpen(j) ? j.id : `${j.id}, ${j.state}` : 'Your message starts a job, in a copy of the project of its own.';
  $('job-row').hidden = !j || !isOpen(j);
  $('accept').disabled = a.state !== 'idle';
  $('accept').className = j?.state === 'ready' ? 'main' : '';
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
  if (changed) $('changes').hidden = true;
  history.replaceState(null, '', '#' + name);
  showAgents(); showCards(); showNotes();
  if (changed) { showDraft(); await showLines(); }
  await openModule(moduleOf(name), show);
}
const openModule = guard(async (name, show) => {
  view = name;
  for (const [k, v] of Object.entries(views)) v.root.hidden = k !== name;
  if (!name) return;
  if (!views[name]) {
    const root = el('div', { className: `module-${name.split('@')[0]}` });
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
let late = null;                // lines heard while the history loads
async function showLines() {
  const mine = agent, heard = late = [];
  let lines;
  try { lines = await ask('/history?agent=' + mine); }
  finally { if (late === heard) late = null; }
  if (mine !== agent) return;
  // What was said while the history was on its way may not be in it.
  const known = new Set(lines.slice(-50).map(x => JSON.stringify(x)));
  lines.push(...heard.filter(x => !known.has(JSON.stringify(x))));
  $('lines').replaceChildren(...(lines.length && !talkOf(mine) && !job(mine) ? [el('div', { className: 'info', textContent: 'A conversation from before there were jobs:' })] : []));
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
    if (line.kind === 'finish') {
      node.append(el('h3', { textContent: `Done: ${line.title}` }), ...text(line.text),
        ...(line.unchecked ? [el('p', {}, el('strong', { textContent: 'Not checked: ' }), line.unchecked)] : []));
    } else if (line.kind === 'agent') node.append(...text(line.text));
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
  const owner = module(attach.module)?.agent === person(agent)?.name ? agent : module(attach.module)?.agent;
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
  const open_ = state.talk.questions.filter(q => !q.answered && (q.agent === agent || !person(q.agent)));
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
  const place = module(q.module)?.agent === person(agent)?.name ? agent : module(q.module)?.agent || agent;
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
  const mine = state.talk.notes.filter(n => n.agent === agent || (!job(agent) && person(n.agent)?.name === agent && !talkOf(n.agent))), open_ = mine.filter(n => !n.done);
  $('notes').hidden = !mine.length;
  $('notes').querySelector('summary').textContent = `Notes (${open_.length} open)`;
  $('notes').querySelector('ul').replaceChildren(...mine.toReversed().map(n => {
    const box = el('input', { type: 'checkbox', checked: n.done });
    box.onchange = guard(() => ask('/done', { id: n.id, done: box.checked }));
    return el('li', { className: n.done ? 'done' : '' }, el('label', {}, box, ` ${n.id} done`),
      ...(n.attach ? [pointer(n.attach)] : []), el('div', { textContent: n.text }),
      ...(n.reply ? [el('div', { textContent: 'Reply: ' + n.reply })] : []),
      ...(n.done || n.read ? [] : [el('button', { textContent: 'Send to the agent now', onclick: guard(async () => { const out = await ask('/send-note', { id: n.id }); if (out.agent !== agent) await open(out.agent); }) })]));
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
  const to = agent;
  $('text').value = '';
  let out;
  try { out = await ask(path, { agent: to, text: words, pictures: d.pictures, attach: d.attach }); }
  catch (e) { if (agent === to) $('text').value = words; else drafts[to] = { ...d, text: words }; throw e; }
  drafts[to] = null;
  if (agent === to) showDraft();
  if (out.agent && out.agent !== to && agent === to) await open(out.agent);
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
/* A job: what changed, and its end */
$('see').onclick = guard(async () => {
  if (!$('changes').hidden) { $('changes').hidden = true; return; }
  const c = await ask('/changes?agent=' + agent);
  const parts = c.diff.split(/^(?=diff --git )/m).filter(Boolean);
  $('changes').replaceChildren(el('h1', { textContent: c.files.length ? `${c.files.length} file${c.files.length > 1 ? 's' : ''} changed` : 'Nothing changed yet' }),
    ...(c.files.length ? [el('p', { className: 'hint', textContent: `Accepting makes one commit on ${c.into || 'the current commit'}.` })] : []),
    ...c.files.map(f => {
      const mine = parts.find(p => p.split('\n', 1)[0].endsWith(` b/${f.name}`));
      const count = f.added === '-' ? 'not text' : `+${f.added} −${f.removed}`;
      return el('details', {}, el('summary', {}, f.name, ' ', el('span', { className: 'hint', textContent: count })),
        el('pre', {}, ...(mine || 'Too long to show here.').split('\n').slice(mine ? 1 : 0).map(line => el('span', {
          className: { '+': 'plus', '-': 'minus', '@': 'place' }[line[0]] || '', textContent: line + '\n' }))));
    }));
  $('changes').hidden = false;
});
$('accept').onclick = guard(async () => {
  const mine = agent, title = prompt('Accept this job as one commit. Its message:', job(mine).title);
  if (title === null) return;
  const out = await ask('/accept', { agent: mine, title });
  if (out.conflict) fail(`The project changed in the same places (${out.conflict.join(', ')}). The agent is solving it; accept again when it is done.`);
  else if (agent === mine) await open(person(mine).name);
});
$('drop').onclick = guard(async () => {
  const mine = agent;
  if (!confirm(`Drop "${job(mine).title}"? Its copy of the project is removed. The saved steps stay in git, under refs/studio/${mine}.`)) return;
  await ask('/drop', { agent: mine });
  if (agent === mine) await open(person(mine).name);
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
    if (e.agent === agent) { showTyping(); if (late) late.push(e.line); else addLine(e.line); }
  } else if (e.type === 'agents') {
    for (const k of ['agents', 'talks', 'jobs', 'limit']) state[k] = e[k];
    for (const t of e.talks) if (t.state === 'idle') delete typing[t.name];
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
  await open(talkOf(asked) || person(asked) ? asked : first);
}
const events = new EventSource('/events');
let away = false;
events.onopen = () => { if (!away) return; away = false; load().then(() => fail(), fail); };
events.onmessage = e => { if (state) hear(JSON.parse(e.data)); };
events.onerror = () => { away = true; fail('The studio is not running. This page continues by itself when it is back.'); };
load().catch(fail);
