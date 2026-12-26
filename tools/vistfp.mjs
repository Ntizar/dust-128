import fs from 'fs';
import { M, png } from './z80.mjs';
const base = new URL('../build/', import.meta.url);
const sym = JSON.parse(fs.readFileSync(new URL('fpsym.json', base)));
const img = fs.readFileSync(new URL('dustfp.bin', base));
const m = new M(); img.forEach((v,i)=>m.wr(0x8000+i,v)); m.pc=0x8000; m.sp=0xF800;
const rd=a=>m.rd(a), wr=(a,v)=>m.wr(a,v);
const KMAP={SPACE:[7,0]}; let held=new Set();
m.keys = r => { let v=255; for(const k of held){const [row,bit]=KMAP[k]; if(row===r) v&=~(1<<bit);} return v; };
function oneLoop(){ m.step(); let n=0; while(m.pc!==sym.MAIN && n<4000000){m.step(); n++;} }
while(m.pc!==sym.MAIN){ m.step(); }
held=new Set(['SPACE']); oneLoop(); oneLoop(); held=new Set();
function slot(i, tipo, x, y, elev){ const b=sym.slots+i*12; wr(b+0,tipo); wr(b+1,x); wr(b+2,y); wr(b+3,elev); wr(b+4,200); wr(b+5,0); wr(b+6,255); }
function clearSlots(){ for(let i=0;i<4;i++){ const b=sym.slots+i*12; for(let k=0;k<12;k++) wr(b+k,0); } }
function render1(){ // ejecuta un frame sin que el juego toque los slots: llamar a render directamente
  const ret=0xF000; m.sp=0xF7FE; wr(m.sp, ret&255); wr(m.sp+1, ret>>8); m.pc=sym.render; let n=0; while(m.pc!==ret && n<4000000){m.step(); n++;}
}
function shot(name){ png(m, new URL('shots/'+name, base).pathname, 2); }
const esc = process.argv[2]||'a';
if (esc==='a') {
  wr(sym.dir,0); clearSlots(); slot(0,1,26,11,0); slot(1,2,26,9,0); render1(); shot('vis_a.png');
  console.log('dir0'); 
  let s=[]; for(let i=0;i<2;i++){const b=sym.slots+i*12; s.push([0,1,2,6,7,8,9,10].map(k=>rd(b+k)).join('/'));}
  console.log(s.join(' | '));
}
if (esc==='b') {
  wr(sym.dir,0); clearSlots(); slot(0,1,30,10,0); slot(1,1,30,11,1); slot(2,3,26,12,1); render1(); shot('vis_b.png');
  let s=[]; for(let i=0;i<3;i++){const b=sym.slots+i*12; s.push([0,1,2,3,6,7,8,9,10].map(k=>rd(b+k)).join('/'));}
  console.log(s.join(' | '));
}
