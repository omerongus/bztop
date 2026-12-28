/* Art has two halves: units, with sliders, and screens of the real game.
   show({ key, values, team, x, y, strokes }) opens a unit; all but key are
   optional. Spots are in the unit's own coordinates, +x forward, +y right.
   show({ screen, panel, before, now, spots, strokes }) opens a screen; all but
   screen are optional. Spots are parts of the whole picture, 0-1. */
export default async function start(root, studio) {
  const { el } = studio;
  const halves = {};
  const tabs = el('div', { className: 'halves' });
  root.append(tabs);
  let current = null;
  async function open(name) {
    if (current !== name) studio.attach(null);
    current = name;
    for (const b of tabs.children) b.setAttribute('aria-pressed', b.dataset.half === name);
    for (const [n, h] of Object.entries(halves)) h.box.hidden = n !== name;
    if (!halves[name]) {
      const box = el('div', { className: `half-${name}` });
      root.append(box);
      halves[name] = { box, page: (name === 'units' ? units : screens)(box, studio) };
    }
    localStorage.setItem('art-half', name);
    return halves[name].page;
  }
  for (const [name, title] of [['units', 'Units and buildings'], ['screens', 'Screens: HUD, menus, maps']]) {
    const b = el('button', { textContent: title, onclick: studio.guard(() => open(name)) });
    b.dataset.half = name;
    tabs.append(b);
  }
  await open(localStorage.getItem('art-half') === 'screens' ? 'screens' : 'units');
  return {
    async show(data) { return (await open(data.screen ? 'screens' : 'units')).show(data); },
    talk() { for (const h of Object.values(halves)) h.page.then(p => p.talk()); },
    close() { for (const h of Object.values(halves)) h.page.then(p => p.close()); },
  };
}

/* Units */
const PAGE = `<header>
  <label>Unit <select data-id="key"></select></label>
  <label>Team <select data-id="team"><option>blue<option>red</select></label>
  <label>Heading <input data-id="heading" type="range" min="0" max="345" step="15" value="0">
    <span data-id="degrees">0°</span></label>
  <label>Damage <select data-id="damage"></select></label>
  <label>Ground <select data-id="ground"></select></label>
  <label>Game size <select data-id="view"><option value="game">every heading
    <option value="lineup">next to its relatives</select></label>
  <label>Before <select data-id="ref"></select></label>
  <label><input data-id="side" type="checkbox" checked> side by side</label>
  <label><input data-id="motion" type="checkbox" checked> motion</label>
  <span data-id="status" class="hint" role="status"></span>
</header>
<main>
  <div>
    <div class="pair">
      <figure class="old"><figcaption>Before, close up</figcaption>
        <div class="shot" data-id="close-old"><img alt=""></div></figure>
      <figure><figcaption>Now, close up. Click a spot or draw on it, then write to the agent</figcaption>
        <div class="shot close-now" data-id="close-now"><img alt=""></div></figure>
    </div>
    <div class="pair">
      <figure class="old"><figcaption>Before, game size</figcaption>
        <div class="shot" data-id="field-old"><img alt=""></div></figure>
      <figure><figcaption>Now, game size</figcaption>
        <div class="shot" data-id="field-now"><img alt=""></div></figure>
    </div>
    <p class="hint">Hold B to flip "now" to "before" in place.</p>
  </div>
  <aside>
    <section>
      <h2>Sliders</h2>
      <div data-id="knobs"></div>
      <button data-id="save" disabled>Save to the code</button>
      <button data-id="reset" disabled>Reset</button>
    </section>
    <section>
      <button data-id="unpin" hidden>Clear marks</button>
    </section>
  </aside>
</main>
`;

