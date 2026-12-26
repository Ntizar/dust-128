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
held=new Set(['SPACE']); oneLoop(); held.clear(); oneLoop();
let f=0, vistos=new Set(), tfAnt=m.rw(sym.timef), informado=false;
while(m.rd(sym.state)===1 && f<1500){
  const ss=[0,1,2,3].map(i=>{const b=sym.slots+i*12; return {t:m.rd(b),c:m.rd(b+6),top:m.rd(b+7),bot:m.rd(b+8),el:m.rd(b+3),life:m.rw(b+4)};});
  const alin = ss.find(s=>s.t && (s.c===15||s.c===16) && s.top<=88 && s.bot>88);
  held.clear(); if(alin) held.add('SPACE'); else held.add('P');
  oneLoop(); f++;
  const tf=m.rw(sym.timef);
  if (tf > tfAnt + 1) console.log('f',f,'timef +', tf-tfAnt, 'score', m.rw(sym.score), 'kills', m.rd(sym.kills));
  tfAnt=tf;
  ss.forEach((s,i)=>{ if(s.t===3 && !vistos.has(i)) { vistos.add(i); console.log('f',f,'estrella slot',i,'col',s.c,'top',s.top,'bot',s.bot,'el',s.el); } if(s.t!==3) vistos.delete(i); });
}
console.log('fin f', f, 'score', m.rw(sym.score), 'kills', m.rd(sym.kills));
