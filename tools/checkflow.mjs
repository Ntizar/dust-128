// Recorre: ronda completa -> pantalla final -> SPACE -> titulo -> SPACE -> nueva ronda
import fs from 'fs';
import { M } from './z80.mjs';
const base = new URL('../build/', import.meta.url);
const sym = JSON.parse(fs.readFileSync(new URL('fpsym.json', base)));
const img = fs.readFileSync(new URL('dustfp.bin', base));
const m = new M(); img.forEach((v,i)=>m.wr(0x8000+i,v)); m.pc=0x8000; m.sp=0xF800;
const KMAP={SPACE:[7,0],P:[5,0]}; let held=new Set();
m.keys = r => { let v=255; for(const k of held){const [row,bit]=KMAP[k]; if(row===r) v&=~(1<<bit);} return v; };
function oneLoop(){ m.step(); let n=0; while(m.pc!==sym.MAIN && n<4000000){m.step(); n++;} }
while(m.pc!==sym.MAIN){ m.step(); }
const st=()=>m.rd(sym.state);
held=new Set(['SPACE']); oneLoop(); held.clear(); oneLoop();
console.log('tras SPACE en titulo: state', st());
let f=0, premios=0, estrellas=0, scoreAnt=0;
while(st()===1 && f<1500){
  if (f===700) { m.wr(sym.timef, 20); m.wr(sym.timef+1, 0); }      // forzar el final de ronda
  if (f>=700) { held.clear(); held.add('P'); oneLoop(); f++; continue; }
  const ss=[0,1,2,3].map(i=>{const b=sym.slots+i*12; return {t:m.rd(b),c:m.rd(b+6),top:m.rd(b+7),bot:m.rd(b+8)};});
  if (ss.some(s=>s.t===3)) { estrellas++; }
  const alin = ss.find(s=>s.t && (s.c===15||s.c===16) && s.top<=88 && s.bot>88);
  held.clear(); if(alin) held.add('SPACE'); else held.add('P');
  oneLoop(); f++;
  const sc=m.rw(sym.score);
  if (sc-scoreAnt >= 250) premios++;
  scoreAnt=sc;
}
console.log('ronda: frames', f, 'state', st(), 'score', m.rw(sym.score), 'kills', m.rd(sym.kills), 'premios+', premios, 'frames con estrella', estrellas, 'best', m.rw(sym.best));
// pantalla final -> SPACE -> titulo?
held=new Set(['SPACE']); oneLoop(); held.clear(); oneLoop();
console.log('tras SPACE en final: state', st(), 'score', m.rw(sym.score), 'kills', m.rd(sym.kills));
held=new Set(['SPACE']); oneLoop(); held.clear(); oneLoop();
console.log('tras SPACE en titulo: state', st(), 'kills', m.rd(sym.kills), 'timef', m.rw(sym.timef));
