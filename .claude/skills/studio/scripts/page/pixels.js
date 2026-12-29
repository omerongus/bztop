/* The drawings of the base on Home, in the style of the game: its colours
   (graphics/scripts/sfgfx/palette.py), light from the upper left, outlines
   dark on the shaded side, irregular grain. */
import { WALL, HIGH, FRONT } from '/page/cast.js';

const ramp = text => text.split(' ').map(h => '#' + h);
export const RAMP = {
  hull: ramp('1d2320 343d31 566048 828a62 b9b98a'), steel: ramp('23272e 434a52 6d757a 9ea4a0 dcdccb'),
  dark: ramp('121519 1f2428 30373a 485150 6b7469'), rust: ramp('2a1518 4f2620 7f3f27 b0622f d9934a'),
  hazard: ramp('3a2416 6f461b b07a24 e6ae3a ffe07a'), concrete: ramp('1f2226 34383a 4d524f 6b6f66 8f9282'),
  deck: ramp('171b1f 262c2f 383f3f 4e5651 6c7468'), bone: ramp('5a5348 8c8468 bdb48c e3dbb2 fff9dc'),
  tarp: ramp('23231c 3c3a29 5b5638 817a4c aca36a'), blue: ramp('101c44 1c3c86 2f6ccb 5aa6f2 b4e2ff'),
  red: ramp('360e18 701a1c b23022 ea5a38 ffa878'), plain: ramp('08090f 0e1018 151821 1d212b 272c36 343943'),
  warm: ramp('16120f 2a2119 463724 6b5432 967a48 c6a86a'), cool: ramp('0a1226 102145 183a73 2558a4 3f86d6 7cc0f5'),
};
export const [AMBER, MOLTEN, EYE] = ramp('ffcf5a ff8e2a 5cf59a');
const EDGE = '#05060b';
/* The colour of a group: its overalls, and the paint around its table. */
export const GROUPS = ['bone', 'hazard', 'hull', 'rust', 'steel', 'tarp'];

const canvas = (w, h) => Object.assign(document.createElement('canvas'), { width: w, height: h });
const box = (c, x, y, w, h, colour) => { c.fillStyle = colour; c.fillRect(x, y, w, h); };
/* The same number from 0 to 1 for the same spot, without a pattern. */
export function noise(x, y = 0) {
  let n = Math.imul(x + 101, 374761393) ^ Math.imul(y + 57, 668265263);
  n = Math.imul(n ^ n >>> 13, 1274126177);
  return ((n ^ n >>> 16) >>> 0) / 2 ** 32;
}
const number = text => [...text].reduce((n, c) => Math.imul(n, 31) + c.charCodeAt() | 0, 7);

/* Rows of letters as a picture with an outline; `colours` says what a letter is. */
function stamp(rows, colours, flip = false) {
  const w = Math.max(...rows.map(r => r.length)), h = rows.length, c = canvas(w + 2, h + 2), g = c.getContext('2d');
  const at = (x, y) => { const l = rows[y]?.[flip ? w - 1 - x : x]; return l && l !== '.' && l !== ' ' ? colours[l] : ''; };
  for (let y = -1; y <= h; y++) for (let x = -1; x <= w; x++) {
    const colour = at(x, y) || (at(x - 1, y) || at(x, y - 1) ? EDGE : at(x + 1, y) || at(x, y + 1) ? RAMP.plain[1] : '');
    if (colour) box(g, x + 1, y + 1, 1, 1, colour);
  }
  return c;
}
const kept = new Map();
const once = (key, make) => { if (!kept.has(key)) kept.set(key, make()); return kept.get(key); };

