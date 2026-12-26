// runfp.mjs — banco de pruebas de DUST 128 FP sobre el emulador z80.mjs
import fs from 'fs';
import { M, png } from './z80.mjs';

const base = new URL('../build/', import.meta.url);
const sym = JSON.parse(fs.readFileSync(new URL('fpsym.json', base)));
const img = fs.readFileSync(new URL('dustfp.bin', base));

const m = new M();
img.forEach((v, i) => m.wr(0x8000 + i, v));
// memoria de datos 0xC000.. : el bin la incluye al final
m.pc = 0x8000;
m.sp = 0xF800;

const KMAP = { Q: [2, 0], A: [1, 0], P: [5, 0], O: [5, 1], SPACE: [7, 0] };
let held = new Set();
m.keys = r => { let v = 255; for (const k of held) { const [row, bit] = KMAP[k]; if (row === r) v &= ~(1 << bit); } return v; };

const rd = a => m.rd(a), rw = a => m.rw(a);

function frame() { const end = m.t + 140000; while (m.t < end) m.step(); }

// corre hasta que pc vuelva a MAIN: un fotograma completo
function oneLoop(max = 4000000) {
  const t0 = m.t;
  let n = 0;
  m.step();
  while (m.pc !== sym.MAIN && n < max) { m.step(); n++; }
  return m.t - t0;
}
function run(n) { for (let i = 0; i < n; i++) oneLoop(); }

const outDir = new URL('shots/', base);
fs.mkdirSync(outDir, { recursive: true });
function shot(name) { png(m, new URL(name, outDir).pathname, 2); }

function estado() {
  return {
    pc: m.pc.toString(16), state: rd(sym.state), dir: rd(sym.dir), pitch: rd(sym.pitch),
    score: rw(sym.score), kills: rd(sym.kills), combo: rd(sym.combo), timef: rw(sym.timef),
    slots: [0, 1, 2, 3].map(i => {
      const b = sym.slots + i * 12;
      return [rd(b + 0), rd(b + 1), rd(b + 2), rd(b + 3), rd(b + 6), rd(b + 7), rd(b + 8)];
    }),
    ay: Array.from(m.ay.slice(0, 9)).join(','),
  };
}

const scen = process.argv[2] || 'title';
try {
  // ---- arranque hasta el primer MAIN
  let n = 0;
  while (m.pc !== sym.MAIN && n < 50000000) { m.step(); n++; }
  console.log('pasos hasta MAIN:', n, 'T=', m.t);
  shot('fp_title.png');
  console.log('titulo:', JSON.stringify(estado()));

  if (scen !== 'title') {
    held = new Set(['SPACE']);
    oneLoop(); oneLoop();
    held = new Set();
    oneLoop();
    console.log('tras SPACE:', JSON.stringify(estado()));
    // medir 4 fotogramas
    const ts = [];
    for (let i = 0; i < 4; i++) ts.push(oneLoop());
    console.log('T por fotograma:', ts.join(' '), '=> fps aprox', (3500000 / (ts.reduce((a, b) => a + b, 0) / ts.length)).toFixed(1));
    shot('fp_play0.png');
    console.log('juego:', JSON.stringify(estado()));
    // girar
    held = new Set(['P']); run(20); held = new Set();
    shot('fp_turn.png');
    console.log('girado:', JSON.stringify(estado()));
    held = new Set(['O']); run(20); held = new Set();
    // mirar arriba/abajo
    held = new Set(['Q']); run(8); held = new Set();
    shot('fp_up.png');
    held = new Set(['A']); run(16); held = new Set();
    shot('fp_down.png');
    held = new Set(['Q']); run(8); held = new Set();
    // disparar
    held = new Set(['SPACE']); run(3); held = new Set(); run(2);
    console.log('disparo:', JSON.stringify(estado()));
    shot('fp_shoot.png');
    // esperar a que haya objetivos
    run(40);
    console.log('40f:', JSON.stringify(estado()));
    shot('fp_40f.png');
    run(60);
    console.log('100f:', JSON.stringify(estado()));
    shot('fp_100f.png');
  }
} catch (e) {
  console.error('ERROR', e);
  process.exit(1);
}
