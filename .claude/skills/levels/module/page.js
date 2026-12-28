/* Maps: a map from above, measured. show({ map, x, y }) opens a map and marks a
   place on it. */
const PAGE = `
  <header><h1>Maps</h1>
    <label>Map <select data-id="map"></select></label>
    <label><input type="checkbox" data-id="compare"> before this work</label>
    <span data-id="layers"></span></header>
  <p class="hint" data-id="busy" aria-live="polite"></p>
  <div class="pictures">
    <figure data-id="old-figure" hidden><figcaption class="hint">Before</figcaption><img data-id="old" alt="The map before this work"></figure>
    <figure><figcaption class="hint">Now. Click a place, then write to the agent.</figcaption>
      <div class="map"><img data-id="now" alt="The map from above"><i data-id="mark" hidden></i></div></figure>
  </div>
  <p class="hint">Yellow: scrap and its worth. Red: the narrowest place of each way, in px. White: the shortest way.</p>
  <pre data-id="text"></pre>`;
const NAMES = { routes: 'way', scrap: 'scrap', narrow: 'narrow places' };

export default async function open(root, studio) {
  const { el, guard } = studio;
  root.insertAdjacentHTML('beforeend', PAGE);
  const $ = id => root.querySelector(`[data-id="${id}"]`);
  const setup = await studio.get('setup');
  let area = null, turn = 0;
  $('map').append(...setup.maps.map(m => el('option', { textContent: m })));
  const boxes = setup.layers.map(name => {
    const box = el('input', { type: 'checkbox', checked: true, onchange: () => pictures() });
    $('layers').append(el('label', {}, box, ` ${NAMES[name]} `));
    return [name, box];
  });
  const load = (img, src) => new Promise((done, fail) => {
    img.onload = done; img.onerror = () => fail(new Error('The map could not be drawn.')); img.src = src;
  });
  async function pictures() {
    const layers = boxes.filter(([, b]) => b.checked).map(([n]) => n).join(',');
    const src = version => studio.url('picture', { map: $('map').value, layers, version, t: Date.now() });
    await load($('now'), src(''));
    $('old-figure').hidden = !$('compare').checked;
    if ($('compare').checked) await load($('old'), src('HEAD'));
  }
  const draw = guard(async () => {
    const mine = ++turn;
    $('busy').textContent = 'Reading the map…';
    try {
      const data = await studio.get('check', { map: $('map').value, compare: $('compare').checked ? 'yes' : '' });
      if (mine !== turn) return;
      area = data.area;
      $('text').textContent = data.text;
      await pictures();
    } finally { if (mine === turn) $('busy').textContent = ''; }
  });
  function mark(x, y) {
    $('mark').hidden = false;
    $('mark').style.left = `${(x - area[0]) / area[2] * 100}%`;
    $('mark').style.top = `${(y - area[1]) / area[3] * 100}%`;
  }
  $('now').onclick = guard(async e => {
    const box = $('now').getBoundingClientRect(), map = $('map').value;
    const x = Math.round(area[0] + (e.clientX - box.left) / box.width * area[2]);
    const y = Math.round(area[1] + (e.clientY - box.top) / box.height * area[3]);
    mark(x, y);
    studio.attach({ text: (await studio.post('spot', { map, x, y })).text, data: { map, x, y } });
  });
  $('map').onchange = () => { $('mark').hidden = true; draw(); };
  $('compare').onchange = draw;
  await draw();
  return { async show(what) {
    if (what.map) $('map').value = what.map;
    $('mark').hidden = true;
    await draw();
    if (what.x !== undefined) mark(what.x, what.y);
  } };
}
