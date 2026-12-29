/* The facts behind the base on Home: who is there and what they do, where
   everybody sits, and how to walk there. Nothing is drawn here. */

/* From the most to the least important, for an agent with several jobs.
   waits, ready and turn: it stands in front of the owner. */
const MOODS = ['waits', 'works', 'checked', 'ready', 'turn', 'queued', 'off'];
export const IN_FRONT = ['waits', 'ready', 'turn'];
export const REVIEWER = 'reviewer', PRODUCER = 'producer';

/* Everybody: {id, title, table, mood, doing, talk, helper}. table: the lead
   of its group; talk: the conversation it is in; helper: one without a name on
   the page works for it. With the usage limit reached, workers are asleep. */
export function cast(s) {
  const job = name => s.jobs.find(j => j.id === name);
  const asks = t => t.approvals.length || t.state === 'waiting'
    || s.plans.some(p => p.by === t.name && p.state === 'proposed')
    || s.talk.questions.some(q => !q.answered && q.agent === t.name);
  const mood = t => asks(t) ? 'waits'
    : { working: 'works', checking: 'checked', queued: 'queued' }[t.state]
    || { ready: 'ready', open: 'turn' }[job(t.name)?.state] || 'off';
  const out = s.limit?.status === 'rejected';
  const rest = m => out && (m === 'works' || m === 'queued') ? 'asleep' : m;
  const checked = s.talks.find(t => t.state === 'checking');
  return s.agents.flatMap(a => {
    const talks = s.talks.filter(t => t.agent === a.name)
      .sort((x, y) => MOODS.indexOf(mood(x)) - MOODS.indexOf(mood(y)));
    const t = talks[0], names = new Set(a.team.map(m => m.name));
    const me = { id: a.name, title: a.title, table: '', talk: t?.name || a.name,
      mood: t ? rest(mood(t)) : 'off', doing: null, helper: '' };
    if (me.mood === 'works' && t.doing) {
      if (!t.doing.who) me.doing = t.doing;
      else if (!names.has(t.doing.who)) me.helper = t.doing.who;
    }
    if (a.name === REVIEWER && checked && me.mood === 'off')
      Object.assign(me, { mood: rest('works'), doing: checked.doing, talk: checked.name });
    return [me, ...a.team.map(m => {
      const at = talks.find(t => t.team.some(w => w.name === m.name));
      return { id: m.name, title: m.title, helper: '',
        table: m.reports_to === a.name ? m.name : m.reports_to,
        talk: at?.name || me.talk, mood: at ? rest('works') : 'off',
        doing: at?.team.find(w => w.name === m.name).doing || null };
    })];
  });
}

/* --- Places, in pixels of the picture --------------------------------------
   A place is {x, y, face, base, gap, aisle, row}: where the feet are, where
   they look, where the furniture stands, and the way out: sideways to the gap,
   then down to the aisle. */
export const HIGH = 152, WALL = 36, FRONT = 130;
const ROW = 46, DESK = 34, TABLE = 58, HUB = 36, SIDE = 6, BETWEEN = 10;
/* Around a table: from its middle, and where they look. */
const AROUND = [[-22, -3, 'right'], [22, -3, 'left'], [0, 9, 'up'], [-12, -11, 'down'],
  [12, -11, 'down'], [-12, 9, 'up'], [12, 9, 'up']];

/* Two rows of everything: desks for those who work alone, then a room for
   each team, with one table per group and the head of the team between them. */
export function plan(agents, width = 0) {
  const alone = agents.filter(a => !a.team.length), teams = agents.filter(a => a.team.length);
  const leads = a => a.team.filter(m => m.reports_to === a.name);
  const columns = n => Math.ceil(n / 2);
  const parts = [...alone.length ? [columns(alone.length) * DESK] : [],
    ...teams.map(a => columns(leads(a).length) * TABLE + HUB)];
  const needs = parts.reduce((a, b) => a + b, 2 * SIDE + BETWEEN * (parts.length - 1));
  const wide = Math.max(width, needs), k = (wide - needs) / parts.reduce((a, b) => a + b, 0) + 1;
  const out = { width: wide, height: HIGH, seats: {}, desks: [], tables: [], rooms: [], walls: [] };
  const place = (x, row, dy, face, gap) => ({ x: Math.round(x), y: 62 + ROW * row + dy, face, base: 62 + ROW * row,
    gap: Math.round(gap), aisle: row ? FRONT : 81, row });
  let x = SIDE;
  const desk = (a, left, wide, row) => {
    out.seats[a.name] = place(left + wide / 2, row, -10, 'down', left);
    out.desks.push({ id: a.name, title: a.title, x: Math.round(left + wide / 2), y: 62 + ROW * row, wide });
  };
  if (alone.length) {
    const n = columns(alone.length), w = DESK * k;
    alone.forEach((a, i) => desk(a, x + i % n * w, w, Math.floor(i / n)));
    out.rooms.push({ id: '', x, wide: n * w });
    x += n * w + BETWEEN;
  }
  for (const a of teams) {
    if (x > SIDE) out.walls.push(Math.round(x - BETWEEN / 2));
    const groups = leads(a), n = columns(groups.length), w = TABLE * k, hub = Math.floor(n / 2);
    const left = i => x + i * w + (i >= hub ? HUB * k : 0);
    desk(a, x + hub * w, HUB * k, 0);
    out.rooms.push({ id: a.name, x, wide: n * w + HUB * k, board: Math.round(x + hub * w + HUB * k / 2) });
    groups.forEach((g, i) => {
      const from = left(i % n), row = Math.floor(i / n), middle = from + w / 2;
      const edge = right => right ? from + w - 4 : from + 4;
      out.tables.push({ id: g.name, title: g.title, x: Math.round(middle), y: 62 + ROW * row, wide: w });
      out.seats[g.name] = place(middle, row, -11, 'down', edge(i % n < hub));
      a.team.filter(m => m.reports_to === g.name).forEach((m, j) => {
        const [dx, dy, face] = AROUND[j % AROUND.length];
        out.seats[m.name] = place(middle + dx, row, dy, face, edge(dx > 0));
      });
    });
    x += n * w + HUB * k + BETWEEN;
  }
  return out;
}
/* The n-th of `all` in front of the owner, below the first room. */
export function queue(plan, n, all) {
  const step = Math.min(20, plan.width / (all + 1)), half = (all - 1) / 2 * step, room = plan.rooms[0];
  const x = Math.round(Math.max(half + 10, room.x + room.wide / 2) + n * step - half);
  return { x, y: 147, face: 'down', gap: x, aisle: FRONT, row: -1 };
}
/* Beside the desk or table of somebody, in full sight. */
export const beside = seat => ({ ...seat, x: seat.gap, y: seat.base + 4, face: seat.gap < seat.x ? 'right' : 'left' });

/* The way from a place to another without walking over desks. */
export function route(a, b) {
  const aisle = a.row === b.row ? a.aisle : FRONT;
  return [[a.gap, a.y], [a.gap, aisle], [b.gap, aisle], [b.gap, b.y], [b.x, b.y]];
}
/* Whether two sit at the same table, so that nobody has to get up. */
export const together = (a, b) => !!a.table && a.table === b.table;
