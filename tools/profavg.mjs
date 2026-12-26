// Coste medio por etiqueta a lo largo de N fotogramas de partida real (bot).
import fs from 'fs';
import { M } from './z80.mjs';
const base = new URL('../build/', import.meta.url);
const sym = JSON.parse(fs.readFileSync(new URL('fpsym.json', base)));
const img = fs.readFileSync(new URL('dustfp.bin', base));
const m = new M(); img.forEach((v, i) => m.wr(0x8000 + i, v)); m.pc = 0x8000; m.sp = 0xF800;
const KMAP = { Q: [2, 0], A: [1, 0], O: [5, 1], P: [5, 0], SPACE: [7, 0] };
const held = new Set();
m.keys = r => { let v = 255; for (const k of held) { const [row, bit] = KMAP[k]; if (row === r) v &= ~(1 << bit); } return v; };
const labs = Object.entries(sym).filter(([k, v]) => v >= 0x8000 && v < 0xC000).sort((a, b) => a[1] - b[1]);
function owner(pc) { let r = '?'; for (const [k, v] of labs) { if (v <= pc) r = k; else break; } return r; }
let tracing = false;
const acc = {};
const origStep = m.step.bind(m);
let prev = 0;
m.step = function () { if (tracing) { const o = owner(this.pc); const t = this.t; origStep(); acc[o] = (acc[o] || 0) + (this.t - t); } else origStep(); };

while (m.pc !== sym.MAIN) m.step();
held.add('SPACE'); m.step(); while (m.pc !== sym.MAIN) m.step(); held.clear(); m.step(); while (m.pc !== sym.MAIN) m.step();
const F0 = Number(process.argv[2] || 100), NF = Number(process.argv[3] || 60);
let frames = 0, tt = 0, nvis = 0, nviv = 0;
while (m.rd(sym.state) === 1 && frames < F0 + NF) {
  const ss = [0, 1, 2, 3].map(i => { const b = sym.slots + i * 12; return { t: m.rd(b), c: m.rd(b + 6), top: m.rd(b + 7), bot: m.rd(b + 8) }; });
  const alin = ss.find(s => s.t && (s.c === 15 || s.c === 16) && s.top <= 88 && s.bot > 88);
  held.clear(); if (alin) held.add('SPACE'); else held.add('P');
  tracing = frames >= F0;
  const t0 = m.t; m.step(); const dt = m.t - t0;
  while (m.pc !== sym.MAIN && m.t !== 0) { const t1 = m.t; m.step(); if (m.pc === sym.MAIN) break; }
  if (frames >= F0) { tt += m.t - t0; nvis += ss.filter(s => s.t).length; }
  frames++;
}
tracing = false;
console.log('fotogramas perfilados', NF, 'T medio', Math.round(tt / NF), 'vivos medios', (nvis / NF).toFixed(1));
for (const [k, v] of Object.entries(acc).sort((a, b) => b[1] - a[1]).slice(0, 25))
  console.log(k.padEnd(14), String(Math.round(v / NF)).padStart(7), (100 * v / tt).toFixed(1) + '%');
