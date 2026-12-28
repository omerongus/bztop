/* Balance: who beats whom, and fights to try and watch.
   show({ a, b, changes, replay, title }) loads a fight. With replay (the name of
   a recorded fight) it plays that; without, it runs the fight. */
const PAGE = `
  <header><h1>Balance</h1>
    <label>Table <select data-id="run"></select></label>
    <label>Compare with <select data-id="old"></select></label></header>
  <div>
    <h2 data-id="table-title">Who wins at equal scrap</h2>
    <div class="scroll" data-id="table"></div>
    <div class="scale" data-id="scale"><span>column wins</span><i></i><span>row wins</span></div>
    <p class="hint">+1.00: the row wins without a scratch. 0: an even fight.
      ~ marks what may be only chance. Click a number to load that fight.</p>
  </div>
  <div>
    <h2>Try a fight</h2>
    <div class="armies">
      <div class="side a"><input data-id="a" aria-label="Army a"></div>
      <div class="side b"><input data-id="b" aria-label="Army b"></div>
    </div>
    <p class="hint">A name alone fights at equal scrap. Also: 3 heavy_tank + 2 scout.
      Changed numbers are only tried, never saved to the game.</p>
    <button data-id="fight">Fight</button>
    <button data-id="reset">Reset numbers</button>
    <p data-id="result" aria-live="polite"></p>
    <canvas data-id="field" width="1200" height="680" hidden
      aria-label="Replay of the first round, seen from above"></canvas>
    <div class="play" data-id="play" hidden>
      <button data-id="pause">Pause</button>
      <input data-id="time" type="range" min="0" value="0" aria-label="Moment of the fight">
      <span data-id="clock"></span>
    </div>
    <div class="armies tried"><div data-id="numbers-a"></div><div data-id="numbers-b"></div></div>
  </div>
`;

