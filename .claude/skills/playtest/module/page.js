/* Playtest: play a situation of the real game, look at it, and point.
   show({ play, second, x, y }) opens an earlier play; all but play are
   optional. show({ situation, options }) fills in the form. */
const LOOK_AGAIN = 3000;        // ms

const PAGE = `
<header><h1>Playtest</h1></header>
<form>
  <label>Situation <select data-id="situation"></select></label>
  <label>Start at <input data-id="from" type="number" min="0" max="1800" step="5"> s</label>
  <label>Clip of <input data-id="seconds" type="number" min="1" step="1"> s</label>
  <label>Camera <select data-id="camera"></select></label>
  <label>Difficulty <select data-id="difficulty"><option value="0">easy<option value="1">normal<option value="2">hard</select></label>
  <label data-id="waves">First wave <input data-id="wave" type="number" min="0" max="50"></label>
  <label><input data-id="fog" type="checkbox"> fog of war</label>
  <div class="armies" data-id="armies">
    <label>Blue army <input data-id="blue" type="text" placeholder="6 light_tank + 2 scout"></label>
    <label>Red army <input data-id="red" type="text" placeholder="10 skitter"></label>
  </div>
  <div class="row"><button class="main">Record a clip</button>
    <button type="button" data-id="hand">Play it yourself</button>
    <span class="hint" data-id="status" role="status">The computer plays both sides. In your own game, F9 marks a moment.</span></div>
</form>
<div class="screen" data-id="screen" hidden>
  <video data-id="video" loop muted playsinline></video><img data-id="still" alt="" hidden><i data-id="pin" hidden></i>
</div>
<div class="row" data-id="controls" hidden>
  <button type="button" data-id="pause">Pause</button>
  <input data-id="seek" type="range" min="0" step="0.0667" aria-label="Moment"><span data-id="clock"></span></div>
<p class="hint" data-id="tip" hidden>Click a spot to point at it, then write to the agent.</p>
<div data-id="report"></div>
<h2>Earlier plays</h2><div data-id="plays" class="plays"></div>`;

