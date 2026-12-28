/* Sounds: hear every effect now, before and with other numbers.
   show({ sound, changes }) opens a sound with numbers to try. */
const PAGE = `
  <h1>Sounds</h1>
  <div class="columns">
    <div data-id="list" class="list"></div>
    <div data-id="one">
      <h2 data-id="name"></h2>
      <p class="hint" data-id="used"></p>
      <div class="row" data-id="play"></div>
      <img data-id="picture" alt="Waveform and spectrum">
      <pre data-id="text"></pre>
      <div data-id="numbers" class="numbers"></div>
      <div class="row"><button data-id="try" class="main">Try these numbers</button>
        <button data-id="save">Save to the game</button><button data-id="reset">Reset</button></div>
    </div>
  </div>`;
/* What can be moved, from, to, step. Others are written in the file. */
const RANGES = { duration: [.03, 3, .01], tone_from_hz: [20, 4000, 5], tone_to_hz: [20, 4000, 5], tone_level: [0, 1, .01],
  vibrato_hz: [0, 40, .5], vibrato_depth: [0, .5, .01], noise_level: [0, 1, .01], noise_from: [.001, 1, .01], noise_to: [.001, 1, .01],
  crackle: [0, .2, .001], attack: [0, .5, .001], decay: [0, 8, .1], pulses: [1, 8, 1], volume_db: [-40, 0, .5], pitch_jitter: [0, .5, .01] };
const TITLES = { before: 'Before this work', now: 'Now', tried: 'With these numbers' };

export default async function open(root, studio) {
  const { el, guard } = studio;
  root.insertAdjacentHTML('beforeend', PAGE);
  const $ = id => root.querySelector(`[data-id="${id}"]`);
  let all = (await studio.get('setup')).sounds, name = all[0].name, changes = {}, player = null;
  const sound = () => all.find(s => s.name === name);

  function list() {
    $('list').replaceChildren(...all.map(s => {
      const b = el('button', { title: s.odd.join('; ') || 'Nothing odd', onclick: guard(() => choose(s.name)) },
        el('span', { textContent: s.name.replaceAll('_', ' ') }), el('span', { className: 'hint', textContent: `${s.loud.toFixed(0)} dB(A)${s.odd.length ? ' !' : ''}` }));
      b.setAttribute('aria-pressed', s.name === name);
      return b;
    }));
  }
  function numbers() {
    $('numbers').replaceChildren(...Object.entries(RANGES).filter(([k]) => k in sound().numbers).map(([k, [min, max, step]]) => {
      const value = changes[k] ?? sound().numbers[k];
      const shown = el('output', { textContent: +value.toFixed(3) });
      const slider = el('input', { type: 'range', min: Math.min(min, value), max: Math.max(max, value), step });
      slider.value = value;
      slider.oninput = () => { changes[k] = +slider.value; shown.textContent = slider.value; };
      return el('label', {}, el('span', { textContent: k.replaceAll('_', ' ') }), slider, shown);
    }));
  }
  async function hear(start = '') {
    const mine = name, out = await studio.post('hear', { name, changes });
    if (mine !== name) return;
    $('text').textContent = out.text;
    $('picture').src = 'data:image/png;base64,' + out.picture;
    const play = kind => {
      player?.pause();
      player = new Audio('data:audio/wav;base64,' + out.wav[kind]);
      return player.play();
    };
    $('play').replaceChildren(...Object.keys(out.wav).map(kind => el('button', { textContent: `▶ ${TITLES[kind]}`, onclick: guard(() => play(kind)) })));
    studio.attach({ text: `the sound ${name}` + (Object.keys(changes).length ? ` with ${Object.entries(changes).map(([k, v]) => `${k}=${v}`).join(', ')} (tried, not saved)` : ''), data: { sound: name, changes: { ...changes } } });
    if (start && out.wav[start]) await play(start).catch(() => {});   // a browser may want a click first
  }
  async function choose(which, tried = {}) {
    name = which; changes = { ...tried };
    list(); numbers();
    $('name').textContent = name.replaceAll('_', ' ');
    $('used').textContent = `Played from: ${sound().used.join(', ') || 'nowhere'}. ${sound().odd.join('; ')}`;
    await hear(Object.keys(tried).length ? 'tried' : '');
  }
  $('try').onclick = guard(() => hear('tried'));
  $('reset').onclick = guard(() => choose(name));
  $('save').onclick = guard(async () => {
    if (!Object.keys(changes).length) throw new Error('Move a slider first.');
    all = (await studio.post('save', { name, changes })).sounds;
    await choose(name);
  });
  await choose(name);
  studio.attach(null);
  return { show: what => choose(what.sound, what.changes || {}), close: () => player?.pause() };
}
