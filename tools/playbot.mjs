// Bot que juega una ronda completa a DUST 128 FP y reporta métricas.
// Uso: node tools/playbot.mjs [techo_fotogramas] [estrategia]
import fs from 'fs';
import { M } from './z80.mjs';

const base = new URL('../build/', import.meta.url);
const sym = JSON.parse(fs.readFileSync(new URL('fpsym.json', base)));
const img = fs.readFileSync(new URL('dustfp.bin', base));
const m = new M(); img.forEach((v, i) => m.wr(0x8000 + i, v)); m.pc = 0x8000; m.sp = 0xF800;
const rd = a => m.rd(a), rw = a => m.rw(a), wr = (a, v) => m.wr(a, v);

// teclado: fila r activa = bit r del byte alto a 0
const KMAP = { Q: [2, 0], A: [1, 0], O: [5, 1], P: [5, 0], SPACE: [7, 0] };
const held = new Set();
m.keys = r => { let v = 255; for (const k of held) { const [row, bit] = KMAP[k]; if (row === r) v &= ~(1 << bit); } return v; };

function oneLoop() { m.step(); let n = 0; while (m.pc !== sym.MAIN && n < 4000000) { m.step(); n++; } }

while (m.pc !== sym.MAIN) m.step();

const MAXF = Number(process.argv[2] || 1100);
const modo = process.argv[3] || 'humano';   // humano | holgazan | campeon

// arrancar partida
held.add('SPACE'); oneLoop(); held.clear(); oneLoop();

const slots = () => [0, 1, 2, 3].map(i => {
  const b = sym.slots + i * 12;
  return { tipo: rd(b), x: rd(b + 1), y: rd(b + 2), el: rd(b + 3), life: rw(b + 4),
           col: rd(b + 6), top: rd(b + 7), bot: rd(b + 8), head: rd(b + 9), dep: rd(b + 10) };
});

let frames = 0, shots = 0, hits = 0, score0 = rw(sym.score);
let prevScore = score0, prevFc = rd(sym.firecd);
let vacias = 0, enVista = 0, alineado = 0, primero = null;
const tiros = []; let esc = 0, prevKills = rd(sym.kills);
let vidasAlVer = [];            // vidas restantes la primera vez que se ve un objetivo
const yaVisto = new Set();
let framesSinObjetivo = 0, rachaVacio = 0, rachaVacioMax = 0;
let histVivos = [0,0,0,0,0], tTotal = 0, tMax = 0, vistas = [];

while (rd(sym.state) === 1 && frames < MAXF) {
  const ss = slots();
  const alin = ss.find(s => s.tipo && (s.col === 15 || s.col === 16) && s.top <= 88 && s.bot > 88);
  const vista = ss.filter(s => s.tipo && s.col < 32);
  if (vista.length) enVista++; else { vacias++; rachaVacio++; if (rachaVacio > rachaVacioMax) rachaVacioMax = rachaVacio; }
  if (rachaVacio === 0) rachaVacio = 0; else if (vista.length) rachaVacio = 0;
  if (alin) alineado++;

  // marcar vida al primer avistamiento
  ss.forEach((s, i) => { if (s.tipo && s.col < 32 && !yaVisto.has(i)) { yaVisto.add(i); vidasAlVer.push(s.life); } });
  ss.forEach((s, i) => { if (!s.tipo) yaVisto.delete(i); });

  held.clear();
  if (alin) {
    held.add('SPACE');
    if (primero === null) primero = frames;
  } else if (modo !== 'holgazan') {
    held.add('P');   // barrer a la derecha
  }
  const t0 = m.t; oneLoop(); const dt = m.t - t0; tTotal += dt; if (dt > tMax) tMax = dt; frames++;

  histVivos[ss.filter(s=>s.tipo).length]++;
  vistas.push(ss.filter(s=>s.tipo && s.col < 32).length);
  const sc = rw(sym.score);
  if (sc !== prevScore) { hits++; esc = 0; } else esc++;
  prevScore = sc;
  const fc = rd(sym.firecd);
  if (fc === 5 && prevFc !== 5) shots++;
  prevFc = fc;
  if (rd(sym.kills) !== prevKills) { prevKills = rd(sym.kills); }
}
held.clear();

const fin = { frames, segundos: +(frames / 16).toFixed(1), score: rw(sym.score), kills: rd(sym.kills),
  shots, hits, precision: shots ? +(100 * hits / shots).toFixed(0) : 0,
  vacias: +(100 * vacias / frames).toFixed(0), enVista: +(100 * enVista / frames).toFixed(0),
  alineado: +(100 * alineado / frames).toFixed(0), primerAlineado_frame: primero,
  rachaVacioMax: rachaVacioMax, vidaMediaAlVer: vidasAlVer.length ? +(vidasAlVer.reduce((a, b) => a + b, 0) / vidasAlVer.length / 16).toFixed(1) : null,
  avistamientos: vidasAlVer.length, histVivos, tMedio: Math.round(tTotal/frames), tMax, state: rd(sym.state), best: rw(sym.best) };
console.log(JSON.stringify(fin));
