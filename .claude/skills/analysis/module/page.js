/* Matches: how whole matches go. show({ run, match }) opens a run and marks a
   match. */
const PAGE = `
  <header><h1>Matches</h1>
    <label>Run <select data-id="run"></select></label>
    <label>Compare with <select data-id="old"></select></label></header>
  <p class="hint">Whole matches, computer against computer. They show pace and
    fairness, not whether it is fun.</p>
  <div class="row"><label>Map <select data-id="map"></select></label>
    <label>Matches on each <input data-id="seeds" type="number" min="1" max="30" value="8"></label>
    <button data-id="play">Play them now</button><span data-id="busy" aria-live="polite"></span></div>
  <div data-id="matches" class="matches"></div>
  <pre data-id="text"></pre>`;
const W = 220, H = 70;

export default async function open(root, studio) {
  const { el, guard } = studio;
  root.insertAdjacentHTML('beforeend', PAGE);
  const $ = id => root.querySelector(`[data-id="${id}"]`);
  let marked = 0;

  function fill(setup, name = setup.runs[0]) {
    $('run').replaceChildren(...setup.runs.map(r => el('option', { textContent: r })));
    $('old').replaceChildren(el('option', { value: '', textContent: 'nothing' }), ...setup.runs.map(r => el('option', { textContent: r })));
    if (name) $('run').value = name;
  }
  /* Army value of both sides over time. */
  function chart(m) {
    const top = Math.max(...m.blue, ...m.red, 1), n = Math.max(m.blue.length - 1, 1);
    const line = (values, side) => `<polyline class="${side}" points="${values.map((v, i) => `${(i / n * W).toFixed(1)},${(H - v / top * H).toFixed(1)}`).join(' ')}"/>`;
    return `<svg viewBox="0 -2 ${W} ${H + 4}" role="img" aria-label="Army value of blue and red over time">${line(m.blue, 'blue')}${line(m.red, 'red')}</svg>`;
  }
  async function draw() {
    const name = $('run').value;
    if (!name) { $('text').textContent = 'No runs yet.'; return; }
    const data = await studio.get('run', { name, against: $('old').value });
    $('text').textContent = data.text;
    $('matches').replaceChildren(...data.matches.map((m, i) => {
      const words = `${m.winner ? `${m.winner} wins` : 'no winner'}, ${(m.seconds / 60).toFixed(1)} min${m.stuck ? `, ${m.stuck} stuck` : ''}`;
      const b = el('button', { innerHTML: chart(m), title: 'Point at it: goes with your next message' });
      b.prepend(el('div', { textContent: `${i + 1}. ${m.map}, seed ${m.seed}` }));
      b.append(el('div', { className: 'hint', textContent: words }));
      b.setAttribute('aria-pressed', i + 1 === marked);
      b.onclick = () => {
        marked = i + 1;
        for (const o of $('matches').children) o.setAttribute('aria-pressed', o === b);
        studio.attach({ text: `match ${marked} of the run ${name} (${m.map}, seed ${m.seed}: ${words})`, data: { run: name, match: marked } });
      };
      return b;
    }));
  }
  const setup = await studio.get('setup');
  $('map').append(el('option', { value: '', textContent: 'every map' }), ...Object.entries(setup.maps).map(([k, v]) => el('option', { value: k, textContent: v })));
  fill(setup);
  $('run').onchange = $('old').onchange = guard(async () => { marked = 0; await draw(); });
  $('play').onclick = guard(async () => {
    $('play').disabled = true;
    $('busy').textContent = 'Playing. A match takes about half a minute; several run at once.';
    try {
      const { name } = await studio.post('play', { map: $('map').value, seeds: +$('seeds').value });
      fill(await studio.get('setup'), name);
      await draw();
    } finally { $('play').disabled = false; $('busy').textContent = ''; }
  });
  await draw();
  return { async show(what) {
    fill(await studio.get('setup'), what.run);
    marked = what.match || 0;
    await draw();
  } };
}