/* --- People ------------------------------------------------------------- */
const HEAD = {
  down: ['..hhhhhh..', '.hhhhhhhh.', '.hssssssH.', '.sesssesS.', '.sssssssS.', '..ssssSS..'],
  up: ['..hhhhhh..', '.hhhhhhhH.', '.hhhhhhhH.', '.hhhhhhHH.', '.shhhhHHS.', '..ssssSS..'],
  right: ['..hhhhhh..', '.hhhhhhhh.', '.hhhsssss.', '.Hhhssess.', '.HHssssss.', '..Hssssss.'],
};
const BODY = {
  down: ['..ccccCC..', '.ccccccCC.', 'ccccacccCC', 'cCccacccCC', 'sC.ccccCsS', '..kkkkkk..'],
  up: ['..ccccCC..', '.ccccccCC.', 'cccccccCCC', 'cCcccccCCC', 'sC.ccccCsS', '..kkkkkk..'],
  right: ['...cccC...', '..ccccCC..', '..cCcccC..', '..cCcccC..', '..cCssCC..', '..kkkkkk..'],
};
const LEGS = {
  down: [['..pp..PP..', '..pp..PP..', '..bb..bb..'], ['..pp..PP..', '..bb..PP..', '......bb..'], ['..pp..PP..', '..pp..bb..', '..bb......']],
  right: [['...ppPP...', '...ppPP...', '...bbbb...'], ['..pp.PP...', '.pp...PP..', '.bb...bb..'], ['...pPPp...', '...PPpp...', '...bb.bb..']],
};
LEGS.up = LEGS.down;
/* What is on the head: rows laid over it; a space keeps what is there. */
const HATS = {
  short: {}, bald: { down: ['..ssssss..', '.sssssssS.', '.sssssssS.'], up: ['..ssssss..', '.sssssssS.', '.sssssssS.', '.ssssssSS.', '.ssssssSS.'], right: ['..ssssss..', '.sssssssS.', '.sssssss  ', '.Sss      ', '.Sss      '] },
  long: { down: ['', '', '', 'h        H', 'h        H', 'h        H'], up: ['', '', 'h        H', 'hhhhhhhhHH', 'hhhhhhhhHH', ' hhhhhhHH '], right: ['', '', 'h', 'hhh', 'hhh', 'hhh'] },
  hard: { all: ['..tttttT..', '.ttTttttT.', 'tttttttttT'] },
  cap: { all: ['.tttttttt.', '.ttttaaTT.', '.TTTTTTTT.'] },
  phones: { all: ['.kkkkkkkk.', '', '', 'a        a', 'a        a'], up: ['.kkkkkkkk.', '', '', 'a        a', 'a        a'], right: ['..kkkkkk..', '', '', '   aa', '   aa'] },
  helmet: { down: ['..tttttT..', '.tttttttT.', '.tvvvvvvT.', '.tvvvvvVT.', '.tttttttT.'], up: ['..tttttT..', '.tttttttT.', '.tttttttT.', '.ttttttTT.', '.ttttttTT.'], right: ['..tttttT..', '.tttttttT.', '.ttttvvvv.', '.ttttvvvV.', '.tttttttT.'] },
  glasses: { down: ['', '', '', ' kvkskvk '], right: ['', '', '', '    kkvk '] },
  beret: { all: ['.tttttt...', 'ttttttttT.', '.TTTTTTT  '] },
};
/* Some have a trade that shows; the others get a head of their own. */
const TRADE = { engineer: ['hard', 'hull', 'hazard'], producer: ['cap', 'blue', 'blue'], reviewer: ['glasses', 'steel', 'blue'], sound: ['phones', 'rust', 'hazard'],
  tester: ['helmet', 'hull', 'steel'], design: ['beret', 'dark', 'red'], analyst: ['short', 'bone', 'blue'], gameplay: ['long', 'blue', 'blue'],
  levels: ['short', 'tarp', 'hazard'], campaign: ['cap', 'red', 'red'] };
const SKIN = ['f0c49a b98a68', 'd9a06f a06d4a', 'a8714a 75492f', '7a4c33 52301f', 'ffd9b8 cf9c7e'].map(ramp);
const HAIR = ['2a2119 16120f', '4f2620 2a1518', '967a48 6b5432', '8f9282 6b6f66', '17161a 0c0c10', 'b0622f 7f3f27'].map(ramp);
/* `group`: the colour of the overalls, for those of a team. */
export function person({ id, group, face, step = 0, dim = false }) {
  const flip = face === 'left', side = flip ? 'right' : face;
  return once(['person', id, face, step, dim].join(), () => {
    const n = number(id) >>> 3, pick = (list, k) => list[Math.floor(noise(n % 9973, k) * list.length)];
    const [hat, cloth, felt] = TRADE[id] || [pick(['short', 'long', 'bald', 'short', 'long', 'glasses', 'cap'], 1), group || pick(['hull', 'tarp', 'steel', 'blue'], 2), group || 'steel'];
    const on = HATS[hat][side] || HATS[hat].all || [], c = RAMP[cloth], t = RAMP[felt], skin = pick(SKIN, 3), hair = pick(HAIR, 4);
    const head = HEAD[side].map((r, y) => [...r].map((l, x) => (on[y]?.[x] || ' ') === ' ' ? l : on[y][x]).join(''));
    const colours = { h: hair[0], H: hair[1], s: skin[0], S: skin[1], e: EDGE, c: c[3], C: c[2], a: cloth === 'hazard' ? RAMP.dark[1] : AMBER, k: RAMP.dark[1],
      p: RAMP.dark[3], P: RAMP.dark[2], b: RAMP.dark[0], t: t[3], T: t[2], v: RAMP.blue[4], V: RAMP.blue[2] };
    return shade(stamp([...head, ...BODY[side], ...LEGS[side][step]], colours, flip), dim);
  });
}
/* In the dark: every colour two steps down, towards the night. */
function shade(c, dim) {
  if (!dim) return c;
  const g = c.getContext('2d'), d = g.getImageData(0, 0, c.width, c.height);
  for (let i = 0; i < d.data.length; i += 4) for (let k = 0; k < 3; k++) d.data[i + k] = d.data[i + k] * [.36, .4, .5][k] + [4, 6, 12][k];
  g.putImageData(d, 0, 0);
  return c;
}