export default async function open(root, studio) {
  const { el, guard } = studio;
  root.insertAdjacentHTML('beforeend', PAGE);
  const $ = id => root.querySelector(`[data-id="${id}"]`);
  const setup = await studio.get('setup'), video = $('video');
  let now = null, closed = false, seen = '', waiting = null;

  $('situation').append(...Object.entries(setup.situations).map(([k, s]) => el('option', { value: k, textContent: s.title })));
  $('camera').append(...Object.entries(setup.cameras).map(([k, t]) => el('option', { value: k, textContent: t })));
  $('seconds').max = setup.longest;
  const numbers = ['from', 'seconds', 'wave', 'difficulty'], words = ['camera', 'blue', 'red'];

  function fill(situation, options = {}) {
    const o = { ...setup.defaults, ...options };
    $('situation').value = situation;
    for (const k of [...numbers, ...words]) $(k).value = o[k];
    $('fog').checked = o.fog;
    fits();
  }
  /* Only what the situation uses. */
  function fits() {
    const s = $('situation').value;
    $('waves').hidden = s !== 'endless';
    $('armies').hidden = s === 'menu';
  }
  $('situation').onchange = () => {
    fits();
    if ($('situation').value.startsWith('battle') && !$('blue').value && !$('red').value) {
      $('blue').value = '6 light_tank'; $('red').value = '10 skitter';
    }
  };
  const wanted = () => ({ situation: $('situation').value, options: {
    ...Object.fromEntries(numbers.map(k => [k, +$(k).value])), ...Object.fromEntries(words.map(k => [k, $(k).value])),
    fog: $('fog').checked } });

  root.querySelector('form').onsubmit = guard(async e => {
    e.preventDefault();
    const began = Date.now(), button = e.target.querySelector('.main');
    button.disabled = true;
    const tick = setInterval(() => { $('status').textContent = `Playing, ${Math.round((Date.now() - began) / 1000)} s. A minute of match takes about 20 s, a second of clip about 3 s.`; }, 500);
    try { const p = await studio.post('play', wanted()); $('status').textContent = ''; await load(p); await list(); }
    catch (error) { $('status').textContent = ''; throw error; }
    finally { clearInterval(tick); button.disabled = false; }
  });
  $('hand').onclick = guard(async () => {
    waiting = (await studio.post('window', wanted())).id;
    $('status').textContent = 'The game opens in its own window. F9 marks a moment; close the window when you are done.';
  });

  /* Looking at a play */
  async function load(p, second = 0) {
    now = p;
    studio.attach(null);
    $('pin').hidden = true;
    const clip = !p.by_hand;
    for (const id of ['screen', 'controls', 'tip']) $(id).hidden = !p.moments.length;
    video.hidden = !clip; $('still').hidden = clip; $('pause').hidden = !clip;
    $('seek').step = clip ? 1 / p.fps : 1;
    $('seek').max = (p.moments.length - 1) / p.fps;
    if (clip) {
      if (video.src) URL.revokeObjectURL(video.src);
      const data = await (await fetch(studio.url('file', { id: p.id, name: 'clip.mp4' }))).blob();
      video.src = URL.createObjectURL(data);        // a blob can be searched
      await new Promise(r => { video.onloadeddata = r; video.onerror = () => { studio.fail('This browser cannot show the clip.'); r(); }; });
      video.currentTime = second;
      if (!second) video.play();
    } else if (p.moments.length) still(0);
    report(p);
  }
  const second = () => now.by_hand ? +$('seek').value : video.currentTime;
  function still(i) {
    $('seek').value = i;
    $('still').src = studio.url('file', { id: now.id, name: now.moments[i].file + '.jpg' });
    clock();
  }
  function clock() {
    const m = now.moments[Math.min(now.moments.length - 1, Math.round(second() * now.fps))];
    const t = Math.floor(m.time);
    $('clock').textContent = `match time ${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}`;
    $('pause').textContent = video.paused ? 'Play' : 'Pause';
  }
  video.ontimeupdate = () => { $('seek').value = video.currentTime; clock(); };
  video.onplay = video.onpause = clock;
  $('pause').onclick = () => { if (video.paused) { $('pin').hidden = true; video.play(); } else video.pause(); };
  $('seek').oninput = () => {
    $('pin').hidden = true;
    if (now.by_hand) still(+$('seek').value); else { video.pause(); video.currentTime = +$('seek').value; }
  };
  $('screen').onclick = guard(async e => {
    if (!now.by_hand) video.pause();
    const box = $('screen').getBoundingClientRect();
    await point((e.clientX - box.left) / box.width, (e.clientY - box.top) / box.height);
    studio.write();
  });
  async function point(x, y) {
    const data = { play: now.id, second: +second().toFixed(2), x: +x.toFixed(3), y: +y.toFixed(3) };
    pin(x, y);
    studio.attach({ ...await studio.post('mark', { id: now.id, second: data.second, x, y }), data });
  }
  function pin(x, y) {
    Object.assign($('pin').style, { left: x * 100 + '%', top: y * 100 + '%' });
    $('pin').hidden = false;
  }

  function report(p) {
    const time = t => `${Math.floor(t / 60)}:${String(Math.floor(t % 60)).padStart(2, '0')}`;
    const last = p.samples.at(-1), first = p.samples[0], parts = [];
    if (p.errors.length) parts.push(el('div', { className: 'errors' }, el('strong', { textContent: 'The game reported errors' }),
      el('pre', { textContent: p.errors.join('\n') }),
      el('button', { type: 'button', textContent: 'Send them to the agent', onclick: guard(() => studio.send(
        'Find the cause of these errors.', { text: `the play ${p.id} (${p.title}): ${p.errors.join('; ')}`, data: { play: p.id } })) })));
    if (last) parts.push(el('p', {}, ...['blue', 'red'].flatMap(side => [
      el('span', { className: 'dot ' + side }), `${side}: ${last.sides[side].units} units worth ${last.sides[side].worth} scrap at ${time(last.time)}`
        + (first !== last ? ` (${first.sides[side].worth} at ${time(first.time)}). ` : '. ')])));
    if (p.events.length) parts.push(el('details', {}, el('summary', { textContent: `${p.events.length} events` }),
      el('ol', {}, ...p.events.map(e => el('li', { textContent: `${time(e.time)}  ${e.text}` })))));
    $('report').replaceChildren(el('h2', { textContent: p.title }), ...parts);
  }

  async function list() {
    const { plays, open } = await studio.get('plays');
    const sign = JSON.stringify([plays, open]);
    if (sign === seen) return;
    seen = sign;
    $('plays').replaceChildren(...plays.map(p => el('button', { type: 'button', onclick: guard(async () => load(await studio.get('one', { id: p.id }))) },
      p.title, el('span', { className: 'hint', textContent: ` ${p.id.slice(9, 11)}:${p.id.slice(11, 13)}, ${p.id.slice(6, 8)}.${p.id.slice(4, 6)}.` + (p.options.blue || p.options.red ? ` ${p.options.blue || 'nobody'} against ${p.options.red || 'nobody'}` : '') + (p.errors ? `, ${p.errors} errors` : '') }))));
    if (!plays.length) $('plays').replaceChildren(el('p', { className: 'hint', textContent: 'None yet.' }));
    if (waiting && !open.includes(waiting)) {
      const id = waiting;
      waiting = null;
      $('status').textContent = '';
      await load(await studio.get('one', { id }));
    }
  }
  async function watch() {
    if (closed) return;
    if (root.offsetParent) try { await list(); } catch { /* the next look may work */ }
    setTimeout(watch, LOOK_AGAIN);
  }
  fill(Object.keys(setup.situations)[0], { from: 60 });
  await list();
  setTimeout(watch, LOOK_AGAIN);
  return {
    async show(data) {
      if (!data.play) return fill(data.situation, data.options);
      await load(await studio.get('one', { id: data.play }), data.second || 0);
      if (data.x !== undefined) pin(data.x, data.y);
      $('screen').scrollIntoView({ block: 'center' });
    },
    close() { closed = true; video.pause(); },
  };
}
