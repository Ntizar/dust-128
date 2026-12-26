import fs from 'fs';
import { M, png } from './z80.mjs';
const base = new URL('../build/', import.meta.url);
const sym = JSON.parse(fs.readFileSync(new URL('fpsym.json', base)));
const img = fs.readFileSync(new URL('dustfp.bin', base));
const m = new M(); img.forEach((v,i)=>m.wr(0x8000+i,v)); m.pc=0x8000; m.sp=0xF800;
const KMAP={SPACE:[7,0],P:[5,0]}; let held=new Set();
m.keys = r => { let v=255; for(const k of held){const [row,bit]=KMAP[k]; if(row===r) v&=~(1<<bit);} return v; };
function oneLoop(){ m.step(); let n=0; while(m.pc!==sym.MAIN && n<4000000){m.step(); n++;} }
while(m.pc!==sym.MAIN){ m.step(); }
held=new Set(['SPACE']); oneLoop(); held=new Set(); oneLoop();
let f=0, n=0, ultimo=null;
while(m.rd(sym.state)===1 && f<1200 && n<4){
  const ss=[0,1,2,3].map(i=>{const b=sym.slots+i*12; return {t:m.rd(b),c:m.rd(b+6),top:m.rd(b+7),bot:m.rd(b+8)};});
  const vis = ss.filter(s=>s.t && s.c<32);
  held.clear(); held.add('P');   // solo girar: no disparamos, para ver objetivos
  oneLoop(); f++;
  const ss2=[0,1,2,3].map(i=>{const b=sym.slots+i*12; return {t:m.rd(b),c:m.rd(b+6),top:m.rd(b+7),bot:m.rd(b+8),dep:m.rd(b+10)};});
  const vis2 = ss2.filter(s=>s.t && s.c<32);
  if (vis2.length && (Date.now() % 3 === 0)) {
    if (!ultimo || f - ultimo > 40) { png(m, new URL(`shots/vis_${f}.png`, base).pathname, 2); ultimo=f; n++;
      console.log('f', f, 'dir', m.rd(sym.dir), JSON.stringify(ss2)); }
  }
}
console.log('listo', n);
