// Busca el fotograma más caro de una ronda y lo perfila.
import fs from 'fs';
import { M } from './z80.mjs';
const base = new URL('../build/', import.meta.url);
const sym = JSON.parse(fs.readFileSync(new URL('fpsym.json', base)));
const img = fs.readFileSync(new URL('dustfp.bin', base));
const rd0 = (m, a) => m.rd(a);

function nuevo() {
  const m = new M(); img.forEach((v, i) => m.wr(0x8000 + i, v)); m.pc = 0x8000; m.sp = 0xF800;
  const KMAP = { Q: [2, 0], A: [1, 0], O: [5, 1], P: [5, 0], SPACE: [7, 0] };
  const held = new Set();
  m.keys = r => { let v = 255; for (const k of held) { const [row, bit] = KMAP[k]; if (row === r) v &= ~(1 << bit); } return v; };
  const oneLoop = () => { m.step(); let n = 0; while (m.pc !== sym.MAIN && n < 4000000) { m.step(); n++; } };
  return { m, held, oneLoop };
}

// 1) ronda con el bot: apuntar el coste de cada fotograma
const A = nuevo();
while (A.m.pc !== sym.MAIN) A.m.step();
A.held.add('SPACE'); A.oneLoop(); A.held.clear(); A.oneLoop();
const costes = [];
while (rd0(A.m, sym.state) === 1 && costes.length < 1100) {
  const ss = [0, 1, 2, 3].map(i => { const b = sym.slots + i * 12; return { t: A.m.rd(b), c: A.m.rd(b + 6), top: A.m.rd(b + 7), bot: A.m.rd(b + 8) }; });
  const alin = ss.find(s => s.t && (s.c === 15 || s.c === 16) && s.top <= 88 && s.bot > 88);
  A.held.clear(); if (alin) A.held.add('SPACE'); else A.held.add('P');
  const t0 = A.m.t; A.oneLoop();
  costes.push({ f: costes.length, dt: A.m.t - t0, vivos: ss.filter(s => s.t).length, visibles: ss.filter(s => s.t && s.c < 32).length,
                dir: A.m.rd(sym.dir), alin: !!alin });
}
const peor = costes.reduce((a, b) => b.dt > a.dt ? b : a);
console.log('fotogramas', costes.length, 'coste medio', Math.round(costes.reduce((a, b) => a + b.dt, 0) / costes.length),
  'max', peor.dt, 'en', JSON.stringify(peor));
const orden = [...costes].sort((a, b) => b.dt - a.dt).slice(0, 8).map(c => `f${c.f}:${c.dt}(${c.vivos}v/${c.visibles}V,d${c.dir})`);
console.log('peores:', orden.join(' '));

// 2) repetir hasta el peor fotograma y perfilarlo
const B = nuevo();
while (B.m.pc !== sym.MAIN) B.m.step();
B.held.add('SPACE'); B.oneLoop(); B.held.clear(); B.oneLoop();
const labs = Object.entries(sym).filter(([k, v]) => v >= 0x8000 && v < 0xC000).sort((a, b) => a[1] - b[1]);
function owner(pc) { let r = '?'; for (const [k, v] of labs) { if (v <= pc) r = k; else break; } return r; }
for (let f = 0; f < peor.f; f++) {
  const ss = [0, 1, 2, 3].map(i => { const b = sym.slots + i * 12; return { t: B.m.rd(b), c: B.m.rd(b + 6), top: B.m.rd(b + 7), bot: B.m.rd(b + 8) }; });
  const alin = ss.find(s => s.t && (s.c === 15 || s.c === 16) && s.top <= 88 && s.bot > 88);
  B.held.clear(); if (alin) B.held.add('SPACE'); else B.held.add('P');
  B.oneLoop();
}
const ss = [0, 1, 2, 3].map(i => { const b = sym.slots + i * 12; return { t: B.m.rd(b), c: B.m.rd(b + 6), top: B.m.rd(b + 7), bot: B.m.rd(b + 8) }; });
const alin = ss.find(s => s.t && (s.c === 15 || s.c === 16) && s.top <= 88 && s.bot > 88);
B.held.clear(); if (alin) B.held.add('SPACE'); else B.held.add('P');
const acc = {}; const t0 = B.m.t; let prev = B.m.t, n = 0;
B.m.step(); n++;
while (B.m.pc !== sym.MAIN && n < 4000000) {
  const o = owner(B.m.pc); const dt = B.m.t - prev; acc[o] = (acc[o] || 0) + dt; prev = B.m.t; B.m.step(); n++;
}
acc['(total)'] = B.m.t - t0;
console.log('perfil del peor:', JSON.stringify(ss), 'alu', !!alin);
for (const [k, v] of Object.entries(acc).sort((a, b) => b[1] - a[1]).slice(0, 24))
  console.log(k.padEnd(14), String(v).padStart(8), (100 * v / acc['(total)']).toFixed(1) + '%');