async function units(root, studio) {
const { el, fail } = studio;
root.insertAdjacentHTML('beforeend', PAGE);
const $ = id => root.querySelector(`[data-id="${id}"]`);
let values = {}, spot = null, place = null, version = null, strokes = [], closed = false;
let turn = 0, flipped = false, dragging = false;
const shots = {};               // slot -> data URL of the last picture
const drawn = {};               // slot -> what its "before" picture shows; sliders don't change it

/* Pictures: the quick one first. A newer change drops the rest of the queue. */
async function draw() {
  const mine = ++turn, side = $('side').checked;
  const jobs = [['field-now', $('view').value, '']];
  if (!dragging) {
    jobs.push(['close-now', 'close', ''], ['field-old', $('view').value, $('ref').value],
              ['close-old', 'close', $('ref').value]);
  }
  for (const [slot] of jobs) $(slot).classList.add('busy');
  $('status').textContent = 'Drawing…';
  let error = null, ms = 0;
  while (draw.running) await draw.running;
  for (const [slot, view, ref] of jobs) {
    if (mine !== turn) return;
    const q = new URLSearchParams({ key: $('key').value, view, ref,
      team: $('team').value, heading: $('heading').value, ground: $('ground').value,
      damage: $('damage').value, knobs: JSON.stringify(ref ? {} : values),
      motion: $('motion').checked && !dragging ? 1 : '' });
    if (ref && drawn[slot] === '' + q) { $(slot).classList.remove('busy'); continue; }
    let out = null;
    const job = studio.get('frame', q).then(o => { out = o; }, e => {
      if (ref) shots[slot] = null;        // e.g. the unit is newer than that commit
      if (!ref || !/^There is no/.test(e.message)) error = error || e;
    });
    draw.running = job;
    await job;
    draw.running = null;
    if (mine !== turn) return;
    if (out) {
      shots[slot] = 'data:image/png;base64,' + out.png;
      ms += out.ms;
      drawn[slot] = '' + q;
      if (slot === 'close-now') place = out.place;
      if (!ref) showKnobs(out.knobs);
    }
    $(slot).classList.remove('busy');
    show();
  }
  fail(error);
  $('status').textContent = error ? 'Showing the last good picture' : `Drawn in ${(ms / 1000).toFixed(1)} s`;
}
function show() {
  for (const slot of ['close-now', 'field-now', 'close-old', 'field-old']) {
    const src = shots[flipped ? slot.replace('now', 'old') : slot];
    const img = $(slot).firstElementChild;
    img.hidden = !src;
    if (src && img.src !== src) img.src = src;
  }
  showPins();
}

/* Sliders */
function showKnobs(found) {
  const names = Object.keys(found);
  const sig = JSON.stringify(found);
  if (sig === showKnobs.last) return;
  showKnobs.last = sig;
  for (const n of Object.keys(values)) if (!found[n] || values[n] === found[n][0]) delete values[n];
  $('knobs').replaceChildren(...names.map(name => {
    const [def, lo, hi] = found[name];
    const out = el('span', { textContent: values[name] ?? def });
    const input = el('input', { type: 'range', min: lo, max: hi, step: (hi - lo) / 100 < .02 ? .01 : .1,
                                value: values[name] ?? def });
    const row = el('label', { className: 'knob' }, el('span', { textContent: name.split('/')[1] }), out, input);
    row.classList.toggle('moved', name in values);
    input.oninput = () => {
      const v = +input.value;
      if (v === def) delete values[name]; else values[name] = v;
      out.textContent = v;
      row.classList.toggle('moved', name in values);
      dragging = true;
      buttons();
      later();
    };
    input.onchange = () => { dragging = false; later(); point(); };
    return row;
  }));
  if (!names.length) $('knobs').replaceChildren(el('p', { className: 'hint',
    textContent: "None yet. Write a number as knob('" + $('key').value + "/name', value, min, max) in the part list." }));
  buttons();
}
function buttons() {
  $('save').disabled = $('reset').disabled = !Object.keys(values).length;
}
let timer;
function later() { clearTimeout(timer); timer = setTimeout(draw, 120); }
$('save').onclick = async () => {
  try { await studio.post('save', { values }); fail(); } catch (e) { fail(e); }
};
$('reset').onclick = () => { values = {}; showKnobs.last = null; draw(); point(); };

/* Notes: stored in the unit's own coordinates, +x forward and +y right */
function turned(x, y, deg) {
  const a = deg * Math.PI / 180;
  return [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)];
}
function unitPoint(e) {
  const img = $('close-now').firstElementChild, box = img.getBoundingClientRect();
  const s = img.naturalWidth / box.width;
  return turned(((e.clientX - box.left) * s - place.x) / place.k,
                ((e.clientY - box.top) * s - place.y) / place.k, -place.heading).map(v => +v.toFixed(1));
}
/* A click marks a spot, a drag draws. */
let pen = null;
$('close-now').onpointerdown = e => {
  if (!place || flipped || e.button) return;
  e.preventDefault();
  $('close-now').setPointerCapture(e.pointerId);
  pen = { x: e.clientX, y: e.clientY, line: [unitPoint(e)], moved: false };
};
$('close-now').onpointermove = e => {
  if (!pen) return;
  if (!pen.moved && Math.hypot(e.clientX - pen.x, e.clientY - pen.y) < 5) return;
  if (!pen.moved) { pen.moved = true; strokes.push(pen.line); }
  pen.line.push(unitPoint(e));
  showPins();
};
$('close-now').onpointerup = () => {
  if (!pen) return;
  const { moved, line } = pen;
  pen = null;
  setSpot(moved ? spot : { x: line[0][0], y: line[0][1] });
  studio.write();
};
$('close-now').onpointercancel = () => { pen = null; };
function setSpot(s) {
  spot = s;
  $('unpin').hidden = !s && !strokes.length;
  showPins();
  point();
}
function showPins() {
  for (const p of $('close-now').querySelectorAll('.pin, .ink')) p.remove();
  const img = $('close-now').firstElementChild;
  if (!place || flipped || !img.naturalWidth) return;
  const pin = (n, label) => {
    const [x, y] = turned(n.x, n.y, place.heading);
    const p = el('span', { className: 'pin', textContent: label });
    p.style.left = (x * place.k + place.x) / img.naturalWidth * 100 + '%';
    p.style.top = (y * place.k + place.y) / img.naturalHeight * 100 + '%';
    $('close-now').append(p);
  };
  const open = studio.talk().notes.filter(n => !n.done && n.attach?.module === 'graphics' && n.attach.data?.key === $('key').value)
    .map(n => ({ id: n.id, ...n.attach.data }));
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.setAttribute('class', 'ink');
  svg.setAttribute('viewBox', `0 0 ${img.naturalWidth} ${img.naturalHeight}`);
  for (const line of [...open.flatMap(n => n.strokes || []), ...strokes]) {
    const path = document.createElementNS('http://www.w3.org/2000/svg', 'polyline');
    path.setAttribute('points', line.map(([x, y]) => {
      const [a, b] = turned(x, y, place.heading);
      return `${a * place.k + place.x},${b * place.k + place.y}`;
    }).join(' '));
    svg.append(path);
  }
  $('close-now').append(svg);
  for (const n of open) {
    if (n.x !== undefined) pin(n, n.id);
    else if (n.strokes && n.strokes.length) pin({ x: n.strokes[0][0][0], y: n.strokes[0][0][1] }, n.id);
  }
  if (spot) pin(spot, '+');
}
$('close-now').firstElementChild.onload = showPins;
/* Controls */
async function open(key, seen = {}) {
  if (key) $('key').value = key;
  values = { ...seen.values }; strokes = seen.strokes || []; showKnobs.last = null; place = null;
  spot = seen.x === undefined ? null : { x: seen.x, y: seen.y };
  if (seen.team) $('team').value = seen.team;
  for (const s in shots) { delete shots[s]; delete drawn[s]; }
  $('unpin').hidden = !spot && !strokes.length;
  buttons();
  draw();
}
$('unpin').onclick = () => { strokes = []; setSpot(null); };
/* What the owner points at goes with the next message. The server finds the
   lines of code under it and draws a picture for the agent. */
