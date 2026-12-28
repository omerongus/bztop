import { open, sleep } from './web.mjs';
const p = await open('perf', 9531);
await p.gd('var n=load("res://perfw.gd").new();n.set_meta("mode","' + process.argv[2] + '");tree.root.add_child(n);RenderingServer.render_loop_enabled=false');
for (let i = 0; i < 110; i++) { await sleep(500); if (p.logs.some((l) => l.includes('PERFDONE'))) break; }
console.log(p.logs.filter((l) => /RESULT|rror/.test(l)).join('\n') || p.logs.slice(-3)); p.close(); process.exit();