/* --- Small things --------------------------------------------------------- */
const THING = { k: RAMP.dark[0], K: RAMP.dark[2], w: RAMP.bone[3], W: RAMP.bone[1], s: RAMP.steel[3], S: RAMP.steel[1], b: RAMP.blue[3], B: RAMP.blue[1], y: RAMP.hazard[3], Y: RAMP.hazard[1],
  r: RAMP.red[2], R: RAMP.red[1], h: RAMP.hull[3], H: RAMP.hull[1], g: EYE, G: '#1a6034', o: MOLTEN, u: RAMP.rust[3], U: RAMP.rust[1] };
/* What stands on the desk of a trade; anybody else has papers and a mug. */
const THINGS = {
  engineer: ['..sSsS...', '.shhhhHS.', 'shoYYohHS', 'ShYkkYhHs', 'shoYYohHS', '.SHHHHHs.', '..SsSs...'],
  design: ['wwwwwwwww', 'w..bb..rw', 'w.bbbbB.w', 'wbbkkbBBw', 'w.HHHH..w', 'wwwwwwwww', '.U.....U.'],
  sound: ['KKKK.KKKK', 'KssK.KssK', 'KsoK.KosK', 'KssK.KssK', 'KkkK.KkkK', 'KKKK.KKKK'],
  tester: ['.....r...', '....rR...', '....S....', '....S....', 'KKKKSKKKK', 'KyKKKKKgK', 'KKKKKKKKK'],
  levels: ['HHHHHHHHH', 'HhhHHyHHH', 'HhhHHHHuH', 'HHHwwwHuH', 'HbHHHwHHH', 'HHHHHHHHH'],
  analyst: ['.......b.', '....y..b.', '.g..y..b.', '.g..y..b.', '.g..y..b.', 'wwwwwwwww'],
  gameplay: ['.b.....r.', 'bbBk.krrR', 'HHHHHHHHH', 'HbHHwHHrH', 'HHHHHHHHH'],
  producer: ['wwwwwwwww', 'wyybbwrrw', 'wyybbwwww', 'wwwwwbbyw', 'wggwwbbyw', 'wwwwwwwww'],
  reviewer: ['..SSS....', '.SbbbS...', '.SbbbSwww', '..SSS.WWW', '....Swwww', 'WWWWWWWWW', 'wwwwwwwww'],
  campaign: ['WWWWWWWWW', 'WrWyWbWgW', 'WWWWWWWWW', 'wwwwwwwww'],
  '': ['......ss.', '......sSS', 'wwww..ss.', 'WWWWw....'],
};
const thing = id => once('thing' + id, () => stamp(THINGS[id] || THINGS[''], THING));
export const CRATE = () => once('crate', () => stamp(['YyyyyyyY', 'yhhhhhHy', 'yhgghhHy', 'yHHHHHHy', 'YyyyyyyY'], THING));
export const DRONE = up => once('drone' + up, () => stamp([up ? 'ss.....ss' : '.S.....S.', '.SsssssS.', '..sbbgS..', '...SSS...'], THING));

