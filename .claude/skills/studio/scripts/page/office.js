/* The base on Home: the agents as small people at work. They sit at their
   desks, walk to whom they talk with, and come to the front when they need the
   owner. cast.js says who does what, pixels.js draws; here is the movement. */
import { el } from '/page/tools.js';
import { action } from '/page/turns.js';
import { cast, plan, queue, beside, route, together, IN_FRONT, REVIEWER, PRODUCER, HIGH } from '/page/cast.js';
import * as draw from '/page/pixels.js';

const PACE = 46;                // pixels of the picture per second
const FRAME = 70;               // ms between two pictures
const SPEAKS = 6;               // seconds that words stay over a head
const LINES = 2;                // things that somebody still has to say, at most
const AT_ONCE = 3;              // who speak at the same time
const STALE = 30;               // seconds after which nobody says it any more
const LONGEST = 80;             // letters of what is said
const LARGEST = 3;              // screen pixels per pixel of the picture

const ICON = { Read: 'read', Grep: 'read', Glob: 'read', Skill: 'read', Edit: 'write', Write: 'write', Bash: 'run', Agent: 'talk', Task: 'talk', SendMessage: 'talk' };
const MOOD = { waits: 'waits for you', ready: 'has a job ready for you', turn: 'answered; your turn', checked: 'is being checked', queued: 'in the queue', asleep: 'asleep until the usage limit is over', off: 'off duty' };

