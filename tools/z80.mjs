// Nucleo Z80 pequeno (sin IX/IY) + memoria del 128K, para probar el juego sin pantalla.
import fs from 'fs';import zlib from 'zlib';
const T0=[4,10,7,6,4,4,7,4,4,11,7,6,4,4,7,4,8,10,7,6,4,4,7,4,12,11,7,6,4,4,7,4,7,10,16,6,4,4,7,4,7,11,16,6,4,4,7,4,7,10,13,6,11,11,10,4,7,11,13,6,4,4,7,4];
export class M{
 constructor(){this.banks=Array.from({length:8},()=>new Uint8Array(16384));this.p7=0;this.rom=new Uint8Array(16384);
  this.a=0;this.f=0;this.r=new Uint8Array(8);this.sp=0;this.pc=0x8000;this.iff=0;this.i=0;this.t=0;this.halted=0;this.ay=new Uint8Array(16);this.ayr=0;this.alt=[0,0,0,0,0,0,0,0];this.keys=()=>0xff;this.ayw=null;this.nextInt=69888}
 bank(a){return a<0x4000?this.rom:a<0x8000?this.banks[5]:a<0xC000?this.banks[2]:this.banks[this.p7&7]}
 // esperas por memoria compartida con la ULA (128K: bancos impares, lineas 63-254)
 con(a){if((a>=0x4000&&a<0x8000)||(a>=0xC000&&this.p7&1)){const l=this.t/228|0;if(l>=63&&l<255){const c=this.t%228;if(c<128)this.t+=[6,5,4,3,2,1,0,0][c&7]}}}
 rd(a){a&=65535;this.con(a);return this.bank(a)[a&16383]}
 wr(a,v){a&=65535;this.con(a);if(a>=0x4000)this.bank(a)[a&16383]=v}
 rw(a){return this.rd(a)|this.rd(a+1)<<8}
 ww(a,v){this.wr(a,v&255);this.wr(a+1,v>>8&255)}
 g(i){return i==7?this.a:i==6?this.rd(this.hl):this.r[i]}
 s(i,v){v&=255;if(i==7)this.a=v;else if(i==6)this.wr(this.hl,v);else this.r[i]=v}
 get hl(){return this.r[4]<<8|this.r[5]} set hl(v){this.r[4]=v>>8;this.r[5]=v}
 get bc(){return this.r[0]<<8|this.r[1]} set bc(v){this.r[0]=v>>8;this.r[1]=v}
 get de(){return this.r[2]<<8|this.r[3]} set de(v){this.r[2]=v>>8;this.r[3]=v}
 rp(i){return i==0?this.bc:i==1?this.de:i==2?this.hl:this.sp}
 srp(i,v){v&=65535;if(i==0)this.bc=v;else if(i==1)this.de=v;else if(i==2)this.hl=v;else this.sp=v}
 n(){const v=this.rd(this.pc);this.pc=this.pc+1&65535;return v}
 nn(){const l=this.n();return l|this.n()<<8}
 push(v){this.sp=this.sp-2&65535;this.ww(this.sp,v)} pop(){const v=this.rw(this.sp);this.sp=this.sp+2&65535;return v}
 cc(i){const f=this.f,b=[f&64,f&1,f&4,f&128][i>>1];return i&1?!!b:!b}
 sz(v){return(v&0xA8)|(v?0:64)} par(v){v^=v>>4;v^=v>>2;v^=v>>1;return v&1?0:4}
 alu(o,v){const a=this.a;let c=this.f&1,r;
  if(o<2){c=o==1?c:0;r=a+v+c;this.f=this.sz(r&255)|(r>255?1:0)|((a^v^r)&16)|(((a^r)&(v^r)&128)>>5);this.a=r&255}
  else if(o==2||o==3||o==7){c=o==3?c:0;r=a-v-c;this.f=this.sz(r&255)|2|(r<0?1:0)|((a^v^r)&16)|(((a^v)&(a^r)&128)>>5);if(o!=7)this.a=r&255}
  else{r=o==4?a&v:o==5?a^v:a|v;this.a=r;this.f=this.sz(r)|this.par(r)|(o==4?16:0)}}
 out(p,v){if((p&0x8002)==0){if(!(this.p7&32))this.p7=v}else if((p&0xC002)==0xC000)this.ayr=v&15;else if((p&0xC002)==0x8000){this.ay[this.ayr]=v}}
 int(){if(!this.iff)return;this.halted=0;this.iff=0;this.push(this.pc);this.pc=this.rw(this.i<<8|255);this.t+=19}
 step0(){
  if(this.halted){this.t+=4;return}
  const o=this.n(),x=o>>6,y=o>>3&7,z=o&7;
  if(x==1){if(o==118){this.halted=1;this.t+=4;return}this.s(y,this.g(z));this.t+=(y==6||z==6)?7:4;return}
  if(x==2){this.alu(y,this.g(z));this.t+=z==6?7:4;return}
  if(x==0){this.t+=T0[o];const p=y>>1;
   if(z==0){if(y==0)return;if(y==1){const t=this.alt;[this.a,this.f,t[0],t[1]]=[t[0],t[1],this.a,this.f];return}
    let d=this.n();if(d>127)d-=256;
    if(y==2){this.r[0]--;if(!this.r[0])return;this.t+=5}else if(y>3){if(!this.cc(y-4))return;this.t+=5}
    this.pc=this.pc+d&65535;return}
   if(z==1){if(y&1){const h=this.hl,v=this.rp(p),r=h+v;this.f=(this.f&0xC4)|(r>65535?1:0)|((h^v^r)>>8&16);this.hl=r&65535}else this.srp(p,this.nn());return}
   if(z==2){if(y==0)this.wr(this.bc,this.a);else if(y==1)this.a=this.rd(this.bc);else if(y==2)this.wr(this.de,this.a);else if(y==3)this.a=this.rd(this.de);
    else{const a=this.nn();if(y==4)this.ww(a,this.hl);else if(y==5)this.hl=this.rw(a);else if(y==6)this.wr(a,this.a);else this.a=this.rd(a)}return}
   if(z==3){this.srp(p,this.rp(p)+(y&1?-1:1));return}
   if(z==4){const v=this.g(y)+1&255;this.s(y,v);this.f=(this.f&1)|this.sz(v)|(v==128?4:0)|((v&15)?0:16);return}
   if(z==5){const v=this.g(y)-1&255;this.s(y,v);this.f=(this.f&1)|2|this.sz(v)|(v==127?4:0)|((v&15)==15?16:0);return}
   if(z==6){this.s(y,this.n());return}
   const a=this.a,c=this.f&1;let k=c;
   if(y==0){k=a>>7;this.a=(a<<1|k)&255}else if(y==1){k=a&1;this.a=a>>1|k<<7}else if(y==2){k=a>>7;this.a=(a<<1|c)&255}else if(y==3){k=a&1;this.a=a>>1|c<<7}
   else if(y==4){let q=0,cy=c;if((this.f&16)||(a&15)>9)q=6;if(c||a>0x99){q|=0x60;cy=1}const n=this.f&2;const r=(n?a-q:a+q)&255;this.f=this.sz(r)|this.par(r)|n|cy|((a^r)&16);this.a=r;return}
   else if(y==5){this.a^=255;this.f|=18;return}else if(y==6){this.f=(this.f&0xC4)|1;return}else{this.f=(this.f&0xC4)|(c?16:1);return}
   this.f=(this.f&0xC4)|k;return}
  // x==3
  if(o==0xCB){const q=this.n(),b=q>>3&7,i=q&7;let v=this.g(i);this.t+=i==6?15:8;const c=this.f&1;let k;
   if(q<64){if(b==0){k=v>>7;v=v<<1|k}else if(b==1){k=v&1;v=v>>1|k<<7}else if(b==2){k=v>>7;v=v<<1|c}else if(b==3){k=v&1;v=v>>1|c<<7}else if(b==4){k=v>>7;v<<=1}else if(b==5){k=v&1;v=v>>1|v&128}else if(b==7){k=v&1;v>>=1}else throw'sll';
    v&=255;this.s(i,v);this.f=this.sz(v)|this.par(v)|k}
   else if(q<128)this.f=(this.f&1)|16|((v&1<<b)?0:68)|((b==7&&v&128)?128:0);else this.s(i,q<192?v&~(1<<b):v|1<<b);return}
  if(o==0xED){const q=this.n(),b=q>>3&7,p=b>>1;
   if(q==0xB0||q==0xA0||q==0xB8||q==0xA8){const d=q&8?-1:1;this.wr(this.de,this.rd(this.hl));this.hl=this.hl+d&65535;this.de=this.de+d&65535;this.bc=this.bc-1&65535;this.t+=16;this.f=(this.f&0xC1)|(this.bc?4:0);if(q&16&&this.bc){this.pc-=2;this.t+=5}return}
   if(q>=64&&q<128){const zz=q&7;
    if(zz==0){const v=this.port(this.bc);this.s(b,v);this.f=(this.f&1)|this.sz(v)|this.par(v);this.t+=12;return}
    if(zz==1){this.out(this.bc,this.g(b));this.t+=12;return}
    if(zz==2){const h=this.hl,v=this.rp(p),c=this.f&1,r=b&1?h+v+c:h-v-c,w=r&65535;this.f=(w>>8&0xA8)|(w?0:64)|(r!=w?1:0)|((h^v^r)>>8&16)|(b&1?0:2)|((b&1?(h^r)&(v^r):(h^v)&(h^r))>>13&4);this.hl=w;this.t+=15;return}
    if(zz==3){const a=this.nn();if(b&1)this.srp(p,this.rw(a));else this.ww(a,this.rp(p));this.t+=20;return}
    if(q==0x44){const v=this.a;this.a=0;this.alu(2,v);this.t+=8;return}
    if(q==0x4D){this.pc=this.pop();this.t+=14;return}
    if(q==0x47){this.i=this.a;this.t+=9;return}
    if(q==0x5F){this.a=this.t&127;this.t+=9;return}
    if(q==0x5E){this.t+=8;return}}
   throw Error('ED '+q.toString(16)+' @'+this.pc.toString(16))}
  if(z==0){this.t+=5;if(this.cc(y)){this.pc=this.pop();this.t+=6}return}
  if(z==1){if(!(y&1)){const v=this.pop();if(y==6){this.a=v>>8;this.f=v&255}else this.srp(y>>1,v);this.t+=10}
   else if(o==0xC9){this.pc=this.pop();this.t+=10}else if(o==0xE9){this.pc=this.hl;this.t+=4}else if(o==0xF9){this.sp=this.hl;this.t+=6}else throw'exx';return}
  if(z==2){const a=this.nn();this.t+=10;if(this.cc(y))this.pc=a;return}
  if(z==4){const a=this.nn();this.t+=10;if(this.cc(y)){this.push(this.pc);this.pc=a;this.t+=7}return}
  if(z==5){if(o==0xCD){const a=this.nn();this.push(this.pc);this.pc=a;this.t+=17}else if(!(y&1)){this.push(y==6?this.a<<8|this.f:this.rp(y>>1));this.t+=11}else throw Error('pref '+o.toString(16)+' @'+this.pc.toString(16));return}
  if(z==6){this.alu(y,this.n());this.t+=7;return}
  if(o==0xC3){this.pc=this.nn();this.t+=10}else if(o==0xD3){this.out(this.a<<8|this.n(),this.a);this.t+=11}else if(o==0xDB){this.a=this.port(this.a<<8|this.n());this.t+=11}
  else if(o==0xEB){const d=this.de;this.de=this.hl;this.hl=d;this.t+=4}else if(o==0xF3){this.iff=0;this.t+=4}else if(o==0xFB){this.iff=1;this.t+=4}else if(o==0xE3){const v=this.rw(this.sp);this.ww(this.sp,this.hl);this.hl=v;this.t+=19}else throw Error('op '+o.toString(16)+' @'+this.pc.toString(16))}
 port(p){let v=0xff;if(!(p&1))for(let r=0;r<8;r++)if(!(p>>8&1<<r))v&=this.keys(r);return v}
 step(){this.step0();if(this.t>=this.nextInt){while(this.nextInt<=this.t)this.nextInt+=69888;this.int()}}
}
// el titulo espera una tecla: las pruebas se lo saltan, salvo load(true)
export function load(titulo){const m=new M(),b=new URL('../build/',import.meta.url);
 fs.readFileSync(new URL('data.bin',b)).forEach((v,i)=>m.wr(0x6000+i,v));fs.readFileSync(new URL('code.bin',b)).forEach((v,i)=>m.wr(0x8000+i,v));
 for(const n of[0,3,4,6])m.banks[n].set(fs.readFileSync(new URL(`bank${n}.bin`,b)));
 const s=JSON.parse(fs.readFileSync(new URL('sym.json',b)));if(!titulo)m.banks[3][s.title-0xC000]=0xC9;m.pc=s.start;return[m,s]}
