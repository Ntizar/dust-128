// Comprueba que la visibilidad de cada objetivo (col<32) coincide con la geometría:
// dentro del FOV de 90 grados, delante, sin pared en medio y con sprite en pantalla.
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
held=new Set(['SPACE']); oneLoop(); held=new Set(); oneLoop();
const px=21.5, py=10.5;
function solido(x,y){ if(x<0||y<0||x>=32||y>=21) return true; const xi=Math.floor(x), yi=Math.floor(y); return [1,2].includes(m.rd(sym.MAP + (yi>>3)*256 + (yi&7)*32 + xi)); }
let malos=[], tot=0, ocultosPorPared=0, fueraFov=0, detras=0;
for(let f=0; f<400; f++){
  held.clear(); held.add('P'); oneLoop();
  const dir = m.rd(sym.dir), ang = dir*2*Math.PI/128;
  const dx=Math.cos(ang), dy=Math.sin(ang);
  for(let i=0;i<4;i++){
    const b=sym.slots+i*12, t=m.rd(b);
    if(!t) continue;
    const x=m.rd(b+1)+0.5, y=m.rd(b+2)+0.5, col=m.rd(b+6);
    const rx=x-px, ry=y-py, dep=rx*dx+ry*dy, lat=ry*dx-rx*dy;
    if(t===3) continue;   // estrella: otra geometría vertical
    let esperado = true, motivo='';
    if (dep < 0.4) { esperado=false; motivo='detras'; detras++; }
    else if (Math.abs(lat) > dep) { esperado=false; motivo='fov'; fueraFov++; }
    else {
      // pared en medio
      const dist=Math.hypot(rx,ry), n=Math.ceil(dist*16);
      for(let k=1;k<n;k++){ const tt=k/n; if(solido(px+rx*tt, py+ry*tt)) { esperado=false; motivo='pared'; ocultosPorPared++; break; } }
    }
    const visto = col < 32;
    if (esperado && !visto) {
      const q = Math.round(Math.abs(lat)*16/dep);
      const c0 = 16 + (lat<0? -q : q) - 1;
      const zb = [c0, c0+1].map(c => m.rd(sym.zbuf + Math.min(31, Math.max(0, c))));
      if (Math.min(...zb) < dep*16) { motivo = 'z-buffer (pared en la columna)'; esperado = false; }
    }
    tot++;
    if (esperado !== visto) malos.push({f, i, t, col, esperado, motivo, dep:+dep.toFixed(2), lat:+lat.toFixed(2)});
  }
}
console.log('comprobaciones', tot, 'discrepancias', malos.length, 'detras', detras, 'fueraFov', fueraFov, 'pared', ocultosPorPared);
for (const z of malos.slice(0, 20)) console.log(JSON.stringify(z));
const porMotivo = {};
for (const z of malos) porMotivo[z.motivo] = (porMotivo[z.motivo]||0)+1;
console.log(porMotivo);
