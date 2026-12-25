// run.mjs — banco de pruebas de DUST 128 sobre el emulador z80.mjs
import fs from 'fs';
import { M, png } from './z80.mjs';

const base = new URL('../build/', import.meta.url);
const sym = JSON.parse(fs.readFileSync(new URL('sym.json', base)));
const img = fs.readFileSync(new URL('dust128.bin', base));

const m = new M();
img.forEach((v, i) => m.wr(0x8000 + i, v));
m.pc = sym.START;
m.sp = 0xF800;

const KMAP = { Q: [2, 0], E: [2, 2], A: [1, 0], P: [5, 0], O: [5, 1],
  '1': [3, 0], '2': [3, 1], '3': [3, 2], '4': [3, 3], '5': [3, 4],
  SPACE: [7, 0], ENTER: [6, 0] };
let held = new Set();
m.keys = r => { let v = 255; for (const k of held) { const [row, bit] = KMAP[k]; if (row === r) v &= ~(1 << bit); } return v; };

const rd = a => m.rd(a), rw = a => m.rw(a);
const w = (a, v) => m.wr(a, v);
function frame() { const end = m.t + 140000; while (m.t < end) m.step(); }
function run(n) { for (let i = 0; i < n; i++) frame(); }
function until(pred, max = 400) { for (let i = 0; i < max; i++) { if (pred()) return i; frame(); } return -1; }
function state() {
  const o = {};
  for (const k of ['gstate', 'fase', 'php', 'parm', 'px', 'py', 'pdir', 'pweap', 'pak',
    'pdeag', 'phumo', 'pflash', 'pfrag', 'pplant', 'pdead', 'pblind', 'nivel', 'kills',
    'eframe', 'tscr', 'phelm']) o[k] = rd(sym[k]);
  o.score = rw(sym.score); o.btime = rw(sym.btime);
  o.bots = [1, 2, 3].map(s => { const b = sym.EBOT + (s - 1) * 32; return [rd(b + 8), rd(b + 5), rd(b + 6), rd(b + 7), rd(b), rd(b + 1), rd(b + 10)]; });
  return o;
}
const outDir = new URL('shots/', base);
fs.mkdirSync(outDir, { recursive: true });
function shot(name) { png(m, new URL(name, outDir).pathname, 2); }
const S = st => JSON.stringify(st);

function boot() {
  held = new Set();
  const n = until(() => rd(sym.tscr) === 1, 200);
  if (n < 0) throw new Error('titulo no aparece');
  held = new Set(['SPACE']); run(2); held = new Set();
  const k = until(() => rd(sym.gstate) === 1, 200);
  if (k < 0) throw new Error('no arranca la partida');
  return n + k;
}

const scen = process.argv[2] || 'play';
try {
  if (scen === 'play') {
    console.log('frames hasta jugar:', boot(), S(state()));
    shot('p1_inicio.png');
    held = new Set(['P']); run(20); held = new Set();
    console.log('mover 20f:', S(state()));
    held = new Set(['SPACE']); run(6); held = new Set();
    console.log('disparar AK:', S(state()));
    shot('p2_mover_disparar.png');
    held = new Set(['2']); run(2); held = new Set();
    held = new Set(['SPACE']); run(4); held = new Set(); run(10);
    console.log('DGL:', S(state()));
    shot('p3_dgl.png');
  } else if (scen === 'bots') {
    boot();
    for (let i = 0; i < 10; i++) { run(20); const st = state(); console.log('t' + i * 20, JSON.stringify(st.bots), 'php', st.php, 'pdead', st.pdead, 'gstate', st.gstate, 'fase', st.fase); }
    shot('b_bots.png');
  } else if (scen === 'bomb') {
    boot();
    w(sym.px, 20 * 8 + 4); w(sym.py, 2 * 8 + 4);
    run(2);
    console.log('en zona A:', S(state()));
    held = new Set(['E']);
    const n = until(() => rd(sym.fase) === 1, 200);
    held = new Set();
    console.log('plantado tras', n, 'frames:', S(state()));
    shot('x1_plantada.png');
    run(20); console.log('+20:', S(state()));
    shot('x2_defensa.png');
    for (let i = 0; i < 8; i++) { run(40); const st = state(); console.log('def', i, 'fase', st.fase, 'btime', st.btime, 'gstate', st.gstate, 'php', st.php, 'parm', st.parm, 'kills', st.kills, 'bots', JSON.stringify(st.bots)); }
    shot('x3_defensa.png');
  } else if (scen === 'win') {
    boot();
    w(sym.px, 20 * 8 + 4); w(sym.py, 2 * 8 + 4);
    run(2); held = new Set(['E']);
    until(() => rd(sym.fase) === 1, 300); held = new Set();
    console.log('plantada', S(state()));
    w(sym.btime, 3); w(sym.btime + 1, 0);
    const n = until(() => rd(sym.gstate) === 2, 100);
    console.log('gstate=2 tras', n, S(state()));
    shot('w1_victoria.png');
    const k = until(() => rd(sym.gstate) === 1, 300);
    console.log('ronda siguiente tras', k, S(state()));
    shot('w2_ronda2.png');
  } else if (scen === 'lose') {
    boot();
    w(sym.px, 20 * 8 + 4); w(sym.py, 2 * 8 + 4);
    run(2); held = new Set(['E']);
    until(() => rd(sym.fase) === 1, 300); held = new Set();
    w(sym.btime, 1200); w(sym.btime + 1, 0);
    const n = until(() => rd(sym.fase) === 3 || rd(sym.gstate) === 3, 800);
    console.log('desactivada tras', n, 'frames:', S(state()));
    shot('l1_desactivada.png');
    const k = until(() => rd(sym.gstate) === 4, 300);
    console.log('game over tras', k, S(state()));
    shot('l2_gameover.png');
  }
} catch (e) {
  console.log('EXCEPCION:', e && e.message, 'pc=', m.pc.toString(16), 't=', m.t);
  console.log('estado', S(state()));
}
