import { spawn } from 'node:child_process';
import { writeFileSync, mkdirSync, rmSync } from 'node:fs';
const A = process.env.HOME + '/.cache/bztop-agent';
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
export async function open(name, port, w = 640, h = 443) {
  const home = `${A}/chr_${name}`; rmSync(home, { recursive: true, force: true }); mkdirSync(home, { recursive: true });
  const env = { ...process.env, HOME: home }; 
  const ch = spawn('chromium', ['--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${home}/p`, '--no-first-run', '--mute-audio', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', `--window-size=${w},${h}`, '--disable-background-timer-throttling', '--disable-renderer-backgrounding', 'http://localhost:8099/'], { env, stdio: 'ignore' });
  let ws; for (let i = 0; i < 60 && !ws; i++) { await sleep(250); try { ws = new WebSocket((await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((p) => p.type === 'page').webSocketDebuggerUrl); } catch {} }
  await new Promise((r) => (ws.onopen = r));
  let id = 0; const wait = {}, logs = [];
  ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id) wait[d.id]?.(d.result); else if (d.method === 'Runtime.consoleAPICalled') logs.push(d.params.args.map((a) => a.value ?? a.description).join(' ').slice(0, 200)); };
  const cdp = (method, params = {}) => new Promise((r) => { wait[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
  await cdp('Runtime.enable');
  const js = async (e) => (await cdp('Runtime.evaluate', { expression: e, returnByValue: true })).result?.value;
  for (let i = 0; i < 160 && !(await js('window.bz_ready')); i++) await sleep(250);
  const gd = async (code, ms = 20000) => { await js(`window.bz_out=null;window.bz_cmd=${JSON.stringify(code)}`); for (let t = 0; t < ms; t += 100) { await sleep(100); const o = await js('window.bz_out'); if (o != null) return o; } return 'TIMEOUT'; };
  const shot = async (n) => writeFileSync(`${A}/out/${n}.png`, Buffer.from((await cdp('Page.captureScreenshot')).data, 'base64'));
  return { cdp, js, gd, shot, logs, close: () => ch.kill() };
}