/* What somebody is about, in a bubble over the head. */
const ICONS = {
  run: ['.......', 'k......', '.k.....', 'k..kkk.', '.......'], write: ['....kk.', '...kUk.', '..kUk..', '.kUk...', 'kkk....'],
  read: ['.kk.kk.', 'kwwkwwk', 'kwwkwwk', 'kwwkwwk', '.kk.kk.'], think: ['.......', '.......', 'k..k..k', '.......', '.......'],
  think1: ['.......', 'k......', '...k..k', '.......', '.......'], think2: ['.......', '...k...', 'k.....k', '.......', '.......'],
  talk: ['kkkkkkk', '.......', 'kkkkk..', '.......', 'kkkkkk.'], play: ['..k....', '..kkk..', '..kkkkk', '..kkk..', '..k....'],
  waits: ['..rrr..', '..rrr..', '..rrr..', '.......', '..rrr..'], ready: ['......G', '.....GG', 'GG..GG.', '.GGGG..', '..GG...'],
  turn: ['.kkkk..', 'kk..kk.', '...kk..', '.......', '...kk..'], queued: ['.kkkkk.', '..kUk..', '...k...', '..kUk..', '.kkkkk.'],
  asleep: ['kkkk...', '..k....', '.k..kkk', 'kkkk.k.', '....kkk'], checked: ['.kkk...', 'k...k..', 'k...k..', '.kkkk..', '.....kk'],
};
export const bubble = icon => once('bubble' + icon, () => {
  const rows = ['.wwwwwwwww.', 'wwwwwwwwwww', ...ICONS[icon].map(r => 'ww' + r.replaceAll('.', 'w') + 'ww'), 'wwwwwwwwwww', '.wwwwwwwwW.', '...ww......', '...w.......'];
  return stamp(rows, THING);
});

/* --- Furniture ------------------------------------------------------------ */
export function desk(g, { id, x, y }, on, time) {
  const l = x - 15, d = on ? RAMP.hull : RAMP.dark, top = y - 13;
  box(g, l - 1, top - 1, 32, 14, EDGE);
  box(g, l, top, 30, 6, d[on ? 3 : 2]); box(g, l, top, 30, 1, d[on ? 4 : 3]);
  box(g, l, top + 6, 30, 7, d[1]); box(g, l, top + 6, 30, 1, d[2]); box(g, l + 29, top + 6, 1, 7, EDGE);
  for (const dx of [2, 14, 26]) box(g, l + dx, top + 9, 1, 1, d[on ? 3 : 2]);
  if (on) box(g, l + 9, top + 9, 3, 1, RAMP.blue[3]);
  /* The monitor: a screen of phosphor, lines run over it. */
  box(g, l - 1, top - 7, 11, 10, EDGE); box(g, l, top - 6, 9, 8, RAMP.steel[on ? 2 : 0]); box(g, l + 1, top - 5, 7, 6, on ? '#0a2615' : RAMP.dark[0]);
  if (on) for (let i = 0; i < 3; i++) {
    const n = noise(Math.floor(time * 2) + i, number(id) % 99);
    box(g, l + 1 + Math.floor(noise(i, Math.floor(time * 2)) * 2), top - 4 + i * 2, 2 + Math.floor(n * 4), 1, n > .4 ? EYE : '#42ba64');
  }
  const t = thing(id);
  g.drawImage(on ? t : once('dim' + id, () => { const c = canvas(t.width, t.height); c.getContext('2d').drawImage(t, 0, 0); return shade(c, true); }), l + 31 - t.width, top + 5 - t.height);
}
export function table(g, { id, x, y }, group, on, time) {
  const l = x - 17, d = on ? RAMP.steel : RAMP.dark, top = y - 17, c = RAMP[group];
  box(g, l - 1, top - 1, 36, 18, EDGE);
  box(g, l, top, 34, 12, d[2]); box(g, l, top, 34, 1, d[3]); box(g, l, top, 1, 12, d[3]);
  box(g, l, top + 12, 34, 4, d[1]); box(g, l + 33, top, 1, 16, EDGE);
  /* A map of light in the colour of the group. */
  box(g, l + 5, top + 2, 24, 8, EDGE); box(g, l + 6, top + 3, 22, 6, on ? c[0] : RAMP.dark[0]);
  for (let i = 0; i < 22; i++) {
    const h = Math.floor(noise(i >> 1, number(id) % 97) * 5);
    box(g, l + 6 + i, top + 8 - h, 1, 1, on ? c[3] : RAMP.dark[2]);
  }
  if (on) { box(g, l + 6 + Math.floor(time * 5) % 22, top + 3, 1, 6, c[2]); box(g, l + 9 + Math.floor(noise(Math.floor(time)) * 16), top + 5, 2, 1, c[4]); }
  box(g, l + 1, top + 8, 3, 2, on ? RAMP.bone[3] : RAMP.dark[3]); box(g, l + 30, top + 3, 3, 3, on ? RAMP.bone[2] : RAMP.dark[3]);
}
/* Light on the floor, thinning out without a pattern. */
export const pool = (rx, ry, colours) => once(['pool', rx, ry, colours].join(), () => {
  const c = canvas(2 * rx, 2 * ry), g = c.getContext('2d'), r = RAMP[colours];
  for (let y = 0; y < 2 * ry; y++) for (let x = 0; x < 2 * rx; x++) {
    const far = Math.hypot((x - rx + .5) / rx, (y - ry + .5) / ry), n = noise(x, y);
    if (far + n * .55 < 1) box(g, x, y, 1, 1, r[Math.min(4, Math.max(1, Math.round((1 - far) * 3.4 + n * .8)))]);
  }
  return c;
});

