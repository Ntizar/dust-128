import fs from 'fs';
import { M } from './z80.mjs';
const base = new URL('../build/', import.meta.url);
const sym = JSON.parse(fs.readFileSync(new URL('fpsym.json', base)));
const img = fs.readFileSync(new URL('dustfp.bin', base));
const m = new M(); img.forEach((v,i)=>m.wr(0x8000+i,v)); m.pc=0x8000; m.sp=0xF800;
const rd=a=>m.rd(a);
function oneLoop(){ m.step(); let n=0; while(m.pc!==sym.MAIN && n<4000000){m.step(); n++;} }
// mapa etiqueta -> rangos: ordenar direcciones de codigo
const labs = Object.entries(sym).filter(([k,v])=>v>=0x8000 && v<0xC000).sort((a,b)=>a[1]-b[1]);
function owner(pc){ let lo=labs[0]; if(pc<labs[0][1]) return '?'; let r='?'; for(const [k,v] of labs){ if(v<=pc) r=k; else break; } return r; }
while(m.pc!==sym.MAIN){ m.step(); }
const KMAP={SPACE:[7,0]}; let held=new Set();
m.keys = r => { let v=255; for(const k of held){const [row,bit]=KMAP[k]; if(row===r) v&=~(1<<bit);} return v; };
held=new Set(['SPACE']); oneLoop(); oneLoop(); held=new Set(); oneLoop();
// perfilar un fotograma completo
const acc={}; const t0=m.t; let prev=m.t; let n=0;
m.step(); n++;
while(m.pc!==sym.MAIN && n<4000000){
  const o=owner(m.pc); const dt=m.t-prev; acc[o]=(acc[o]||0)+dt; prev=m.t; m.step(); n++;
}
acc['(total)']=m.t-t0;
const ent=Object.entries(acc).sort((a,b)=>b[1]-a[1]);
for(const [k,v] of ent.slice(0,25)) console.log(k.padEnd(14), String(v).padStart(9), (100*v/acc['(total)']).toFixed(1)+'%');
