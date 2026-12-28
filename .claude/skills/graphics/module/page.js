/* Art: a unit now and before, sliders, and spots to point at.
   show({ key, values, team, x, y, strokes }) opens a unit; all but key are
   optional. Spots are in the unit's own coordinates, +x forward, +y right. */
const PAGE = `<header><h1>Art</h1>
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

export default async function start(root, studio) {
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
  const open = studio.talk().notes.filter(n => !n.done && n.attach?.module === 'graphics' && n.attach.data.key === $('key').value)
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
$('ref').append(el('option', { value: 'HEAD', textContent: 'last commit' }),
  ...s.commits.map(([h, text]) => el('option', { value: h, textContent: `${h} ${text}` })));
open(s.start);
watch();
return {
  show: data => open(data.key, data),
  talk: showPins,
  close() { closed = true; keys.abort(); },
};
}