let pointing = 0;
const point = studio.guard(async () => {
  const mine = ++pointing;
  if (!spot && !strokes.length && !Object.keys(values).length) return studio.attach(null);
  await new Promise(r => setTimeout(r, 400));   // the owner may go on drawing
  if (mine !== pointing) return;
  const data = { key: $('key').value, team: $('team').value, strokes, values: { ...values }, ...(spot || {}) };
  const out = await studio.post('mark', data);
  if (mine === pointing) studio.attach({ ...out, data });
});
$('key').onchange = () => { open(); studio.attach(null); };
for (const id of ['team', 'damage', 'ground', 'view', 'ref', 'motion']) $(id).onchange = draw;
$('heading').oninput = () => { $('degrees').textContent = $('heading').value + '°'; later(); };
$('side').onchange = () => {
  for (const p of root.querySelectorAll('.pair')) p.classList.toggle('single', !$('side').checked);
};
const typing = e => /^(TEXTAREA|SELECT|INPUT)$/.test(e.target.tagName) && e.target.type !== 'range';
const keys = new AbortController(), signal = keys.signal;
addEventListener('keydown', e => { if (e.key === 'b' && root.offsetParent && !typing(e) && !e.repeat) { flipped = true; show(); } }, { signal });
addEventListener('keyup', e => { if (e.key === 'b' && flipped) { flipped = false; show(); } }, { signal });
addEventListener('blur', () => { if (flipped) { flipped = false; show(); } }, { signal });