/* --- The room itself: painted once ---------------------------------------- */
const LETTERS = { B: ['1111.', '1...1', '1...1', '1111.', '1...1', '1...1', '1111.'], Z: ['11111', '....1', '...1.', '..1..', '.1...', '1....', '11111'],
  T: ['11111', '..1..', '..1..', '..1..', '..1..', '..1..', '..1..'], O: ['.111.', '1...1', '1...1', '1...1', '1...1', '1...1', '.111.'], P: ['1111.', '1...1', '1...1', '1111.', '1....', '1....', '1....'] };
function stripes(g, x, y, w, h) {
  for (let i = 0; i < w; i++) for (let j = 0; j < h; j++)
    if (noise(x + i, y + j) > .07) box(g, x + i, y + j, 1, 1, (x + i + j) % 8 < 4 ? RAMP.hazard[noise(i, j) > .75 ? 2 : 3] : '#1b1a1e');
}
export function base(plan, groups) {
  const c = canvas(plan.width, HIGH), g = c.getContext('2d'), W = plan.width;
  /* The floor: plates of the deck, worn. */
  for (let y = WALL; y < HIGH; y++) for (let x = 0; x < W; x++) {
    const px = (x + (Math.floor((y - WALL) / 15) % 2) * 13) % 26, py = (y - WALL) % 15, n = noise(x, y);
    const worn = noise(Math.floor(x / 5) + 300, Math.floor(y / 3)) * .5 + n * .5;
    box(g, x, y, 1, 1, px === 0 || py === 0 ? (n > .12 ? RAMP.plain[1] : RAMP.deck[0]) : py === 1 && n > .45 ? RAMP.deck[1] : worn > .74 ? RAMP.deck[1] : worn < .2 ? RAMP.plain[2] : RAMP.deck[0]);
  }
  for (let y = WALL; y < WALL + 5; y++) for (let x = 0; x < W; x++) if (noise(x, y + 900) > (y - WALL) / 5) box(g, x, y, 1, 1, RAMP.plain[0]);
  /* Paint on the floor around each table. */
  for (const t of plan.tables) {
    const colour = RAMP[groups[t.id]], w = Math.min(58, Math.floor(t.wide) - 4), l = t.x - (w >> 1), top = t.y - 21, h = 35;
    for (let i = 0; i < w; i++) for (const y of [top, top + h - 1]) if (noise(l + i, y + 7) > .2) box(g, l + i, y, 1, 1, colour[noise(i, y) > .7 ? 1 : 2]);
    for (let i = 0; i < h; i++) for (const x of [l, l + w - 1]) if (noise(x, top + i + 7) > .2) box(g, x, top + i, 1, 1, colour[noise(i, x) > .7 ? 1 : 2]);
  }
  /* The wall: plates, rivets, a pipe. */
  for (let x = 0; x < W; x++) for (let y = 0; y < WALL; y++) {
    const p = x % 28, n = noise((x >> 2) + 40, y >> 1) * .7 + noise(x + 40, y) * .3, r = RAMP.hull;
    box(g, x, y, 1, 1, p === 0 ? EDGE : p === 1 || y === 5 ? r[2] : y === 4 || y > WALL - 3 ? EDGE : (p === 4 || p === 25) && (y === 8 || y === 30) ? r[3] : y < 4 ? RAMP.dark[1] : n > .93 ? RAMP.rust[1] : n > .8 ? r[0] : r[1]);
  }
  for (let x = 0; x < W; x++) { box(g, x, 1, 1, 1, RAMP.steel[noise(x) > .85 ? 1 : 2]); box(g, x, 2, 1, 1, RAMP.steel[1]); if (x % 40 === 20) box(g, x, 0, 3, 4, RAMP.rust[2]); }
  for (const r of plan.rooms) r.board ? board(g, r.board) : view(g, r);
  /* The front, where people wait for the owner. */
  stripes(g, 0, HIGH - 3, W, 3);
  for (const x of plan.walls) {
    box(g, x - 3, 0, 6, FRONT - 40, EDGE); box(g, x - 2, 0, 4, FRONT - 41, RAMP.hull[1]); box(g, x - 2, 0, 1, FRONT - 41, RAMP.hull[3]);
    stripes(g, x - 2, FRONT - 47, 4, 6);
    for (let y = 10; y < FRONT - 50; y += 12) box(g, x, y, 1, 1, RAMP.hull[3]);
  }
  return c;
}
/* The window of the deck: the night outside, and a Foundry at work. */
export const WINDOW = 92;
function view(g, room) {
  const w = Math.min(WINDOW, room.wide - 40), l = Math.round(room.x + room.wide / 2 - w / 2), top = 8, h = 19;
  box(g, l - 2, top - 2, w + 4, h + 4, EDGE); box(g, l - 1, top - 1, w + 2, h + 2, RAMP.steel[1]); box(g, l - 1, top - 1, w + 2, 1, RAMP.steel[3]);
  for (let x = 0; x < w; x++) {
    const far = 9 - Math.round(3 * Math.sin(x / 9) + 2 * noise(x >> 2, 5)), near = 14 - Math.round(1.5 * Math.sin(x / 14 + 2) + noise(x >> 1, 8));
    for (let y = 0; y < h; y++) box(g, l + x, top + y, 1, 1, y > near ? RAMP.plain[noise(x, y) > .7 ? 3 : 2] : y > far ? RAMP.plain[noise(x, y) > .8 ? 5 : 4] : noise(x, y + 40) > .97 ? RAMP.bone[2] : RAMP.cool[y > 4 ? 1 : 0]);
  }
  g.drawImage(stamp(['.....kk........', '....kHHk..SS...', '..kkHhhHkkkS...', '.kHHhooohHHSSk.', 'kHhhooyoohhHHHk', 'BbHHHooohHHHbBk', '.kBkkkkkkkkBk..'], THING), l + Math.round(w * .58), top + 7);
  g.drawImage(stamp(['...bb......', '..bbbBkkkk.', '.HhhhhHH...', 'BbBHHHBbB..'], THING), l + Math.round(w * .2), top + 12);
  for (let x = 23; x < w - 8; x += 23) box(g, l + x, top, 1, h, RAMP.steel[1]);
  let x = Math.round(room.x + 6);
  if (l - x > 31) for (const k of 'BZTOP') {
    LETTERS[k].forEach((r, y) => [...r].forEach((p, i) => p === '1' && box(g, x + i, 14 + y, 1, 1, RAMP.hazard[noise(x + i, y) > .94 ? 1 : 2])));
    x += 6;
  }
}
/* The board of a team: the missions, joined in their order. */
const STOPS = [[4, 14], [9, 10], [14, 13], [18, 8], [23, 11], [27, 6]];
function board(g, x) {
  const l = x - 16, top = 7;
  box(g, l - 1, top - 1, 34, 22, EDGE); box(g, l, top, 32, 20, RAMP.steel[1]); box(g, l, top, 32, 1, RAMP.steel[3]); box(g, l + 1, top + 1, 30, 18, '#0a2615');
  for (let i = 0; i < 90; i++) box(g, l + 1 + Math.floor(noise(i, 1) * 30), top + 1 + Math.floor(noise(i, 2) * 18), 1, 1, '#1a6034');
  STOPS.forEach(([a, b], i) => {
    const [c, d] = STOPS[i + 1] || [a, b];
    for (let k = 0; k < 6; k += 2) box(g, l + Math.round(a + (c - a) * k / 6), top + Math.round(b + (d - b) * k / 6), 1, 1, '#42ba64');
  });
  STOPS.forEach(([a, b], i) => box(g, l + a - 1, top + b - 1, 3, 3, i < 2 ? EYE : i === 2 ? AMBER : '#42ba64'));
}
