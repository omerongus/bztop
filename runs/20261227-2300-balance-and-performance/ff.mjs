import { spawn, execSync } from 'node:child_process';
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
const A = process.env.HOME + '/.cache/bztop-agent', sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const home = A + '/ff_home'; rmSync(home, { recursive: true, force: true }); mkdirSync(home + '/p', { recursive: true });
writeFileSync(home + '/p/user.js', 'user_pref("browser.shell.checkDefaultBrowser",false);user_pref("browser.aboutwelcome.enabled",false);user_pref("datareporting.policy.dataSubmissionEnabled",false);user_pref("webgl.force-enabled",true);user_pref("media.volume_scale","0.0");\n');
const env = { PATH: process.env.PATH, HOME: home, DISPLAY: ':91', LANG: 'C.UTF-8', XDG_RUNTIME_DIR: home, MOZ_ENABLE_WAYLAND: '0', LIBGL_ALWAYS_SOFTWARE: '1' };
const kids = []; const run = (c, a) => { const k = spawn(c, a, { env, stdio: 'ignore' }); kids.push(k); return k; };
const end = () => { for (const k of kids.reverse()) k.kill(); process.exit(); }; setTimeout(() => { console.log('time out'); end(); }, 95000);
run('Xvfb', [':91', '-screen', '0', '800x560x24']); await sleep(1000);
run('awesome', ['-c', '/etc/xdg/awesome/rc.lua']); await sleep(1500);
run('firefox', ['--no-remote', '--profile', home + '/p', '--width', '780', '--height', '510', '--remote-debugging-port=9555', 'http://localhost:8099/']);
let ws; for (let i = 0; i < 60; i++) { await sleep(400); try { ws = new WebSocket('ws://127.0.0.1:9555/session'); await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; }); break; } catch { ws = null; } }
if (!ws) { console.log('no BiDi'); end(); }
let id = 0; const wait = {}; ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id) wait[d.id]?.(d); };
const cmd = (method, params) => new Promise((r) => { wait[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
await cmd('session.new', { capabilities: {} });
const ctx = (await cmd('browsingContext.getTree', {})).result.contexts.find((c) => c.url.includes('8099')).context;
const js = async (e) => (await cmd('script.evaluate', { expression: e, target: { context: ctx }, awaitPromise: false })).result?.result?.value;
const x = (a) => execSync('xdotool ' + a, { env }).toString().trim();
for (let i = 0; i < 100 && !(await js('window.bz_ready')); i++) await sleep(300);
const gd = async (code) => { await js(`window.bz_out=null;window.bz_cmd=${JSON.stringify(code)};1`); for (let t = 0; t < 150; t++) { await sleep(100); const o = await js('window.bz_out'); if (o != null) return o; } return 'TIMEOUT'; };
const state = async (n) => console.log(n, await js('JSON.stringify({fs:document.fullscreenElement?.tagName||null,lock:document.pointerLockElement?.tagName||null,inner:innerWidth+"x"+innerHeight,focus:document.hasFocus(),kbd:!!navigator.keyboard})'), 'paused', await gd('return tree.paused'));
for (const w of x('search --onlyvisible --class firefox').split('\n')) { try { x('windowsize '+w+' 760 520'); x('windowmove '+w+' 10 25'); } catch {} } await sleep(2500);
await state('menu'); execSync(`import -window root ${A}/out/ff0.png`, { env });
const find = (t) => gd(`for b in tree.root.find_children("*","Button",true,false):;	if b.is_visible_in_tree() and "${t}" in b.text:;		var r=tree.root.get_final_transform()*b.get_global_rect().get_center();		return "%d,%d" % [r.x,r.y];return "none"`);
for (const t of ['SKIRMISH', 'START MATCH']) { const at = await find(t); const [bx, by] = at.split(',').map(Number);
  const [ox, oy] = JSON.parse(await js('JSON.stringify([mozInnerScreenX,mozInnerScreenY])')); const X = Math.round(bx + ox), Y = Math.round(by + oy); console.log(t, at, 'screen', X, Y);
  x(`mousemove ${X} ${Y}`); await sleep(700); x('mousedown 1'); await sleep(150); x('mouseup 1'); await sleep(2500); }
await sleep(5000); await state('match'); execSync(`import -window root ${A}/out/ff1.png`, { env });
if (!(await js('!!document.pointerLockElement'))) { x('mousemove 400 300'); x('mousedown 1'); await sleep(150); x('mouseup 1'); await sleep(3000); await state('clicked in match'); }

x('key Escape'); await sleep(2500); await state('Esc'); execSync(`import -window root ${A}/out/ff2.png`, { env });
x('key Escape'); await sleep(2500); await state('Esc again'); end();