async function watch() {
  if (closed) return;
  if (root.offsetParent) try {
    const v = await studio.get('version');
    if (version !== null && v !== version) { for (const s in drawn) delete drawn[s]; draw(); }
    version = v;
  } catch { /* the studio says it when it is not running */ }
  setTimeout(watch, 1500);
}
const s = await studio.get('setup');
for (const [name, pool] of Object.entries(s.pools))
  $('key').append(el('optgroup', { label: name }, ...Object.entries(pool).map(
    ([k, title]) => el('option', { value: k, textContent: title }))));
$('damage').append(...s.damage.map((d, i) => el('option', { value: i, textContent: d })));
$('ground').append(...s.grounds.map(g => el('option', { value: g, textContent: g.replace('terrain_', '').replace('_', ' ') })));
$('ref').append(el('option', { value: 'HEAD', textContent: 'before this work' }),
  ...s.commits.map(([h, text]) => el('option', { value: h, textContent: `${h} ${text}` })));
open(s.start);
watch();
return {
  show: data => open(data.key, data),
  talk: showPins,
  close() { closed = true; keys.abort(); },
};
}

/* Screens */
const SCREENS = `<header>
  <label>Screen <select data-id="screen"></select></label>
  <label>Look at <select data-id="panel"></select></label>
  <label>Now <select data-id="now"></select></label>
  <label>Before <select data-id="before"></select></label>
  <label><input data-id="both" type="checkbox" checked> show before</label>
  <button data-id="clear" hidden>Clear marks</button>
  <span data-id="status" class="hint" role="status"></span>
</header>
<div class="two">
  <figure><figcaption>Now. Click a panel or draw on it, then write to the agent</figcaption>
    <div class="screen" data-id="shot-now"><img alt=""></div></figure>
  <figure data-id="old"><figcaption>Before</figcaption>
    <div class="screen" data-id="shot-before"><img alt=""></div></figure>
</div>
<p class="hint">Hold B to flip "now" to "before" in place. The pictures come from the real game and follow the files as they change.</p>
<pre data-id="errors" class="errors" hidden></pre>
`;
const PANEL_ZOOM = 3;           // a panel is enlarged up to this many times
const ROOM = .01;               // of the picture, around a panel

