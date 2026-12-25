"""Mini ensamblador Z80 de dos pasadas (sin IX/IY, no hacen falta)."""
import re
R8={'b':0,'c':1,'d':2,'e':3,'h':4,'l':5,'(hl)':6,'a':7}
RP={'bc':0,'de':1,'hl':2,'sp':3}; RQ={'bc':0,'de':1,'hl':2,'af':3}
CC={'nz':0,'z':1,'nc':2,'c':3,'po':4,'pe':5,'p':6,'m':7}
ALU={'add':0,'adc':1,'sub':2,'sbc':3,'and':4,'xor':5,'or':6,'cp':7}
ROT={'rlc':0,'rrc':1,'rl':2,'rr':3,'sla':4,'sra':5,'srl':7}
SIMPLE={'nop':[0],'rlca':[7],'rrca':[15],'rla':[23],'rra':[31],'daa':[39],'cpl':[47],'scf':[55],'ccf':[63],
'halt':[118],'exx':[217],'di':[243],'ei':[251],'neg':[237,68],'reti':[237,77],'ldi':[237,160],'ldir':[237,176],'ldd':[237,168],'lddr':[237,184]}
FIX={('ld','(bc)','a'):[2],('ld','a','(bc)'):[10],('ld','(de)','a'):[18],('ld','a','(de)'):[26],('ld','sp','hl'):[249],
('ld','i','a'):[237,71],('ld','a','r'):[237,95],('ex','de,hl'):[235],('ex','de','hl'):[235],('ex','af',"af'"):[8],
('ex','(sp)','hl'):[227],('jp','(hl)'):[233],('im','1'):[237,86],('im','2'):[237,94]}
def split(s):
    out=[];cur='';q=None;d=0
    for ch in s:
        if q: cur+=ch; q=None if ch==q else q; continue
        if ch=='"': q=ch
        if ch=='(':d+=1
        if ch==')':d-=1
        if ch==',' and d==0: out.append(cur.strip());cur=''
        else: cur+=ch
    if cur.strip(): out.append(cur.strip())
    return out
def assemble(src,binaries={}):
    sym={};lines=[]
    for n,l in enumerate(src.split('\n'),1):
        l=re.sub(r';(?=(?:[^"]*"[^"]*")*[^"]*$).*','',l).strip()
        m=re.match(r'(\w+):\s*(.*)',l)
        lab=None
        if m: lab,l=m.groups()
        if lab or l: lines.append((n,lab,l))
    for pas in (0,1):
        pc=0;segs=[];out=bytearray()
        for n,lab,l in lines:
            def ev(x):
                x=re.sub(r'"(.)"',lambda m:str(ord(m[1])),x).replace('$',str(pc))
                try: return int(eval(x,{'__builtins__':{}},sym))
                except NameError:
                    if pas: raise
                    return pc
            def lo(v): return v&255
            def w(v): return [v&255,(v>>8)&255]
            def by(x):
                v=ev(x)
                if pas and not -128<=v<=255: raise ValueError('byte %d'%v)
                return v&255
            def rel(x):
                v=ev(x)-pc-2
                if pas and not -128<=v<=127: raise ValueError('salto relativo %d'%v)
                return v&255
            try:
                if lab: 
                    if not pas and lab in sym: raise ValueError('duplicada')
                    sym[lab]=pc
                if not l: continue
                p=l.split(None,1);op=p[0].lower();raw=split(p[1]) if len(p)>1 else []
                a=[x if '"' in x else (x.lower() if x.lower() in R8 or x.lower() in RP or x.lower() in CC or re.match(r'\((hl|bc|de|sp|c)\)$|af',x.lower()) else x) for x in raw]
                ind=lambda x:x[0]=='(' and x[-1]==')'
                k=(op,*a);b=None
                if op=='org': pc=ev(a[0]);out=bytearray();segs.append((pc,out));continue
                if op=='equ': sym[lab]=ev(a[0]);continue
                if op=='db':
                    b=[]
                    for x in a:
                        if x[0]=='"' and len(x)!=3: b+=[ord(c) for c in x[1:-1]]
                        else: b.append(by(x))
                elif op=='dw': b=sum((w(ev(x)) for x in a),[])
                elif op=='ds': b=[0]*ev(a[0])
                elif op=='incbin': b=list(binaries[a[0].strip('"')])
                elif k in FIX: b=FIX[k]
                elif op in SIMPLE: b=SIMPLE[op]
                elif op=='ld':
                    d,s=a
                    if d in R8 and s in R8: b=[64+R8[d]*8+R8[s]]
                    elif d=='a' and ind(s): b=[58]+w(ev(s))
                    elif d in R8: b=[6+R8[d]*8,by(s)]
                    elif d in RP and ind(s): b=([42] if d=='hl' else [237,75+16*RP[d]])+w(ev(s))
                    elif d in RP: b=[1+16*RP[d]]+w(ev(s))
                    elif s=='a': b=[50]+w(ev(d))
                    elif s in RP: b=([34] if s=='hl' else [237,67+16*RP[s]])+w(ev(d))
                elif op in ALU and a[0]=='hl':
                    b={'add':[9+16*RP[a[1]]],'adc':[237,74+16*RP[a[1]]],'sbc':[237,66+16*RP[a[1]]]}[op]
                elif op in ALU:
                    s=a[-1]; b=[128+ALU[op]*8+R8[s]] if s in R8 else [198+ALU[op]*8,by(s)]
                elif op in('inc','dec'):
                    i=op=='dec'; b=[4+i+R8[a[0]]*8] if a[0] in R8 else [3+8*i+16*RP[a[0]]]
                elif op in('push','pop'): b=[(197 if op=='push' else 193)+16*RQ[a[0]]]
                elif op in('jp','call'):
                    j=op=='jp'
                    b=([(194 if j else 196)+8*CC[a[0]]] if len(a)==2 else [195 if j else 205])+w(ev(a[-1]))
                elif op=='jr': b=[32+8*CC[a[0]] if len(a)==2 else 24,rel(a[-1])]
                elif op=='djnz': b=[16,rel(a[0])]
                elif op=='ret': b=[192+8*CC[a[0]]] if a else [201]
                elif op in ROT: b=[203,ROT[op]*8+R8[a[0]]]
                elif op in('bit','res','set'): b=[203,{'bit':64,'res':128,'set':192}[op]+8*ev(a[0])+R8[a[1]]]
                elif op=='out': b=[237,65+8*R8[a[1]]] if a[0]=='(c)' else [211,by(a[0])]
                elif op=='in': b=[237,64+8*R8[a[0]]] if a[1]=='(c)' else [219,by(a[1])]
                if b is None: raise ValueError('instruccion desconocida')
                out+=bytes(b);pc+=len(b)
            except Exception as e: raise SystemExit(f'linea {n}: {l!r}: {e!r}')
    return [(o,bytes(b)) for o,b in segs],sym
