import { open, sleep } from './web.mjs';
import { spawn } from 'node:child_process';
import { readFileSync, writeFileSync, mkdirSync, rmSync, existsSync } from 'node:fs';
const A = process.env.HOME + '/.cache/bztop-agent'; const kind = process.argv[2], mode = process.argv[3], port = kind === 'ww' ? 9511 : 9521;
const t0 = Date.now(), log = (...a) => console.log(kind, ((Date.now() - t0) / 1000).toFixed(0) + 's', ...a);
const HOOK = 'var s=NetSession.ensure(tree);s.set_meta("code","");s.code_ready.connect(func(c): s.set_meta("code",c));';
const code = async (p) => { for (let i = 0; i < 60; i++) { const c = await p.gd('return NetSession.of(tree).get_meta("code","")'); if (c && c.length > 50 && c !== 'TIMEOUT') return c; await sleep(400); } };
const STATE = 'var y=NetSync.of(tree);return JSON.stringify(y.debug_status()) if y else str(tree.current_scene.scene_file_path)+" state "+str(NetSession.of(tree).state)';
const START = mode === 'coop' ? 's.start_endless(9)' : 's.start_match("res://world/map_01.tscn")';
const g = await open(kind + 'g', port + 1);
let desk;
if (kind === 'ww') {
  const h = await open(kind + 'h', port);
  await h.gd('var s=NetSession.ensure(tree)'); await sleep(500); await h.gd(HOOK + 's.host()'); const offer = await code(h); log('offer', offer?.length);
  await g.gd('var s=NetSession.ensure(tree)'); await sleep(500); await g.gd(HOOK + `s.join("${offer}")`); const ans = await code(g); log('answer', ans?.length);
  await h.gd(`NetSession.of(tree).accept("${ans}")`); await sleep(4000); log('state', await h.gd(STATE), await g.gd(STATE));
  await h.gd('var s=NetSession.of(tree);' + START); await sleep(12000);
  log('HOST', await h.gd(STATE)); log('GUEST', await g.gd(STATE)); await sleep(3000); log('GUEST later', await g.gd(STATE)); await g.shot('web_guest'); h.close();
} else {
  const d = `${A}/net_dw`; rmSync(d, { recursive: true, force: true }); mkdirSync(d, { recursive: true }); const home = `${A}/sims/h_dw`; mkdirSync(home, { recursive: true });
  desk = spawn('timeout', ['70', 'godot', '--headless', '--path', '.', '--', `--net-host=${d}`, mode === 'coop' ? '--net-endless=9' : '--net-start=res://world/map_01.tscn'], { cwd: `${A}/copy`, env: { ...process.env, HOME: home, XDG_DATA_HOME: home, XDG_CONFIG_HOME: home }, stdio: 'ignore' });
  for (let i = 0; i < 80 && !existsSync(d + '/offer.txt'); i++) await sleep(250); await sleep(300);
  const offer = readFileSync(d + '/offer.txt', 'utf8').trim(); log('offer', offer.length);
  await g.gd('var s=NetSession.ensure(tree)'); await sleep(500); await g.gd(HOOK + `s.join("${offer}")`); const ans = await code(g); log('answer', ans?.length); writeFileSync(d + '/answer.txt', ans);
  await sleep(14000); log('GUEST', await g.gd(STATE)); await sleep(2000); log('HOST', readFileSync(d + '/sync_host.txt', 'utf8')); log('GUEST later', await g.gd(STATE)); desk.kill();
}
g.close(); process.exit();