async function screens(root, studio) {
const { el, fail } = studio;
root.insertAdjacentHTML('beforeend', SCREENS);
const $ = id => root.querySelector(`[data-id="${id}"]`);
const shots = {};               // now, before -> { picture, panels, ... }
let spots = [], strokes = [], stamp = null, turn = 0, flipped = false, closed = false, wanted = '';

const draw = studio.guard(async () => {
  const mine = ++turn, key = $('screen').value;
  $('status').textContent = 'The game is starting…';
  const began = Date.now(), errors = [];
  const take = async side => {
    $(`shot-${side}`).classList.add('busy');
    try {
      const shot = await studio.get('screen', { key, version: $(side).value });
      if (mine !== turn) return;
      shots[side] = shot;
      if (side === 'now') choices();
      show();
    } catch (e) {
      if (mine !== turn) return;
      errors.push(side === 'now' ? e.message : `Before: ${e.message}`);
      if (side === 'before') { shots.before = null; show(); }
    }
    $(`shot-${side}`).classList.remove('busy');
  };
  await Promise.all([take('now'), take('before')]);
  if (mine !== turn) return;
  fail(errors.join('\n'));
  const broken = shots.now?.errors || [];
  $('errors').hidden = !broken.length;
  $('errors').textContent = broken.join('\n');
  let words = `Taken in ${Math.round((Date.now() - began) / 1000)} s`;
  if (errors.length) words = 'Showing the last good picture';
  else {
    const box = await studio.get('difference', { key, before: $('before').value, now: $('now').value });
    if (mine !== turn) return;
    if (!box) words = 'No difference to before on this screen';
  }
  $('status').textContent = words;
});

/* The part of the picture that is shown: [x, y, width, height], 0-1 */
function part() {
  const name = $('panel').value;
  const found = name && [shots.now, shots.before].map(s => s?.panels.find(p => p.type === name)).filter(Boolean);
  if (!found || !found.length) return [0, 0, 1, 1];
  const x = Math.max(0, Math.min(...found.map(p => p.x)) - ROOM), y = Math.max(0, Math.min(...found.map(p => p.y)) - ROOM);
  return [x, y, Math.min(1, Math.max(...found.map(p => p.x + p.w)) + ROOM) - x,
          Math.min(1, Math.max(...found.map(p => p.y + p.h)) + ROOM) - y];
}
function show() {
  const [x, y, w, h] = part();
  for (const side of ['now', 'before']) {
    const box = $(`shot-${side}`), img = box.firstElementChild;
    const shot = shots[flipped && side === 'now' ? 'before' : side];
    img.hidden = !shot;
    if (!shot) continue;
    const src = studio.url('picture', { name: shot.picture });
    if (img.getAttribute('src') !== src) img.src = src;
    const size = () => {
      box.style.aspectRatio = `${w * img.naturalWidth} / ${h * img.naturalHeight}`;
      box.style.maxWidth = w < 1 ? `${w * img.naturalWidth * PANEL_ZOOM}px` : '';
      box.classList.toggle('large', w < 1 && box.clientWidth > w * img.naturalWidth);
    };
    img.onload = size;
    if (img.naturalWidth) size();
    Object.assign(img.style, { width: `${100 / w}%`, left: `${-x / w * 100}%`, top: `${-y / h * 100}%` });
  }
  root.querySelector('.two').classList.toggle('beside', w * 1.9 < 1 && w / h < 4);
  $('old').hidden = !$('both').checked;
  showMarks();
}
function choices() {
  const had = wanted || $('panel').value;
  $('panel').replaceChildren(el('option', { value: '', textContent: 'the whole screen' }),
    ...shots.now.choices.map(c => el('option', { value: c, textContent: c.replace(/([a-z])([A-Z])/g, '$1 $2') })));
  $('panel').value = shots.now.choices.includes(had) ? had : '';
  wanted = '';
}

/* Pointing: the panel under the mouse, a click for a spot, a drag to draw */
const now = $('shot-now');
function place(e) {
  const box = now.getBoundingClientRect(), [x, y, w, h] = part();
  return [x + (e.clientX - box.left) / box.width * w, y + (e.clientY - box.top) / box.height * h].map(v => +v.toFixed(4));
}
function under([x, y]) {
  return shots.now?.panels.filter(p => p.w * p.h < .95 && x >= p.x && x <= p.x + p.w && y >= p.y && y <= p.y + p.h)
    .sort((a, b) => a.w * a.h - b.w * b.h)[0];
}
function put(node, x, y, w, h) {
  const [px, py, pw, ph] = part();
  node.style.left = (x - px) / pw * 100 + '%';
  node.style.top = (y - py) / ph * 100 + '%';
  if (w) { node.style.width = w / pw * 100 + '%'; node.style.height = h / ph * 100 + '%'; }
  now.append(node);
}
let pen = null;
now.onpointerdown = e => {
  if (e.button || flipped || !shots.now) return;
  e.preventDefault();
  now.setPointerCapture(e.pointerId);
  pen = { x: e.clientX, y: e.clientY, line: [place(e)], moved: false };
};
now.onpointermove = e => {
  now.querySelector('.over')?.remove();
  if (pen) {
    if (!pen.moved && Math.hypot(e.clientX - pen.x, e.clientY - pen.y) < 5) return;
    if (!pen.moved) { pen.moved = true; strokes.push(pen.line); }
    pen.line.push(place(e));
    return showMarks();
  }
  const p = !flipped && under(place(e));
  if (p) put(el('span', { className: 'over', title: `${p.type}, ${p.file}` },
    el('em', { textContent: p.type + (p.text ? ` "${p.text}"` : '') })), p.x, p.y, p.w, p.h);
};
now.onpointerleave = () => now.querySelector('.over')?.remove();
now.onpointerup = () => {
  if (!pen) return;
  if (!pen.moved) spots.push(pen.line[0]);
  pen = null;
  showMarks();
  point();
  studio.write();
};
now.onpointercancel = () => { pen = null; };
function showMarks() {
  for (const m of now.querySelectorAll('.pin, .ink, .over')) m.remove();
  $('clear').hidden = !spots.length && !strokes.length;
  if (flipped || !shots.now) return;
  const notes = studio.talk().notes.filter(n => !n.done && n.attach?.module === 'graphics' && n.attach.data?.screen === $('screen').value);
  const [x, y, w, h] = part();
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.setAttribute('class', 'ink');
  svg.setAttribute('viewBox', '0 0 1 1');
  svg.setAttribute('preserveAspectRatio', 'none');
  for (const line of [...notes.flatMap(n => n.attach.data.strokes || []), ...strokes]) {
    const path = document.createElementNS('http://www.w3.org/2000/svg', 'polyline');
    path.setAttribute('points', line.map(([a, b]) => `${(a - x) / w},${(b - y) / h}`).join(' '));
    path.setAttribute('vector-effect', 'non-scaling-stroke');
    svg.append(path);
  }
  now.append(svg);
  for (const n of notes) for (const s of n.attach.data.spots || []) put(el('span', { className: 'pin', textContent: n.id }), ...s);
  spots.forEach((s, i) => put(el('span', { className: 'pin', textContent: spots.length > 1 ? i + 1 : '+' }), ...s));
}
let pointing = 0;
const point = studio.guard(async () => {
  const mine = ++pointing;
  if (!spots.length && !strokes.length) return studio.attach(null);
  await new Promise(r => setTimeout(r, 400));   // the owner may go on drawing
  if (mine !== pointing) return;
  const data = { screen: $('screen').value, panel: $('panel').value, now: $('now').value, before: $('before').value, spots, strokes };
  const out = await studio.post('mark_screen', data);
  if (mine === pointing) studio.attach({ ...out, data });
});
function clear() { spots = []; strokes = []; showMarks(); point(); }

/* Controls */
function versions(drafts) {
  const sig = drafts.join('\n');
  if (sig === versions.last) return;
  versions.last = sig;
  const options = () => drafts.length ? [el('optgroup', { label: 'Drafts' }, ...drafts.map(
    d => el('option', { value: `draft:${d}`, textContent: `draft ${d}` })))] : [];
  const had = [$('now').value, $('before').value || 'HEAD'];
  $('now').replaceChildren(el('option', { value: '', textContent: 'the game as it is' }), ...options());
  $('before').replaceChildren(el('option', { value: 'HEAD', textContent: 'before this work' }),
    el('option', { value: '', textContent: 'the game as it is' }), ...options(),
    el('optgroup', { label: 'Commits' }, ...known.commits.map(([h, t]) => el('option', { value: h, textContent: `${h} ${t}` }))));
  [$('now').value, $('before').value] = had;
  if ($('now').selectedIndex < 0) $('now').value = '';
  if ($('before').selectedIndex < 0) $('before').value = 'HEAD';
}
function choose(select, value) {
  // An agent may name a commit that is not on the list.
  if (![...select.options].some(o => o.value === value)) select.append(el('option', { value, textContent: value }));
  select.value = value;
}
async function open(data) {
  versions((await studio.get('screen_stamp')).drafts);
  if (data.screen !== $('screen').value) shots.now = shots.before = null;
  $('screen').value = data.screen;
  if ($('screen').selectedIndex < 0) throw new Error(`There is no screen "${data.screen}".`);
  choose($('now'), data.now || '');
  choose($('before'), data.before ?? 'HEAD');
  wanted = data.panel || '';
  if (!wanted) $('panel').value = '';
  spots = data.spots || []; strokes = data.strokes || []; stamp = null;
  show();
  draw();
}
$('screen').onchange = () => { shots.now = shots.before = null; clear(); show(); draw(); };
$('panel').onchange = show;
$('both').onchange = show;
$('now').onchange = $('before').onchange = () => { stamp = null; draw(); };
$('clear').onclick = clear;
const typing = e => /^(TEXTAREA|SELECT|INPUT)$/.test(e.target.tagName) && e.target.type !== 'checkbox';
const keys = new AbortController(), signal = keys.signal;
const flip = to => { if (flipped !== to) { flipped = to; show(); } };
addEventListener('keydown', e => { if (e.key === 'b' && root.offsetParent && !typing(e) && !e.repeat) flip(true); }, { signal });
addEventListener('keyup', e => { if (e.key === 'b') flip(false); }, { signal });
addEventListener('blur', () => flip(false), { signal });

/* An agent saves several files in a row: draw when they stay the same. */
let last = null;
async function watch() {
  if (closed) return;
  if (root.offsetParent) try {
    const asked = $('now').value;
    const v = await studio.get('screen_stamp', { version: asked });
    if (asked === $('now').value) {
      versions(v.drafts);
      if (stamp === null) stamp = v.stamp;
      else if (v.stamp !== stamp && v.stamp === last) { stamp = v.stamp; draw(); }
      last = v.stamp;
    }
  } catch { /* a draft was removed, or the studio is not running */ }
  setTimeout(watch, 2000);
}
const known = await studio.get('screen_list');
for (const group of new Set(known.screens.map(s => s.group)))
  $('screen').append(el('optgroup', { label: group }, ...known.screens.filter(s => s.group === group)
    .map(s => el('option', { value: s.key, textContent: s.title }))));
versions((await studio.get('screen_stamp')).drafts);
draw();
watch();
return {
  show: open,
  talk: showMarks,
  close() { closed = true; keys.abort(); },
};
}