export default async function open(root, studio) {
const { el } = studio;
root.insertAdjacentHTML('beforeend', PAGE);
const $ = id => root.querySelector(`[data-id="${id}"]`);
let run = null, old = null, changes = {}, closed = false;
const setup = await studio.get('setup');
const COLORS = { a: [47, 111, 196], b: [178, 92, 16], even: [58, 66, 63] };
const FIELDS = [['scrap_value', 'Scrap'], ['max_health', 'Health'], ['max_speed', 'Speed'],
                ['front_damage', 'Hit on the front ×'], ['rear_damage', 'Hit on the rear ×']];
const WEAPON_FIELDS = [['damage', 'damage'], ['fire_interval', 'seconds per shot'],
                       ['projectile_range', 'range'], ['armor_multiplier', 'against armour ×']];

const signed = v => (v < 0 ? '−' : '+') + Math.abs(v).toFixed(2);
const title = k => setup.units[k] ? setup.units[k].display_name : k;
const armyText = army => Object.entries(army).map(([k, n]) => `${n} ${k}`).join(' + ');

/* The table */
function colour(v) {
  const pole = v > 0 ? COLORS.a : COLORS.b, t = Math.min(1, Math.abs(v));
  return `rgb(${COLORS.even.map((c, i) => Math.round(c + (pole[i] - c) * t))})`;
}
$('scale').querySelector('i').style.background =
  `linear-gradient(90deg, ${colour(-1)}, ${colour(0)}, ${colour(1)})`;
function cells(r) {
  const out = {};
  for (const c of r ? r.pairs : []) {
    out[c.a + ' ' + c.b] = c;
    out[c.b + ' ' + c.a] = { ...c, score: -c.score };
  }
  return out;
}
function showTable() {
  if (!run) {
    $('table').replaceChildren(el('p', { className: 'hint',
      textContent: 'No table yet. An agent makes one with: balance.py matrix' }));
    return;
  }
  const now = cells(run), before = cells(old), keys = run.order;
  const faction = k => Object.keys(setup.factions).find(f => setup.factions[f].units.includes(k));
  const edge = i => i && faction(keys[i]) !== faction(keys[i - 1]) ? 'edge' : '';
  $('table-title').textContent = old ? 'Change of the score since the other table' : 'Who wins at equal scrap';
  $('scale').hidden = !!old;
  $('table').replaceChildren(el('table', { className: 'matrix' },
    el('thead', {}, el('tr', {}, el('th'), ...keys.map((k, i) => el('th', { textContent: title(k), scope: 'col', className: edge(i) })))),
    el('tbody', {}, ...keys.map((r, i) => el('tr', { className: edge(i) },
      el('th', { textContent: title(r), scope: 'row' }),
      ...keys.map((c, j) => {
        const cell = now[r + ' ' + c], was = before[r + ' ' + c];
        if (!cell || (old && !was)) return el('td', { className: edge(j) });
        const value = old ? cell.score - was.score : cell.score;
        const noise = 2 * Math.hypot(cell.error || 0, old ? was.error || 0 : 0);
        const b = el('button', { textContent: (Math.abs(value) <= noise ? '~' : '') + signed(value),
          title: `${title(r)} against ${title(c)}: ${old ? signed(was.score) + ' → ' : ''}${signed(cell.score)}`
            + (cell.error === null ? '' : ` ± ${cell.error.toFixed(2)}`) });
        b.style.background = colour(value);
        b.onclick = () => {
          for (const x of root.querySelectorAll('.picked')) x.classList.remove('picked');
          b.classList.add('picked');
          load(r, c); setAbout();
          $('fight').click();
        };
        return el('td', { className: edge(j) }, b);
      }))))));
}
const choose = studio.guard(async () => {
  run = $('run').value ? await studio.get('table', { name: $('run').value }) : null;
  old = $('old').value ? await studio.get('table', { name: $('old').value }) : null;
  showTable();
});
$('run').onchange = $('old').onchange = choose;
function listRuns(runs) {
  const sig = runs.join();
  if (sig === listRuns.last) return;
  const first = listRuns.last === undefined;
  listRuns.last = sig;
  const run0 = $('run').value, old0 = $('old').value;
  const options = () => runs.map(r => el('option', { value: r, textContent: r }));
  $('run').replaceChildren(...options());
  $('old').replaceChildren(el('option', { value: '', textContent: 'nothing' }), ...options());
  if (!first) { $('run').value = run0 || runs[0]; $('old').value = old0; }
  choose();
}

/* A fight */
function load(a, b, tried = {}) {
  $('a').value = a; $('b').value = b; changes = { ...tried };
  showNumbers();
}
const names = text => [...new Set(text.split('+').map(p => p.trim().replace(/^\d+\s*/, '')))].filter(k => setup.units[k]);
function setAbout() {
  const tried = Object.entries(changes).map(([k, v]) => `${k}=${v}`).join(' ');
  studio.attach({ text: `the fight ${$('a').value} against ${$('b').value}` + (tried ? `, trying ${tried}` : ''),
                  data: { a: $('a').value, b: $('b').value, changes: { ...changes } } });
}
function showNumbers() {
  const seen = new Set();
  for (const side of ['a', 'b']) {
    $('numbers-' + side).replaceChildren(...names($(side).value).map(key => {
      const unit = setup.units[key];
      const rows = FIELDS.map(([f, label]) => [`${key}.${f}`, label, unit[f]]);
      for (const w of unit.weapons)
        rows.push(...WEAPON_FIELDS.map(([f, label]) => [`${w.key}.${f}`, `${w.display_name}: ${label}`, w[f]]));
      return el('table', { className: 'numbers' }, el('caption', { className: 'hint', textContent: unit.display_name }),
        ...rows.filter(([name]) => !seen.has(name) && seen.add(name)).map(([name, label, value]) => {
          const input = el('input', { type: 'number', step: 'any', value: changes[name] ?? value });
          input.setAttribute('aria-label', `${unit.display_name}, ${label}`);
          const row = el('tr', { className: name in changes ? 'moved' : '' },
            el('td', { textContent: label }), el('td', {}, input));
          input.onchange = () => {
            const v = parseFloat(input.value);
            if (isNaN(v) || v === value) { delete changes[name]; input.value = value; } else changes[name] = v;
            row.className = name in changes ? 'moved' : '';
            row.firstChild.title = name in changes ? `In the game: ${value}` : '';
            setAbout();
          };
          return row;
        }));
    }));
  }
}
$('a').onchange = $('b').onchange = () => {
  changes = {};
  showNumbers(); setAbout();
};
$('reset').onclick = () => { changes = {}; showNumbers(); setAbout(); };
let turn = 0;
$('fight').onclick = studio.guard(async () => {
  const mine = ++turn;
  $('result').textContent = 'Fighting…';
  $('fight').disabled = true;
  try {
    const out = await studio.post('fight', { a: $('a').value, b: $('b').value, changes });
    if (mine !== turn) return;
    $('result').textContent = sentence(out.army_a, out.army_b, out.result, out);
    play(out.film);
  } catch (e) { if (mine === turn) $('result').textContent = ''; throw e; }
  finally { if (mine === turn) $('fight').disabled = false; }
});
function sentence(a, b, r, scrap) {
  const even = Math.abs(r.score) < .1;
  return `${armyText(a)} (${scrap.scrap_a} scrap) against ${armyText(b)} (${scrap.scrap_b} scrap): `
    + (even ? 'about even' : `the ${r.score > 0 ? 'blue' : 'orange'} side wins`)
    + `, score ${signed(r.score)}. Blue won ${r.won_a} of ${r.rounds} rounds. Left on average: `
    + `${r.alive_a.toFixed(1)} blue, ${r.alive_b.toFixed(1)} orange, after ${r.seconds.toFixed(0)} s.`;
}

/* The replay: the first round, seen from above */
let film = null, frame = 0, playing = false, last = 0;
function play(f) {
  film = f; frame = 0; playing = true; last = 0;
  $('field').hidden = $('play').hidden = false;
  $('time').max = f.frames.length - 1;
  $('pause').textContent = 'Pause';
  let xs = [], ys = [];
  for (const m of f.frames) for (const u of m.u) if (u) { xs.push(u[0]); ys.push(u[1]); }
  const span = (v, size) => {
    let lo = Infinity, hi = -Infinity;
    for (const x of v) { lo = Math.min(lo, x); hi = Math.max(hi, x); }
    return [(lo + hi) / 2, size / (hi - lo + 120)];
  };
  const [cx, kx] = span(xs, $('field').width), [cy, ky] = span(ys, $('field').height);
  f.view = { cx, cy, k: Math.min(kx, ky, 1.6) };
  draw();
}
function draw() {
  const c = $('field').getContext('2d'), { width: w, height: h } = $('field');
  const m = film.frames[Math.floor(frame)], v = film.view;
  c.setTransform(1, 0, 0, 1, 0, 0);
  c.clearRect(0, 0, w, h);
  c.setTransform(v.k, 0, 0, v.k, w / 2 - v.cx * v.k, h / 2 - v.cy * v.k);
  c.fillStyle = '#fff';
  for (const [x, y] of m.p) c.fillRect(x - 3, y - 3, 6, 6);
  m.u.forEach((u, i) => {
    const [side, name, radius] = film.roster[i];
    if (!u) return;
    const [x, y, hull, turret, health] = u;
    c.fillStyle = c.strokeStyle = side ? '#f0953c' : '#5a9cf0';
    c.lineWidth = 3;
    c.globalAlpha = .35; c.beginPath(); c.arc(x, y, radius, 0, 7); c.fill();
    c.globalAlpha = 1;
    c.beginPath(); c.arc(x, y, radius, -Math.PI / 2, -Math.PI / 2 + health * 2 * Math.PI); c.stroke();
    c.beginPath(); c.moveTo(x, y);
    c.lineTo(x + Math.cos(turret) * radius * 1.5, y + Math.sin(turret) * radius * 1.5); c.stroke();
    c.font = '15px system-ui'; c.textAlign = 'center'; c.fillStyle = '#e4ebe8';
    c.fillText(name.split(' ').map(s => s[0]).join('') + name.split(' ').at(-1)[1], x, y + 5);
  });
  $('time').value = frame;
  $('clock').textContent = (frame / film.fps).toFixed(1) + ' s';
}
function step(t) {
  if (film && playing) {
    if (last) frame += (t - last) / 1000 * film.fps;
    if (frame >= film.frames.length - 1) { frame = film.frames.length - 1; playing = false; $('pause').textContent = 'Play again'; }
    draw();
  }
  last = playing ? t : 0;
  if (!closed) requestAnimationFrame(step);
}
requestAnimationFrame(step);
$('pause').onclick = () => {
  if (!playing && frame >= film.frames.length - 1) frame = 0;
  playing = !playing;
  $('pause').textContent = playing ? 'Pause' : 'Play';
};
$('time').oninput = () => { playing = false; $('pause').textContent = 'Play'; frame = +$('time').value; draw(); };


const [f, g] = Object.values(setup.factions);
load(f.units[1] || f.units[0], (g || f).units[0]);
listRuns(setup.runs);
$('run').onpointerdown = $('old').onpointerdown = studio.guard(async () => listRuns(await studio.get('runs')));
return {
  async show(data) {
    load(data.a, data.b, data.changes || {});
    if (!data.replay) return $('fight').click();
    play(await studio.get('replay', { name: data.replay }));
    $('result').textContent = 'Replay: ' + (data.title || `${data.a} against ${data.b}`);
    $('field').scrollIntoView({ block: 'center' });
  },
  close() { closed = true; },
};
}