export function office(root, { state, open }) {
  const stage = root.querySelector('.stage'), view = el('canvas'), over = el('div', { className: 'over' }), tip = el('div', { className: 'words tip', hidden: true });
  stage.replaceChildren(view, over, tip);
  const calm = matchMedia('(prefers-reduced-motion: reduce)');
  let map = null, floor = null, k = 1, groups = {}, sign = '', last = 0, time = 0, running = false, pointed = null;
  const folk = new Map();       // id -> somebody

  /* --- Who and where ------------------------------------------------------ */
  function measure() {
    const agents = state().agents, dots = devicePixelRatio || 1, room = Math.floor(stage.clientWidth * dots);
    if (!room) return false;
    const least = plan(agents).width, now = JSON.stringify([room, dots, agents.map(a => [a.name, a.team.length])]);
    if (now === sign) return true;
    sign = now;
    k = Math.max(1, Math.min(Math.round(LARGEST * dots), Math.floor(room / least)));
    map = plan(agents, Math.floor(room / k));
    groups = {};
    map.tables.forEach((t, i) => { groups[t.id] = draw.GROUPS[i % draw.GROUPS.length]; });
    floor = draw.base(map, groups);
    view.width = map.width; view.height = HIGH;
    k /= dots;                                  // from here on in CSS pixels
    view.style.width = `${map.width * k}px`; view.style.height = `${HIGH * k}px`;
    folk.clear();
    over.replaceChildren(...map.desks.map(d => el('span', { className: 'label', textContent: d.title,
      style: `left:${d.x * k}px; top:${(d.y + 2) * k}px; max-width:${(d.wide - 2) * k}px` })),
    ...map.tables.map(t => el('span', { className: 'label group', textContent: t.title.replace(/ lead$/, ''), style: `left:${(t.x - 27) * k}px; top:${(t.y + 15) * k}px` })));
    return true;
  }
  function look() {
    if (!state() || !measure()) return;     // the page still loads
    const all = cast(state()), front = all.filter(p => IN_FRONT.includes(p.mood));
    for (const p of all) {
      const seat = map.seats[p.id];
      if (!seat) continue;
      const old = folk.get(p.id), me = old || { say: [], way: [], at: seat, x: seat.x, y: seat.y, face: seat.face, words: null };
      Object.assign(me, p, { seat, home: front.includes(p) ? queue(map, front.indexOf(p), front.length)
        : p.mood === 'checked' && map.seats[REVIEWER] ? beside(map.seats[REVIEWER]) : seat });
      if (!old) { folk.set(p.id, me); arrive(me, me.home); }
    }
    wake();
  }
  function arrive(p, place) { p.at = place; p.way = []; p.x = place.x; p.y = place.y; p.face = place.face; }
  /* Somebody goes to somebody and says something. */
  function tell(by, to, text) {
    const all = [...folk.values()], a = all.find(p => p.title === by || p.id === by), b = all.find(p => p.title === to || p.id === to);
    if (!a || !b || a === b) return;
    const words = (text.split('\n').find(l => l.trim()) || '').replaceAll('*', '');
    a.say = [...a.say, { to: b, at: time, words: words.length > LONGEST ? words.slice(0, LONGEST).trimEnd() + '…' : words }].slice(-LINES);
    wake();
  }

  /* --- Movement ----------------------------------------------------------- */
  function step(p, seconds) {
    if (p.words && time > p.words.until) { p.words.node.remove(); p.say = p.say.filter(s => s !== p.words.said); p.words = null; p.face = p.at.face; }
    if (p.way.length) {
      for (let left = PACE * seconds; left > 0 && p.way.length;) {
        const [x, y] = p.way[0], dx = x - p.x, dy = y - p.y, far = Math.abs(dx) + Math.abs(dy), go = Math.min(left, far);
        if (far) {
          p.face = dx ? dx > 0 ? 'right' : 'left' : dy > 0 ? 'down' : 'up';
          p.x += Math.sign(dx) * (dx ? go : 0); p.y += Math.sign(dy) * (dx ? 0 : go);
        }
        left -= go;
        if (go === far) p.way.shift();
      }
      if (!p.way.length) arrive(p, p.to);
      return;
    }
    while (!p.words && p.say[0]?.at < time - STALE) p.say.shift();
    const said = p.say[0], near = said && together(p, said.to), goal = said && !near && !IN_FRONT.includes(p.mood) ? beside(said.to.seat) : p.home;
    if (p.words) return;
    if (goal.x !== p.at.x || goal.y !== p.at.y) {
      p.to = goal;
      if (calm.matches) arrive(p, goal); else p.way = route(p.at, goal);
    } else if (said && [...folk.values()].filter(q => q.words).length < AT_ONCE) speak(p, said);
  }
  function speak(p, said) {
    const { to, words } = said;
    p.face = to.x > p.x ? 'right' : 'left';
    const node = el('div', { className: 'words', textContent: words });
    over.append(node);
    p.words = { node, said, until: time + SPEAKS };
    put(node, p);
    /* Above the words of others that are in the way, or below them. */
    for (const other of folk.values()) {
      if (!other.words || other === p) continue;
      const a = node.getBoundingClientRect(), b = other.words.node.getBoundingClientRect(), top = parseFloat(node.style.top);
      if (a.right < b.left || a.left > b.right || a.bottom < b.top || a.top > b.bottom) continue;
      const up = top - (a.bottom - b.top) - 4;
      node.style.top = `${up > a.height ? up : top + b.bottom - a.top + 4}px`;
    }
  }
  /* Words over a head, inside the picture. */
  function put(node, p) {
    const half = node.offsetWidth / 2, x = Math.max(half + 4, Math.min(map.width * k - half - 4, p.x * k));
    node.style.left = `${x}px`;
    node.style.top = `${Math.max(node.offsetHeight + 4, (p.y - 18) * k)}px`;
  }

  /* --- The picture --------------------------------------------------------- */
  const busy = p => p?.mood === 'works', seated = p => p.at === p.seat && !p.way.length;
  function icon(p) {
    if (p.words) return '';
    if (p.way.length) return p.mood === 'ready' ? 'ready' : '';
    if (p.mood !== 'works') return p.mood === 'off' ? '' : p.mood;
    const tool = p.doing?.tool || '';
    if (tool.includes('team_')) return 'talk';
    return tool ? ICON[tool] || 'play' : `think${['', 1, 2][Math.floor(time * 2) % 3]}`;
  }
  function paint() {
    const g = view.getContext('2d'), beat = calm.matches ? 0 : time;
    g.drawImage(floor, 0, 0);
    if (Math.floor(beat * 1.3) % 2) { g.fillStyle = draw.AMBER; g.fillRect(Math.round(map.width / 3), 12, 1, 1); }
    const things = [];
    for (const d of map.desks) {
      const on = busy(folk.get(d.id));
      if (on) light(g, d.x, d.y - 1, 24, 13, 'warm');
      things.push([d.y, () => draw.desk(g, d, on, beat)]);
    }
    for (const t of map.tables) {
      const on = [...folk.values()].some(p => p.table === t.id && busy(p));
      if (on) light(g, t.x, t.y - 4, 34, 20, 'cool');
      things.push([t.y, () => draw.table(g, t, groups[t.id], on, beat)]);
    }
    for (const p of folk.values()) if (IN_FRONT.includes(p.mood) && !p.way.length) light(g, p.x, p.y - 1, 12, 5, 'warm');
    for (const p of folk.values()) things.push([p.y + (p.way.length ? .5 : 0), () => figure(g, p, beat)]);
    things.sort((a, b) => a[0] - b[0]).forEach(t => t[1]());
    for (const p of folk.values()) marks(g, p, beat);
  }
  const light = (g, x, y, rx, ry, colour) => g.drawImage(draw.pool(rx, ry, colour), Math.round(x) - rx, Math.round(y) - ry);
  function figure(g, p, beat) {
    const walks = p.way.length > 0, n = draw.noise(p.id.length * 7 + p.id.charCodeAt(0)) * 9;
    const dark = ['off', 'asleep'].includes(p.mood) && seated(p) && !p.words;
    const c = draw.person({ id: p.id, group: groups[p.table], face: p.face, step: walks ? 1 + Math.floor(beat * 7) % 2 : 0, dim: dark });
    /* Those at work move with their hands, those who sleep breathe. */
    const bob = walks ? 0 : busy(p) ? Math.floor(beat * 5 + n) % 5 === 0 ? 1 : 0 : p.mood === 'asleep' ? 2 + (Math.floor(beat / 1.5 + n) % 2) : 0;
    const x = Math.round(p.x) - 6, y = Math.round(p.y) - 16;
    g.drawImage(c, x, y + bob);
    if (p.mood === 'ready') g.drawImage(draw.CRATE(), x + 1, y + 8);
  }
  function marks(g, p, beat) {
    if (p.helper) g.drawImage(draw.DRONE(Math.floor(beat * 12) % 2), Math.round(p.x + 9 + 3 * Math.sin(beat * 1.7)), Math.round(p.y - 27 + 2 * Math.sin(beat * 2.3)));
    const i = icon(p);
    if (i) g.drawImage(draw.bubble(i), Math.round(p.x) - 2, Math.round(p.y) - 29 - (['waits', 'ready'].includes(i) && Math.floor(beat * 2) % 2 ? 1 : 0));
  }

  /* --- The clock: runs only while somebody can see it ---------------------- */
  const seen = () => root.open && !document.hidden && stage.offsetParent !== null;
  function wake() { if (!running && seen()) { running = true; last = 0; requestAnimationFrame(tick); } }
  function tick(now) {
    if (!seen()) { running = false; return; }
    if (now - last >= (calm.matches ? 500 : FRAME)) {
      const seconds = last ? Math.min(.25, (now - last) / 1000) : 0;
      last = now; time += calm.matches ? .5 : seconds;
      for (const p of folk.values()) step(p, seconds);
      if (map) paint();
      if (pointed) show(pointed);
    }
    requestAnimationFrame(tick);
  }

  /* --- The mouse ------------------------------------------------------------ */
  function under(e) {
    const r = view.getBoundingClientRect(), x = (e.clientX - r.left) / k, y = (e.clientY - r.top) / k;
    return [...folk.values()].filter(p => Math.abs(p.x - x) < 8 && y > p.y - 18 && y < p.y + 3).sort((a, b) => b.y - a.y)[0]
      || folk.get([...map.desks, ...map.tables].find(d => Math.abs(d.x - x) < 17 && y > d.y - 20 && y < d.y + 2)?.id);
  }
  function show(p) {
    pointed = p;
    tip.hidden = !p;
    view.style.cursor = p ? 'pointer' : '';
    if (!p) return;
    const job = state().jobs.find(j => j.id === p.talk && !j.closed);
    const now = p.mood !== 'works' ? MOOD[p.mood] : p.doing ? action({ ...p.doing, who: '' }).split('\n')[0].slice(0, 120) : p.helper ? `waits for its ${p.helper}` : 'thinking';
    const words = [p.title, now, ...(job && p.mood !== 'off' ? [job.title] : [])];
    if (tip.dataset.words !== words.join('\n')) {
      tip.dataset.words = words.join('\n');
      tip.replaceChildren(el('strong', { textContent: words[0] }), ...words.slice(1).map(w => el('div', { textContent: w })));
    }
    put(tip, p);
  }
  view.onmousemove = e => show(under(e) || null);
  view.onmouseleave = () => show(null);
  view.onclick = e => { const p = under(e); if (p) open(p.talk); };

  root.open = localStorage.base !== 'closed';
  root.ontoggle = () => { localStorage.base = root.open ? 'open' : 'closed'; look(); };
  document.addEventListener('visibilitychange', wake);
  new ResizeObserver(look).observe(stage);

  let known = null;             // the jobs there were
  return {
    draw() {
      look();
      const jobs = state().jobs.filter(j => !j.closed);
      for (const j of jobs) if (known && !known.has(j.id) && j.task) tell(PRODUCER, j.agent, j.title);
      known = new Set(jobs.map(j => j.id));
    },
    hear(line) { if (line.kind === 'team' && seen()) tell(line.by, line.to, line.text); },
  };
}
