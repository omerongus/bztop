/* Campaign: the missions step by step, and what the bot lived in them.
   show({ mission, step }) opens a mission (its file name) and marks a step;
   show({ run }) opens a run of the bot. */
const PAGE = `
  <header><h1 data-id="title">Campaign</h1>
    <label>Played by the bot <select data-id="run"></select></label>
    <label>Compare with <select data-id="old"></select></label></header>
  <div data-id="missions" class="missions"><p class="hint">Reading the missions…</p></div>
  <div class="row"><label>Play <select data-id="which"></select></label>
    <label>times <input data-id="seeds" type="number" min="1" max="20" value="5"></label>
    <button data-id="play">Let the bot play</button><span data-id="busy" aria-live="polite"></span></div>
  <section data-id="mission"></section>
  <details><summary>All numbers of the run</summary><pre data-id="text"></pre></details>`;
const W = 220, H = 48;
const SPEAKER = /\b([A-Z][A-Z]+):\s*/g;

export default async function open(root, studio) {
  const { el, guard } = studio;
  root.insertAdjacentHTML('beforeend', PAGE);
  const $ = id => root.querySelector(`[data-id="${id}"]`);
  let data = null, run = null, chosen = '', marked = 0;

  const clock = s => `${Math.floor(s / 60)}:${String(Math.round(s % 60)).padStart(2, '0')}`;
  const mission = () => data.missions.find(m => m.file === chosen) || data.missions[0];

  function fill(runs, name = runs[0]) {
    $('run').replaceChildren(el('option', { value: '', textContent: 'nothing' }), ...runs.map(r => el('option', { textContent: r })));
    $('old').replaceChildren(el('option', { value: '', textContent: 'nothing' }), ...runs.map(r => el('option', { textContent: r })));
    if (name) $('run').value = name;
  }
  /* Enemies on the map (red) and the player's army (blue) over one play. */
  function chart(samples) {
    const top = Math.max(...samples.flatMap(s => [s.army, s.enemies]), 1), n = Math.max(samples.length - 1, 1);
    const line = (key, side) => `<polyline class="${side}" points="${samples.map((s, i) => `${(i / n * W).toFixed(1)},${(H - s[key] / top * H).toFixed(1)}`).join(' ')}"/>`;
    return `<svg viewBox="0 -2 ${W} ${H + 4}" role="img" aria-label="Worth of the player's army and of the enemies over time">${line('army', 'blue')}${line('enemies', 'red')}</svg>`;
  }
  function card(m, i) {
    const r = run?.missions[m.file], b = el('button', { innerHTML: r ? chart(r.samples) : '' });
    b.prepend(el('strong', { textContent: `${i + 1}. ${m.title}` }), el('div', { className: 'hint', textContent: m.new.length ? `New: ${m.new.join(', ').replaceAll('_', ' ')}` : 'Nothing new' }));
    if (r) b.append(el('div', { textContent: `${r.won} of ${r.plays} won, ${clock(r.numbers.minutes * 60)}, ${Math.round(r.numbers['lost, in scrap'])} scrap lost` }));
    if (m.warnings.length) b.append(el('div', { className: 'warn', textContent: `${m.warnings.length} warning${m.warnings.length > 1 ? 's' : ''}` }));
    b.setAttribute('aria-pressed', m === mission());
    b.onclick = () => { chosen = m.file; marked = 0; draw(); };
    return b;
  }
  /* Radio text, with who speaks in front of the words. */
  function said(text) {
    const parts = text.split(SPEAKER), out = [];
    if (parts[0].trim()) out.push(el('p', { textContent: parts[0].trim() }));
    for (let i = 1; i < parts.length; i += 2) out.push(el('p', {}, el('strong', { textContent: `${parts[i]} ` }), parts[i + 1].trim()));
    return out;
  }
  function step(m, s, i) {
    const r = run?.missions[m.file], time = r?.times[i];
    const goal = [s.goal.replaceAll('_', ' '), s.goal_arg, s.goal_count || ''].filter(Boolean).join(' ');
    const row = el('button', { className: `mission-step ${s.waits ? 'waits' : ''}`, title: 'Point at it: goes with your next message' },
      el('span', { className: 'number', textContent: i + 1 }),
      el('div', {}, ...said(s.text),
        el('div', { className: 'hint', textContent: [`Goal: ${goal}`, s.marker && `at ${s.marker}`, s.wave.length ? `sends ${s.wave.join(', ')} (${s.threat} scrap)` : s.action && s.action.replaceAll('_', ' '), s.build && `may build ${s.build}`].filter(Boolean).join(' · ') }),
        ...m.warnings.filter(w => w.step === i + 1).map(w => el('div', { className: 'warn', textContent: w.text }))),
      el('span', { className: 'time', textContent: time === undefined ? '' : `${Math.round(time)} s` }));
    row.setAttribute('aria-pressed', marked === i + 1);
    row.onclick = () => {
      marked = i + 1;
      studio.attach({ text: `step ${marked} of the mission ${m.title}: "${s.text.slice(0, 80)}"`, data: { mission: m.file, step: marked } });
      draw();
    };
    return row;
  }
  function draw() {
    const m = mission(), r = run?.missions[m.file];
    $('title').textContent = data.title;
    $('missions').replaceChildren(...data.missions.map(card));
    $('mission').replaceChildren(el('h2', { textContent: m.title }), el('p', { textContent: m.briefing }),
      el('p', { className: 'hint', textContent: [`${m.scrap} scrap at the start`, `speak: ${Object.entries(m.speakers).map(([k, v]) => `${k} ${v}`).join(', ')}`, ...(m.listed ? [] : ['not in the game’s list yet'])].join(' · ') }),
      ...m.warnings.filter(w => !w.step).map(w => el('p', { className: 'warn', textContent: w.text })),
      ...(r ? run.verdicts.filter(v => v.startsWith(m.file)).map(v => el('p', { className: 'warn', textContent: `Bot: ${v.slice(m.file.length + 2)}` })) : []),
      ...m.steps.map((s, i) => step(m, s, i)),
      ...(m.outro ? [el('div', { className: 'outro' }, ...said(m.outro))] : []));
    $('text').textContent = run ? run.text : 'The bot has not played yet.';
  }
  async function look() {
    const name = $('run').value;
    run = name ? await studio.get('run', { name, against: $('old').value }) : null;
    draw();
  }
  async function load(name) {
    data = await studio.get('missions');
    $('which').replaceChildren(el('option', { value: '', textContent: 'every mission' }), ...data.missions.map((m, i) => el('option', { value: m.file, textContent: `${i + 1}. ${m.title}` })));
    fill(data.runs, name);
    await look();
  }
  $('run').onchange = $('old').onchange = guard(look);
  $('play').onclick = guard(async () => {
    $('play').disabled = true;
    $('busy').textContent = 'Playing. A mission takes some seconds; several run at once.';
    try {
      const { name } = await studio.post('play', { mission: $('which').value, seeds: +$('seeds').value });
      await load(name);
    } finally { $('play').disabled = false; $('busy').textContent = ''; }
  });
  await load();
  return { async show(what) {
    await load(what.run);
    if (what.mission) { chosen = what.mission; marked = what.step || 0; }
    draw();
    $('mission').querySelector('[aria-pressed=true]')?.scrollIntoView({ block: 'center' });
  } };
}