export function png(m,file,k=2){const s=m.banks[m.p7&8?7:5],W=256*k,H=192*k,raw=Buffer.alloc((W*3+1)*H);
 for(let Y=0;Y<H;Y++)for(let X=0;X<W;X++){const y=Y/k|0,x=X/k|0,at=s[6144+(y>>3)*32+(x>>3)],bit=s[((y&0xC0)<<5)|((y&7)<<8)|((y&0x38)<<2)|x>>3]>>(7-(x&7))&1,c=bit?at&7:at>>3&7,l=at&64?255:205,o=Y*(W*3+1)+1+X*3;raw[o]=c&2?l:0;raw[o+1]=c&4?l:0;raw[o+2]=c&1?l:0}
 const crc=b=>{let c=~0;for(const v of b){c^=v;for(let i=0;i<8;i++)c=c>>>1^(c&1?0xEDB88320:0)}return~c>>>0};
 const ch=(t,d)=>{const b=Buffer.concat([Buffer.from(t),d]),o=Buffer.alloc(b.length+8);o.writeUInt32BE(d.length);b.copy(o,4);o.writeUInt32BE(crc(b),b.length+4);return o};
 const h=Buffer.alloc(13);h.writeUInt32BE(W);h.writeUInt32BE(H,4);h[8]=8;h[9]=2;
 fs.writeFileSync(file,Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),ch('IHDR',h),ch('IDAT',zlib.deflateSync(raw)),ch('IEND',Buffer.alloc(0))]))}
