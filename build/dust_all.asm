MAP: equ 0xC000
TILES: equ 0xC2A0
TILEATTR: equ 0xC2C8
SOLID: equ 0xC2CD
FONT: equ 0xC2D2
SPRT: equ 0xC4D2
ROWADDR: equ 0xC8D2
DX16: equ 0xCA52
DY16: equ 0xCA62
SPAWNS: equ 0xCA72
PSPAWN: equ 0xCA78
SCRATT: equ 0x5800
; ---------------------------------------------------------------------------
; p1_core.asm — arranque, bucle, helpers matematicos, teclado
; ---------------------------------------------------------------------------
        org 0x8000

START:  di
        ld sp,0xF800
        xor a
        out (0xFE),a           ; borde negro
        call init_vars
        call mkwalk
        call drawscene
        call clrhud
        ld a,0
        ld (gstate),a
        jr MAIN

MAIN:
        call readkeys
        call tick
        ld hl,(rng)
        ld a,h
        or l
        jr nz,mn_ok
        ld hl,0xACE1
        ld (rng),hl
mn_ok:  call wait_frame
        jr MAIN

; espera calibrada: 1 tick = 1/25 s (140.000 T a 3,5 MHz)
wait_frame:
        push bc
        push de
        ld b,4
wf1:    ld de,1340
wf2:    dec de
        ld a,d
        or e
        jr nz,wf2
        djnz wf1
        pop de
        pop bc
        ret

; tick: reparte segun gstate
tick:   ld a,(gstate)
        or a
        jp z,title_tick
        cp 1
        jp z,play_tick
        cp 4
        jp z,over_tick
        jp banner_tick

; ---------------------------------------------------------------------------
; prng: LFSR 16 bits -> A = byte aleatorio
prng:   push hl
        ld hl,(rng)
        add hl,hl
        jr nc,prng1
        ld a,l
        xor 0x21
        ld l,a
prng1:  ld (rng),hl
        ld a,h
        pop hl
        ret

; mul8: HL = A * B  (8x8 -> 16)
mul8:   ld hl,0
        ld d,0
        ld e,a
        ld a,b
        or a
        ret z
mul8l:  add hl,de
        dec a
        jr nz,mul8l
        ret

; rndB: A = aleatorio 0..A-1
rndB:   ld b,a
        call prng
        call mul8
        ld a,h
        ret

; tptr: B = fila, C = columna -> HL = &MAP[fila*32+col], A = tile
tptr:   ld h,0
        ld l,b
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld d,0
        ld e,c
        add hl,de
        ld de,MAP
        add hl,de
        ld a,(hl)
        ret

; issolid: A = tile -> A = 0 libre / distinto de 0 solido
issolid:
        push hl
        push de
        ld e,a
        ld d,0
        ld hl,SOLID
        add hl,de
        ld a,(hl)
        pop de
        pop hl
        or a
        ret

; mkwalk: WALK (34x23) desde MAP — 1 = bloqueado, bordes cerrados
mkwalk: ld hl,WALK
        ld (hl),1
        ld de,WALK+1
        ld bc,781
        ldir
        ld hl,MAP
        ld de,WALK+35
        ld b,21
mkw_r:  push bc
        ld b,32
mkw_c:  ld a,(hl)
        inc hl
        call issolid
        ld (de),a
        inc de
        djnz mkw_c
        inc de
        inc de
        pop bc
        djnz mkw_r
        ret

; tc: B = x, C = y (pixeles) -> A = 0 libre / !=0 solido
tc:     ld a,b
        srl a
        srl a
        srl a
        ld l,a
        ld a,c
        srl a
        srl a
        srl a
        ld b,a
        ld c,l
        call tptr
        jp issolid

; blocked: B = x, C = y (centro) -> A = 0 libre / !=0 bloqueado (caja 8x8)
blocked:
        ld a,b
        sub 3
        ld (bk_x0),a
        add a,6
        ld (bk_x1),a
        ld a,c
        sub 3
        ld (bk_y0),a
        add a,6
        ld (bk_y1),a
        ld a,(bk_x1)
        ld b,a
        ld a,(bk_y1)
        ld c,a
        call tc
        or a
        ret nz
        ld a,(bk_x0)
        ld b,a
        ld a,(bk_y1)
        ld c,a
        call tc
        or a
        ret nz
        ld a,(bk_x1)
        ld b,a
        ld a,(bk_y0)
        ld c,a
        call tc
        or a
        ret nz
        ld a,(bk_x0)
        ld b,a
        ld a,(bk_y0)
        ld c,a
        call tc
        or a
        ret

; dist: B,C = punto 1 (x,y), D,E = punto 2 -> A = max + min/2
dist:   ld a,b
        sub d
        jr nc,dst1
        neg
dst1:   ld h,a
        ld a,c
        sub e
        jr nc,dst2
        neg
dst2:   cp h
        jr nc,dst3
        ld l,a
        ld a,h
        jr dst4
dst3:   ld l,h
dst4:   srl l
        add a,l
        ret

; distpl: HL = entidad (x en (HL), y en (HL+1)) -> A = distancia al jugador
distpl: ld b,(hl)
        inc hl
        ld c,(hl)
        dec hl
        ld a,(px)
        ld d,a
        ld a,(py)
        ld e,a
        jp dist

; near: A y C -> carry si |A-C| < 5
near:   sub c
        jr nc,nr1
        neg
nr1:    cp 5
        ret

; botptr: A = slot 1..3 -> HL = base del bot
botptr: dec a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,EBOT
        add hl,de
        ret

; dirto: HL = dx, DE = dy (con signo) -> A = direccion 0..15
dirto:  ld a,h
        ld (dt_sx),a
        ld a,d
        ld (dt_sy),a
        bit 7,h
        jr z,dta1
        push de
        ld de,0
        or a
        sbc hl,de
        pop de
dta1:   ld (dt_ax),hl
        bit 7,d
        jr z,dta2
        push hl
        ld hl,0
        or a
        sbc hl,de
        ex de,hl
        pop hl
dta2:   ld (dt_ay),de
        ld hl,(dt_ax)
        ld de,(dt_ay)
        or a
        sbc hl,de
        jr c,dtybig
        ld hl,(dt_ay)
        ld (dt_m),hl
        ld hl,(dt_ax)
        ld (dt_M),hl
        xor a
        ld (dt_axis),a
        jr dtq
dtybig:
        ld hl,(dt_ax)
        ld (dt_m),hl
        ld hl,(dt_ay)
        ld (dt_M),hl
        ld a,1
        ld (dt_axis),a
dtq:    ld hl,(dt_m)
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld (dt_l),hl
        ld a,(dt_M)
        ld b,6
        call mul8
        ex de,hl
        ld hl,(dt_l)
        or a
        sbc hl,de
        jr c,dtq0
        jr z,dtq0
        ld a,(dt_M)
        ld b,21
        call mul8
        ex de,hl
        ld hl,(dt_l)
        or a
        sbc hl,de
        jr c,dtq1
        jr z,dtq1
        ld a,2
        jr dtuse
dtq0:   xor a
        jr dtuse
dtq1:   ld a,1
dtuse:  ld c,a
        ld a,(dt_axis)
        or a
        jr nz,dtybase
        ld a,(dt_sx)
        bit 7,a
        jr nz,dtxneg
        ld a,(dt_sy)
        bit 7,a
        jr nz,dtxpyn
        ld a,c
        ret
dtxpyn: ld a,16
        sub c
        and 15
        ret
dtxneg: ld a,(dt_sy)
        bit 7,a
        jr nz,dtxnyn
        ld a,8
        sub c
        ret
dtxnyn: ld a,8
        add a,c
        and 15
        ret
dtybase:
        ld a,(dt_sy)
        bit 7,a
        jr nz,data
        ld a,(dt_sx)
        bit 7,a
        jr nz,diypxn
        ld a,4
        sub c
        ret
diypxn: ld a,4
        add a,c
        ret
data:   ld a,(dt_sx)
        bit 7,a
        jr nz,diynxn
        ld a,12
        add a,c
        and 15
        ret
diynxn: ld a,12
        sub c
        ret

; ---------------------------------------------------------------------------
; readkeys: keys (bit0 space,1 Q,2 A,3 O,4 P,5 E,6 49,7 50)
;           keys2 (bit0 51,1 52,2 53,3 ENTER)
readkeys:
        ld d,0
        ld e,0
        ld a,0xF7              ; fila 3: 1 2 3 4 5
        in a,(0xFE)
        ld c,a
        and 1
        jr nz,rk1
        set 6,d
rk1:    ld a,c
        and 2
        jr nz,rk2
        set 7,d
rk2:    ld a,c
        and 4
        jr nz,rk3
        set 0,e
rk3:    ld a,c
        and 8
        jr nz,rk4
        set 1,e
rk4:    ld a,c
        and 16
        jr nz,rk5
        set 2,e
rk5:    ld a,0xFB              ; fila 2: Q W E R T
        in a,(0xFE)
        ld c,a
        and 1
        jr nz,rk6
        set 1,d
rk6:    ld a,c
        and 4
        jr nz,rk7
        set 5,d
rk7:    ld a,0xFD              ; fila 1: A S D F G
        in a,(0xFE)
        and 1
        jr nz,rk8
        set 2,d
rk8:    ld a,0xDF              ; fila 5: P O I U Y
        in a,(0xFE)
        ld c,a
        and 1
        jr nz,rk9
        set 4,d
rk9:    ld a,c
        and 2
        jr nz,rk10
        set 3,d
rk10:   ld a,0x7F              ; fila 7: SPACE
        in a,(0xFE)
        and 1
        jr nz,rk11
        set 0,d
rk11:   ld a,0xBF              ; fila 6: ENTER
        in a,(0xFE)
        and 1
        jr nz,rk12
        set 3,e
rk12:   ld a,(keys)
        ld (keysP),a
        ld a,d
        ld (keys),a
        ld a,(keys2)
        ld (keys2P),a
        ld a,e
        ld (keys2),a
        ret

; ---------------------------------------------------------------------------
; p2_render.asm — celdas, sprites, puntos, texto, HUD
; ---------------------------------------------------------------------------

; rowc: A = fila de caracter (0..23) -> HL = &ROWADDR[fila*16]
rowc:   ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,ROWADDR
        add hl,de
        ret

; rowp: A = y en pixeles (0..191) -> HL = &ROWADDR[y*2]
rowp:   ld l,a
        ld h,0
        add hl,hl
        ld de,ROWADDR
        add hl,de
        ret

; recell: B = fila (0..20), C = col (0..31) -> pinta la celda desde MAP/TILES
recell: ld a,b
        ld (rc_row),a
        ld a,c
        ld (rc_col),a
        call tptr               ; HL = &MAP, A = tile
        ld (rc_tile),a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,TILES
        add hl,de
        ld (rc_src),hl
        ld a,(rc_row)
        call rowc
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,(rc_col)
        ld l,a
        ld h,0
        add hl,de
        ld de,(rc_src)
        ld b,8
rc_l:   ld a,(de)
        ld (hl),a
        inc de
        inc h
        djnz rc_l
        ld a,(rc_tile)
        ld e,a
        ld d,0
        ld hl,TILEATTR
        add hl,de
        ld a,(hl)
        ld (rc_attr),a
        ld a,(rc_row)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,(rc_col)
        ld e,a
        ld d,0
        add hl,de
        ld de,SCRATT
        add hl,de
        ld a,(rc_attr)
        ld (hl),a
        ret

; drawscene: repinta las 21 filas de juego
drawscene:
        xor a
        ld (ds_row),a
dsc1:   xor a
        ld (ds_col),a
dsc2:   ld a,(ds_row)
        ld b,a
        ld a,(ds_col)
        ld c,a
        call recell
        ld a,(ds_col)
        inc a
        ld (ds_col),a
        cp 32
        jr nz,dsc2
        ld a,(ds_row)
        inc a
        ld (ds_row),a
        cp 21
        jr nz,dsc1
        ret

; erase16: B = x0 (pixel), C = y0 (pixel) -> restaura celdas de un 16x16
erase16:
        ld a,b
        srl a
        srl a
        srl a
        ld (er_c0),a
        ld a,c
        srl a
        srl a
        srl a
        ld (er_r0),a
        ld a,c
        add a,15
        srl a
        srl a
        srl a
        ld hl,er_r0
        sub (hl)
        inc a
        ld (er_n),a
        ld a,(er_r0)
        ld (er_r),a
er_loop:
        ld a,(er_r)
        ld b,a
        ld a,(er_c0)
        ld c,a
        call recell
        ld a,(er_r)
        ld b,a
        ld a,(er_c0)
        inc a
        ld c,a
        call recell
        ld a,(er_r)
        inc a
        ld (er_r),a
        ld a,(er_n)
        dec a
        ld (er_n),a
        jr nz,er_loop
        ret

; draw16: pinta sprite 16x16 con desplazamiento horizontal
;   SPRPTR = dir de 16 filas x 2 bytes, SPRX0/SPRY0 = esquina, SPRATTR = atributo
draw16: ld hl,(SPRPTR)
        ld (dw_src),hl
        ld a,(SPRX0)
        ld (dw_x),a
        srl a
        srl a
        srl a
        ld (dw_c),a            ; columna 0..31
        ld a,(dw_x)
        and 7
        ld (dw_sh),a           ; desplazamiento 0..7
        ld a,(SPRY0)
        ld (dw_y),a
        ld b,16
dw_loop:
        push bc
        ld a,(dw_y)
        call rowp
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,(dw_c)
        ld l,a
        ld h,0
        add hl,de
        ld (dw_dst),hl
        ld hl,(dw_src)
        ld d,(hl)
        inc hl
        ld e,(hl)
        inc hl
        ld (dw_src),hl
        ld c,0
        ld a,(dw_sh)
        or a
        jr z,dw_shok
dw_shl: sla e
        rl d
        rl c
        dec a
        jr nz,dw_shl
dw_shok:
        ld hl,(dw_dst)
        ld a,(dw_c)
        cp 32
        jr nc,dw_nx
        ld a,(hl)
        or c
        ld (hl),a
        inc hl
        ld a,(dw_c)
        inc a
        cp 32
        jr nc,dw_nx
        ld a,(hl)
        or d
        ld (hl),a
        inc hl
        ld a,(dw_c)
        add a,2
        cp 32
        jr nc,dw_nx
        ld a,(hl)
        or e
        ld (hl),a
dw_nx:  ld a,(dw_y)
        inc a
        ld (dw_y),a
        pop bc
        djnz dw_loop
        ; atributos de las celdas que ocupa
        ld a,(SPRY0)
        add a,15
        srl a
        srl a
        srl a
        ld (dw_y),a            ; fila final
        ld a,(SPRY0)
        srl a
        srl a
        srl a
        ld (dw_r0),a
dw_att: ld a,(dw_r0)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,(dw_c)
        ld e,a
        ld d,0
        add hl,de
        ld de,SCRATT
        add hl,de
        ld a,(dw_c)
        ld c,3
        cp 30
        jr c,dw_aok
        jr z,dw_a2
        ld c,1
        jr dw_aok
dw_a2:  ld c,2
dw_aok: ld a,(SPRATTR)
dw_al:  ld (hl),a
        inc hl
        dec c
        jr nz,dw_al
        ld a,(dw_r0)
        inc a
        ld (dw_r0),a
        ld hl,dw_y
        cp (hl)
        jr c,dw_att
        jr z,dw_att
        ret

; setpx: B = x, C = y, A = attr -> fija un pixel y el atributo de su celda
setpx:  ld (sp_attr),a
        ld a,b
        and 7
        ld e,a
        ld d,0
        ld hl,BIT8
        add hl,de
        ld a,(hl)
        ld (sp_bit),a
        ld a,c
        call rowp
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,b
        srl a
        srl a
        srl a
        ld l,a
        ld h,0
        add hl,de
        ld a,(sp_bit)
        or (hl)
        ld (hl),a
        ld a,c
        srl a
        srl a
        srl a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,b
        srl a
        srl a
        srl a
        ld e,a
        ld d,0
        add hl,de
        ld de,SCRATT
        add hl,de
        ld a,(sp_attr)
        ld (hl),a
        ret

; erasegr: B = x, C = y -> restaura las celdas del bloque 2x2 en (x,y)
erasegr:
        ld a,b
        ld (eg_x),a
        ld a,c
        ld (eg_y),a
        srl a
        srl a
        srl a
        ld (eg_r),a
        ld a,(eg_y)
        inc a
        srl a
        srl a
        srl a
        ld (eg_r1),a
eg_rl:  ld a,(eg_x)
        srl a
        srl a
        srl a
        ld c,a
        ld a,(eg_r)
        ld b,a
        call recell
        ld a,(eg_x)
        inc a
        srl a
        srl a
        srl a
        ld c,a
        ld a,(eg_r)
        ld b,a
        call recell
        ld a,(eg_r)
        inc a
        ld (eg_r),a
        ld hl,eg_r1
        cp (hl)
        jr c,eg_rl
        jr z,eg_rl
        ret

; drawgr: B = x, C = y, A = attr -> bloque 2x2
drawgr: ld (dg_attr),a
        ld (dg_xy),bc
        call setpx
        ld bc,(dg_xy)
        inc b
        call setpx
        ld bc,(dg_xy)
        inc c
        call setpx
        ld bc,(dg_xy)
        inc b
        inc c
        ld a,(dg_attr)
        call setpx
        ret

; prpos: calcula tx_dst / tx_adst desde tx_col / tx_row
prpos:  ld a,(tx_row)
        call rowc
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,(tx_col)
        ld l,a
        ld h,0
        add hl,de
        ld (tx_dst),hl
        ld a,(tx_row)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,(tx_col)
        ld e,a
        ld d,0
        add hl,de
        ld de,SCRATT
        add hl,de
        ld (tx_adst),hl
        ret

; pchar: A = ASCII -> imprime en tx_dst y avanza
pchar:  sub 32
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,FONT
        add hl,de
        ld de,(tx_dst)
        ld b,8
pc_g:   ld a,(hl)
        inc hl
        ld (de),a
        inc d
        djnz pc_g
        ld hl,(tx_adst)
        ld a,(tx_attr)
        ld (hl),a
        inc hl
        ld (tx_adst),hl
        ld hl,(tx_dst)
        inc hl
        ld (tx_dst),hl
        ld a,(tx_col)
        inc a
        ld (tx_col),a
        ret

; prstr: HL = cadena (0 final) en tx_col/tx_row con tx_attr
prstr:  ld (tx_str),hl
        call prpos
pr_l:   ld hl,(tx_str)
        ld a,(hl)
        or a
        ret z
        inc hl
        ld (tx_str),hl
        call pchar
        jr pr_l

; pdigit: HL = valor, DE = divisor -> imprime cociente (1 digito), HL = resto
pdigit: push de
        ld b,0
pd1:    or a
        sbc hl,de
        jr c,pd2
        inc b
        jr pd1
pd2:    add hl,de
        ld a,b
        add a,48
        push hl
        call pchar
        pop hl
        pop de
        ret

; p1d: A = 0..9
p1d:    ld (tx_num),a
        call prpos
        ld a,(tx_num)
        add a,48
        jp pchar

; pr2: A = 0..99 en dos digitos
pr2:    ld (tx_num),a
        call prpos
        ld a,(tx_num)
        ld l,a
        ld h,0
        ld de,10
        call pdigit
        ld a,(tx_num)
pr2s:   cp 10
        jr c,pr2d2
        sub 10
        jr pr2s
pr2d2:  add a,48
        jp pchar

; pr3: A = 0..255 en tres digitos
pr3:    ld (tx_num),a
        call prpos
        ld a,(tx_num)
        ld l,a
        ld h,0
        ld de,100
        call pdigit
        ld a,(tx_num)
pr3s:   cp 100
        jr c,pr3d
        sub 100
        jr pr3s
pr3d:   ld (tx_num),a
        ld l,a
        ld h,0
        ld de,10
        call pdigit
        ld a,(tx_num)
pr3u:   cp 10
        jr c,pr3x
        sub 10
        jr pr3u
pr3x:   add a,48
        jp pchar

; pr4: HL = 0..9999 en cuatro digitos
pr4:    ld (tx_num16),hl
        call prpos
        ld hl,(tx_num16)
        ld de,1000
        call pdigit
        ld de,100
        call pdigit
        ld de,10
        call pdigit
        ld a,l
        add a,48
        jp pchar

; pr5: HL = 0..65535 en cinco digitos
pr5:    ld (tx_num16),hl
        call prpos
        ld hl,(tx_num16)
        ld de,10000
        call pdigit
        ld de,1000
        call pdigit
        ld de,100
        call pdigit
        ld de,10
        call pdigit
        ld a,l
        add a,48
        jp pchar

; clrrow: D = fila (0..23), E = attr -> borra la fila de texto
clrrow: ld a,d
        ld (cr_row),a
        ld a,e
        ld (cr_attr),a
        ld a,d
        call rowc
        ld e,(hl)
        inc hl
        ld d,(hl)
        ex de,hl
        ld c,8
cr1:    push hl
        ld b,32
        xor a
cr2:    ld (hl),a
        inc hl
        djnz cr2
        pop hl
        inc h
        dec c
        jr nz,cr1
        ld a,(cr_row)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,SCRATT
        add hl,de
        ld b,32
        ld a,(cr_attr)
cr3:    ld (hl),a
        inc hl
        djnz cr3
        ret

; clrhud: borra filas 21..23
clrhud: ld d,21
        ld e,7
        call clrrow
        ld d,22
        ld e,7
        call clrrow
        ld d,23
        ld e,7
        jp clrrow

; fillwhite: pinta de blanco la zona de juego (flash / ceguera)
fillwhite:
        ld hl,0x4000
        ld de,0x4001
        ld bc,6143
        ld (hl),0xFF
        ldir
        ld hl,SCRATT
        ld de,SCRATT+1
        ld bc,767
        ld (hl),0x38
        ldir
        ret

; hl_col: A = columna; E = fila; imprime "R:" etc helpers usan tx_col

; ---------------------------------------------------------------------------
; p2b_hud.asm — nivel maximo de bots y dibujo del HUD
; ---------------------------------------------------------------------------
; maxlvl: A = nivel maximo de los bots
maxlvl: ld hl,EBOT+7
        ld b,3
        ld c,0
mxl:    ld a,(hl)
        cp c
        jr c,mxl2
        ld c,a
mxl2:   ld de,32
        add hl,de
        djnz mxl
        ld a,c
        ret

; drawhud: dibuja las tres lineas de HUD (filas 21..23)
drawhud:
        ld a,0x47
        ld (tx_attr),a
        ; ---------------- fila 21
        ld a,21
        ld (tx_row),a
        ld a,0
        ld (tx_col),a
        ld hl,s_vida
        call prstr
        ld a,5
        ld (tx_col),a
        ld a,(php)
        call pr3
        ld a,9
        ld (tx_col),a
        ld hl,s_esc
        call prstr
        ld a,13
        ld (tx_col),a
        ld a,(parm)
        call pr3
        ld a,17
        ld (tx_col),a
        ld hl,s_casco
        call prstr
        ld a,23
        ld (tx_col),a
        ld a,(phelm)
        or a
        jr z,dh_p1
        ld hl,s_si
        jr dh_p2
dh_p1:  ld hl,s_no
dh_p2:  call prstr
        ; ---------------- fila 22
        ld a,22
        ld (tx_row),a
        ld a,0
        ld (tx_col),a
        ld hl,s_ak
        call prstr
        ld a,3
        ld (tx_col),a
        ld a,(pak)
        call pr2
        ld a,6
        ld (tx_col),a
        ld hl,s_dgl
        call prstr
        ld a,10
        ld (tx_col),a
        ld a,(pdeag)
        call pr2
        ld a,13
        ld (tx_col),a
        ld hl,s_h
        call prstr
        ld a,15
        ld (tx_col),a
        ld a,(phumo)
        call p1d
        ld a,17
        ld (tx_col),a
        ld hl,s_f
        call prstr
        ld a,19
        ld (tx_col),a
        ld a,(pflash)
        call p1d
        ld a,21
        ld (tx_col),a
        ld hl,s_r
        call prstr
        ld a,23
        ld (tx_col),a
        ld a,(pfrag)
        call p1d
        ld a,25
        ld (tx_col),a
        ld a,(pweap)
        or a
        jr z,dh_w1
        ld hl,s_kdgl
        jr dh_w2
dh_w1:  ld hl,s_kak
dh_w2:  call prstr
        ; ---------------- fila 23
        ld a,23
        ld (tx_row),a
        ld a,0
        ld (tx_col),a
        ld a,(pplant)
        or a
        jr z,dh_bomba
        ; plantando: texto + barra de 8
        ld hl,s_plant
        call prstr
        ld a,7
        ld (tx_col),a
        call prpos
        ld a,(pplant)
        srl a
        srl a
        ld b,a                 ; llenos 0..8
        ld c,8
dh_bar: push bc
        ld a,b
        or a
        jr z,dh_emp
        dec b
        ld a,61
        jr dh_ch
dh_emp: ld a,45
dh_ch:  call pchar
        pop bc
        dec c
        jr nz,dh_bar
        jr dh_tail
dh_bomba:
        ld hl,s_bomba
        call prstr
        ld a,(fase)
        cp 1
        jr nz,dh_nb
        ld a,6
        ld (tx_col),a
        ld hl,(btime)
        ld b,0
dh_d1:  ld de,25
        or a
        sbc hl,de
        jr c,dh_d2
        inc b
        jr dh_d1
dh_d2:  ld a,b
        ld c,0
dh_d3:  cp 60
        jr c,dh_d4
        sub 60
        inc c
        jr dh_d3
dh_d4:  ld (dh_ss),a
        ld a,c
        ld (dh_mm),a
        ld a,6
        ld (tx_col),a
        ld a,(dh_mm)
        call pr2
        ld a,58
        call pchar
        ld a,(dh_ss)
        call pr2
        jr dh_tail
dh_nb:  ld a,6
        ld (tx_col),a
        ld hl,s_dash
        call prstr
dh_tail:
        ld a,12
        ld (tx_col),a
        ld hl,s_ronda
        call prstr
        ld a,(nivel)
        call pr2
        ld a,17
        ld (tx_col),a
        ld hl,s_nv
        call prstr
        call maxlvl
        call pr2
        ld a,23
        ld (tx_col),a
        ld hl,s_pts
        call prstr
        ld hl,(score)
        call pr4
        ret

; ---------------------------------------------------------------------------
; p3_play.asm — movimiento, jugador, disparo (rayo), daño
; ---------------------------------------------------------------------------

; emove: HL = entidad (x,y,fx,fy en 0..3), B = dir (0..15), C = vel (1 o 2)
emove:  ld a,c
        ld (mvspd),a
        ld a,b
        ld (mvdir),a
        ld (mvptr),hl
        ; ---- eje X
        ld e,a
        ld d,0
        ld hl,DX16
        add hl,de
        ld b,(hl)
        ld a,(mvspd)
        cp 2
        jr nz,emx0
        sla b
emx0:   ld hl,(mvptr)
        inc hl
        inc hl
        ld a,(hl)              ; fx
        add a,b
        ld c,a
        sra a
        sra a
        sra a
        sra a
        ld b,a                 ; delta
        ld a,c
        and 15
        ld (hl),a
        ld a,b
        or a
        jr z,em_y
        dec hl
        dec hl                 ; -> x
        push hl
        inc hl
        ld c,(hl)              ; y
        dec hl
        ld a,(hl)
        add a,b
        ld (tmpnew),a
        ld b,a
        call blocked
        pop hl
        or a
        jr nz,em_y
        ld a,(tmpnew)
        ld (hl),a
em_y:   ld a,(mvdir)
        ld e,a
        ld d,0
        ld hl,DY16
        add hl,de
        ld b,(hl)
        ld a,(mvspd)
        cp 2
        jr nz,emy0
        sla b
emy0:   ld hl,(mvptr)
        inc hl
        inc hl
        inc hl
        ld a,(hl)              ; fy
        add a,b
        ld c,a
        sra a
        sra a
        sra a
        sra a
        ld b,a
        ld a,c
        and 15
        ld (hl),a
        ld a,b
        or a
        ret z
        dec hl
        dec hl
        dec hl                 ; -> x
        push hl
        inc hl
        ld a,(hl)              ; y
        add a,b
        ld (tmpnew),a
        ld c,a                 ; y nueva
        dec hl
        ld b,(hl)              ; x
        call blocked
        pop hl
        or a
        ret nz
        inc hl
        ld a,(tmpnew)
        ld (hl),a
        ret

; ---------------------------------------------------------------------------
; upd_player: movimiento, plantar, armas
; ---------------------------------------------------------------------------
upd_player:
        ld a,(pdead)
        or a
        ret nz
        ld a,(pblind)
        or a
        ret nz
        ; --- direccion por teclas QAOP
        ld a,(keys)
        and 0x1E
        jr z,up_nomove
        rrca
        ld e,a
        ld d,0
        ld hl,KEYDIR
        add hl,de
        ld a,(hl)
        cp 0xFF
        jr z,up_nomove
        ld b,a
        ld a,(aim_ext)
        or a
        jr nz,up_aim
        ld a,b
        ld (pdir),a            ; sin puntero: mira hacia donde camina
up_aim: ld hl,px
        ld c,2
        call emove
up_nomove:
        ; --- cambiar arma
        ld a,(keys)
        bit 6,a
        jr z,up_w1
        ld a,(keysP)
        bit 6,a
        jr nz,up_w1
        xor a
        ld (pweap),a
up_w1:  ld a,(keys)
        bit 7,a
        jr z,up_w2
        ld a,(keysP)
        bit 7,a
        jr nz,up_w2
        ld a,1
        ld (pweap),a
up_w2:
        ; --- granadas (flanco de tecla)
        ld a,(keys2)
        bit 0,a
        jr z,up_g1
        ld a,(keys2P)
        bit 0,a
        jr nz,up_g1
        ld a,(phumo)
        or a
        jr z,up_g1
        dec a
        ld (phumo),a
        ld a,1
        call throw_gren
up_g1:  ld a,(keys2)
        bit 1,a
        jr z,up_g2
        ld a,(keys2P)
        bit 1,a
        jr nz,up_g2
        ld a,(pflash)
        or a
        jr z,up_g2
        dec a
        ld (pflash),a
        ld a,2
        call throw_gren
up_g2:  ld a,(keys2)
        bit 2,a
        jr z,up_g3
        ld a,(keys2P)
        bit 2,a
        jr nz,up_g3
        ld a,(pfrag)
        or a
        jr z,up_g3
        dec a
        ld (pfrag),a
        ld a,3
        call throw_gren
up_g3:
        ; --- plantar la bomba (E mantenida en zona A)
        ld a,(fase)
        or a
        jr nz,up_plant_end
        ld a,(keys)
        and 0x20
        jr z,up_plant_dec
        ld a,(px)
        srl a
        srl a
        srl a
        ld c,a
        ld a,(py)
        srl a
        srl a
        srl a
        ld b,a
        call tptr
        cp 3
        jr nz,up_plant_dec
        ld a,(pplant)
        inc a
        ld (pplant),a
        cp 32
        jr c,up_plant_end
        ; ---- bomba armada
        xor a
        ld (pplant),a
        ld a,1
        ld (fase),a
        ld hl,1250
        ld (btime),hl
        ; celda de la bomba
        ld a,(px)
        ld b,a
        ld a,(py)
        ld c,a
        call pcell
        ld (bombcell),hl
        call mkfield
        jr up_plant_end
up_plant_dec:
        ld a,(pplant)
        or a
        jr z,up_plant_end
        dec a
        ld (pplant),a
up_plant_end:
        call shoot_player
        ret

; ---------------------------------------------------------------------------
; shoot_player: gestiona cooldown, municion, recarga y disparo
shoot_player:
        ld a,(pcd)
        or a
        jr z,sp_chk
        dec a
        ld (pcd),a
        ret
sp_chk: ld a,(keys)
        and 1
        ret z
        ld a,(pblind)
        or a
        ret nz
        ld a,(pweap)
        or a
        jr nz,sp_dg
        ld a,(pak)
        or a
        jr nz,sp_akf
        ld a,30
        ld (pak),a
        ld a,10
        ld (pcd),a
        ret
sp_akf: dec a
        ld (pak),a
        ld a,3
        ld (pcd),a
        ld a,33
        jr sp_go
sp_dg:  ld a,(pdeag)
        or a
        jr nz,sp_dgf
        ld a,7
        ld (pdeag),a
        ld a,14
        ld (pcd),a
        ret
sp_dgf: dec a
        ld (pdeag),a
        ld a,9
        ld (pcd),a
        ld a,55
sp_go:  ld (reg_dmg),a
        xor a
        ld (reg_sh),a
        ld a,120
        ld (reg_len),a
        ld a,(px)
        ld (reg_x0),a
        ld a,(py)
        ld (reg_y0),a
        ; disparo principal
        ld a,(pweap)
        or a
        jr z,sp_akshot
        ld a,(pdir)
        call fire_dir
        jr sp_eval
sp_akshot:
        ld a,(pdir)
        call fire_dir_spr
sp_eval:
        cp 3
        jr nc,sp_gotbot
        ld (sp_res),a
        ld a,(hitx)
        ld (sp_hx),a
        ld a,(hity)
        ld (sp_hy),a
        ; asistencia: dir-1
        ld a,(pdir)
        dec a
        and 15
        call fire_dir
        cp 3
        jr nc,sp_gotbot
        ; asistencia: dir+1
        ld a,(pdir)
        inc a
        and 15
        call fire_dir
        cp 3
        jr nc,sp_gotbot
        ; ninguno: restaurar resultado original
        ld a,(sp_res)
        ld (ray_res),a
        ld a,(sp_hx)
        ld (hitx),a
        ld a,(sp_hy)
        ld (hity),a
        jr sp_trace
sp_gotbot:
        ld (ray_res),a
sp_trace:
        call add_tracers
        ld a,(ray_res)
        cp 3
        ret c
        sub 2
        jp hitbot

; fire_dir: A = dir -> prepara reg_dx/reg_dy y llama ray -> A
fire_dir:
        ld e,a
        ld d,0
        ld hl,DX16
        add hl,de
        ld a,(hl)
        ld (reg_dx),a
        ld hl,DY16
        add hl,de
        ld a,(hl)
        ld (reg_dy),a
        jp ray

; fire_dir_spr: como fire_dir pero con dispersion +-1 (AK)
fire_dir_spr:
        ld e,a
        ld d,0
        ld hl,DX16
        add hl,de
        ld a,(hl)
        ld (reg_dx),a
        ld hl,DY16
        add hl,de
        ld a,(hl)
        ld (reg_dy),a
        call prng
        and 1
        add a,a
        dec a
        ld b,a
        ld a,(reg_dx)
        add a,b
        ld (reg_dx),a
        call prng
        and 1
        add a,a
        dec a
        ld b,a
        ld a,(reg_dy)
        add a,b
        ld (reg_dy),a
        jp ray

; ---------------------------------------------------------------------------
; ray: rayo desde reg_x0/reg_y0 con direccion reg_dx/reg_dy, reg_len pasos
;   salida A: 0 nada, 1 muro, 2 jugador, 3..5 bot (slot+2)
;   hitx/hity = punto de impacto
; ---------------------------------------------------------------------------
ray:    ld a,(reg_dx)
        ld l,a
        ld h,0
        bit 7,a
        jr z,ry1
        dec h
ry1:    add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld (ray_sx),hl
        ld a,(reg_dy)
        ld l,a
        ld h,0
        bit 7,a
        jr z,ry2
        dec h
ry2:    add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld (ray_sy),hl
        ld hl,0
        ld (ray_x),hl
        ld (ray_y),hl
        ld a,(reg_x0)
        ld (ray_x+1),a
        ld a,(reg_y0)
        ld (ray_y+1),a
        ld a,(reg_len)
        ld (ray_n),a
ry_loop:
        ld hl,(ray_x)
        ld de,(ray_sx)
        add hl,de
        ld (ray_x),hl
        ld a,h
        ld (ray_ix),a
        ld hl,(ray_y)
        ld de,(ray_sy)
        add hl,de
        ld (ray_y),hl
        ld a,h
        ld (ray_iy),a
        ld a,(ray_ix)
        srl a
        srl a
        srl a
        cp 32
        jr nc,ry_wall
        ld c,a
        ld a,(ray_iy)
        srl a
        srl a
        srl a
        cp 21
        jr nc,ry_wall
        ld b,a
        call tptr
        call issolid
        or a
        jr nz,ry_wall
        ld a,(ray_smk)
        or a
        jr z,ry_nosmk
        ld a,(ray_ix)
        ld b,a
        ld a,(ray_iy)
        ld c,a
        call smk_block
        or a
        jr nz,ry_smk
ry_nosmk:
        call ray_ent
        or a
        jr nz,ry_hit
        ld a,(ray_n)
        dec a
        ld (ray_n),a
        jr nz,ry_loop
        xor a
        ret
ry_smk: ld a,6
        jr ry_hit
ry_wall:
        ld a,1
ry_hit: ld (ray_res),a
        ld a,(ray_ix)
        ld (hitx),a
        ld a,(ray_iy)
        ld (hity),a
        ld a,(ray_res)
        ret

; ray_ent: comprueba entidades en (ray_ix, ray_iy) -> A = 0 o resultado
ray_ent:
        ld a,(reg_sh)
        or a
        jr z,re_bots
        ld a,(pdead)
        or a
        jr nz,re_bots
        ld a,(px)
        ld c,a
        ld a,(ray_ix)
        call near
        jr nc,re_bots
        ld a,(py)
        ld c,a
        ld a,(ray_iy)
        call near
        jr nc,re_bots
        ld a,2
        ret
re_bots:
        ld hl,EBOT
        ld b,1
re_bl:  push bc
        push hl
        ld a,(reg_sh)
        cp b
        jr z,re_nx
        push hl
        ld de,8
        add hl,de
        ld a,(hl)
        pop hl
        or a
        jr z,re_nx
        ld a,(hl)
        ld c,a
        ld a,(ray_ix)
        call near
        jr nc,re_nx
        inc hl
        ld a,(hl)
        ld c,a
        dec hl
        ld a,(ray_iy)
        call near
        jr nc,re_nx
        pop hl
        pop bc
        ld a,b
        add a,2
        ret
re_nx:  pop hl
        pop bc
        ld de,32
        add hl,de
        inc b
        ld a,b
        cp 4
        jr nz,re_bl
        xor a
        ret

; ---------------------------------------------------------------------------
; add_shot: B = x, C = y -> busca hueco y añade trazadora (ttl 2)
add_shot:
        ld (as_xy),bc
        push bc
        ld hl,sh_ttl
        ld b,8
        ld de,0
as_l:   ld a,(hl)
        or a
        jr z,as_ok
        inc hl
        inc de
        djnz as_l
        pop bc
        ret
as_ok:  pop bc
        ld hl,sh_ttl
        add hl,de
        ld (hl),2
        ld hl,sh_x
        add hl,de
        ld a,b
        ld (hl),a
        ld hl,sh_y
        add hl,de
        ld a,c
        ld (hl),a
        ret

; add_tracers: 3 puntos entre (reg_x0,reg_y0) y (hitx,hity)
add_tracers:
        ld a,(hitx)
        ld (tr_dx),a
        ld a,(hitx)
        ld b,a
        ld a,(reg_x0)
        ld (tr_sx),a
        sub b
        neg
        ld (tr_dx),a          ; hitx - x0 (mod 256, se usa con signo por >>)
        ld a,(hity)
        ld (tr_dy),a
        ld b,a
        ld a,(reg_y0)
        ld (tr_sy),a
        sub b
        neg
        ld (tr_dy),a
        ; punto 1 = x0 + dx/2
        ld a,(tr_dx)
        sra a
        ld c,a
        ld a,(tr_sx)
        add a,c
        ld b,a
        ld a,(tr_dy)
        sra a
        ld c,a
        ld a,(tr_sy)
        add a,c
        ld c,a
        push bc
        call add_shot
        pop bc
        ; punto 2 = p1 + dx/4
        ld a,(tr_dx)
        sra a
        sra a
        add a,b
        ld b,a
        ld a,(tr_dy)
        sra a
        sra a
        add a,c
        ld c,a
        push bc
        call add_shot
        pop bc
        ; punto 3 = impacto
        ld a,(hitx)
        ld b,a
        ld a,(hity)
        ld c,a
        jp add_shot

; ---------------------------------------------------------------------------
; hitbot: A = slot (1..3); aplica reg_dmg (con tirada de cabeza)
hitbot:        ld (hb_slot),a
        call botptr
        ld (hb_ptr),hl
        ld a,(nohs)
        or a
        jr nz,hb_nh
        call prng
        and 3
        jr nz,hb_nh
        ld a,(reg_dmg)
        add a,a
        ld (reg_dmg),a
hb_nh:  ld hl,(hb_ptr)
        ld de,6
        add hl,de
        ld a,(hl)              ; armadura
        or a
        jr z,hb_arm0
        srl a
        ld (hl),a
        ld a,(reg_dmg)
        srl a
        ld (reg_dmg),a
hb_arm0:
        ld hl,(hb_ptr)
        ld de,5
        add hl,de
        ld a,(hl)              ; vida
        ld b,a
        ld a,(reg_dmg)
        cp b
        jr nc,hb_kill
        ld c,a
        ld a,b
        sub c
        ld (hl),a
        ret
hb_kill:
        ld (hl),0
        ld hl,(hb_ptr)
        ld de,8
        add hl,de
        ld (hl),0              ; estado muerto
        dec hl
        ld a,(hl)              ; nivel
        inc a
        cp 10
        jr c,hb_lvl
        ld a,9
hb_lvl: ld (hl),a
        add a,a
        ld b,a
        ld a,34
        sub b
        jr nc,hb_rs
        ld a,8
hb_rs:  ld hl,(hb_ptr)
        ld de,20
        add hl,de
        ld (hl),a              ; respawn
        ld hl,(score)
        ld de,100
        add hl,de
        ld (score),hl
        ld a,(kills)
        inc a
        ld (kills),a
        ld a,(px)
        ld (spotx),a
        ld a,(py)
        ld (spoty),a
        ld a,150
        ld (spotc),a
        ld hl,(hb_ptr)
        ld de,18
        add hl,de
        ld a,(px)
        ld (hl),a
        inc hl
        ld a,(py)
        ld (hl),a
        ; explosión de sangre visual: 2 trazadoras
        ret

; ---------------------------------------------------------------------------
; dmg_player: A = daño recibido (escudo reduce a la mitad)
dmg_player:
        ld (dp_dmg),a
        ld a,(parm)
        or a
        jr z,dp_na
        srl a
        ld (parm),a
        ld a,(dp_dmg)
        srl a
        ld (dp_dmg),a
dp_na:  ld a,(php)
        ld b,a
        ld a,(dp_dmg)
        cp b
        jr nc,dp_kill
        ld c,a
        ld a,b
        sub c
        ld (php),a
        ret
dp_kill:
        xor a
        ld (php),a
        ld a,1
        ld (pdead),a
        ; los policias aprenden del jugador: +1 nivel (max 9)
        ld hl,EBOT+7
        ld b,3
dpk_l:  ld a,(hl)
        cp 9
        jr nc,dpk_n
        inc a
        ld (hl),a
dpk_n:  ld de,32
        add hl,de
        djnz dpk_l
        ret

; ---------------------------------------------------------------------------
; p3b_gren.asm — granadas (humo/flash/frag), humo, trazadoras
; ---------------------------------------------------------------------------

; throw_gren: A = tipo (1 humo, 2 flash, 3 frag) hacia pdir
throw_gren:
        ld (tg_type),a
        ld a,(pdir)
        ld e,a
        ld d,0
        ld hl,DX16
        add hl,de
        ld a,(hl)
        sla a
        sla a
        ld (tg_vx),a
        ld hl,DY16
        add hl,de
        ld a,(hl)
        sla a
        sla a
        ld (tg_vy),a
        ld hl,gn_act
        ld b,3
        ld c,0
tg_f:   ld a,(hl)
        or a
        jr z,tg_ok
        inc hl
        inc c
        djnz tg_f
        ret
tg_ok:  ld a,c
        ld e,a
        ld d,0
        ld hl,gn_act
        add hl,de
        ld (hl),1
        ld hl,gn_x
        add hl,de
        ld a,(px)
        ld (hl),a
        ld hl,gn_y
        add hl,de
        ld a,(py)
        ld (hl),a
        ld hl,gn_vx
        add hl,de
        ld a,(tg_vx)
        ld (hl),a
        ld hl,gn_vy
        add hl,de
        ld a,(tg_vy)
        ld (hl),a
        ld hl,gn_fz
        add hl,de
        ld a,(tg_type)
        cp 3
        ld a,28
        jr nz,tg_fz
        ld a,40
tg_fz:  ld (hl),a
        ld hl,gn_ty
        add hl,de
        ld a,(tg_type)
        ld (hl),a
        ld hl,gn_fx
        add hl,de
        ld (hl),0
        ld hl,gn_fy
        add hl,de
        ld (hl),0
        ret

; ---- ejes de granada: usan gn_i como indice
ug_axx: ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_fx
        add hl,de
        ld a,(hl)
        ld (g_fr),a
        ld hl,gn_vx
        add hl,de
        ld a,(hl)
        ld (g_v),a
        ld b,a
        ld a,(g_fr)
        add a,b
        ld c,a
        sra a
        sra a
        sra a
        sra a
        ld (g_d),a
        ld a,c
        and 15
        ld hl,gn_fx
        add hl,de
        ld (hl),a
        ld a,(g_d)
        or a
        ret z
        ld hl,gn_x
        add hl,de
        ld a,(hl)
        ld b,a
        ld a,(g_d)
        add a,b
        ld (g_new),a
        ld a,(g_d)
        bit 7,a
        jr nz,ug_xneg
        ld a,(g_new)
        add a,3
        jr ug_xchk
ug_xneg:
        ld a,(g_new)
        sub 3
ug_xchk:
        ld b,a
        ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_y
        add hl,de
        ld c,(hl)
        call tc
        or a
        jr z,ug_xok
        ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_vx
        add hl,de
        ld (hl),0
        ret
ug_xok: ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_x
        add hl,de
        ld a,(g_new)
        ld (hl),a
        ret

ug_axy: ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_fy
        add hl,de
        ld a,(hl)
        ld (g_fr),a
        ld hl,gn_vy
        add hl,de
        ld a,(hl)
        ld (g_v),a
        ld b,a
        ld a,(g_fr)
        add a,b
        ld c,a
        sra a
        sra a
        sra a
        sra a
        ld (g_d),a
        ld a,c
        and 15
        ld hl,gn_fy
        add hl,de
        ld (hl),a
        ld a,(g_d)
        or a
        ret z
        ld hl,gn_y
        add hl,de
        ld a,(hl)
        ld b,a
        ld a,(g_d)
        add a,b
        ld (g_new),a
        ld a,(g_d)
        bit 7,a
        jr nz,ug_yneg
        ld a,(g_new)
        add a,3
        jr ug_ychk
ug_yneg:
        ld a,(g_new)
        sub 3
ug_ychk:
        ld c,a
        ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_x
        add hl,de
        ld b,(hl)
        call tc
        or a
        jr z,ug_yok
        ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_vy
        add hl,de
        ld (hl),0
        ret
ug_yok: ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_y
        add hl,de
        ld a,(g_new)
        ld (hl),a
        ret

; upd_gn: mueve granadas, mecha, explosion
upd_gn: xor a
        ld (gn_i),a
ug_l:   ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_act
        add hl,de
        ld a,(hl)
        or a
        jr z,ug_next
        call ug_axx
        call ug_axy
        ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_fz
        add hl,de
        ld a,(hl)
        dec a
        ld (hl),a
        jr nz,ug_next
        call boom
ug_next:
        ld a,(gn_i)
        inc a
        ld (gn_i),a
        cp 3
        jr nz,ug_l
        ret

; boom: explosion de la granada gn_i
boom:   ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_x
        add hl,de
        ld a,(hl)
        ld (efx_x),a
        ld hl,gn_y
        add hl,de
        ld a,(hl)
        ld (efx_y),a
        ld hl,gn_act
        add hl,de
        ld (hl),0
        ; borrar el punto
        ld a,(efx_x)
        ld b,a
        ld a,(efx_y)
        ld c,a
        call erasegr
        ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_ty
        add hl,de
        ld a,(hl)
        cp 1
        jr z,boom_smk
        cp 2
        jr z,boom_fls
        jp boom_frg

; ---- humo: ocupa un slot de humo
boom_smk:
        ld hl,sm_act
        ld b,3
        ld c,0
bsl:    ld a,(hl)
        or a
        jr z,bsok
        inc hl
        inc c
        djnz bsl
        ret
bsok:   ld a,c
        ld e,a
        ld d,0
        ld hl,sm_act
        add hl,de
        ld (hl),1
        ld hl,sm_x
        add hl,de
        ld a,(efx_x)
        ld (hl),a
        ld hl,sm_y
        add hl,de
        ld a,(efx_y)
        ld (hl),a
        ld hl,sm_ttl
        add hl,de
        ld (hl),200
        ret

; ---- flash: ciega a bots y jugador por distancia
boom_fls:
        call flash_affect
        ret

; flash_affect: usa efx_x / efx_y
flash_affect:
        ld hl,EBOT
        ld (ai_ptr),hl
        ld a,3
        ld (ai_i),a
fa_l:   ld hl,(ai_ptr)
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        ld c,a
        dec hl
        push hl
        ld a,(efx_x)
        ld d,a
        ld a,(efx_y)
        ld e,a
        call dist
        pop hl
        cp 72
        jr nc,fa_next
        ld de,8
        add hl,de
        ld a,(hl)
        or a
        jr z,fa_next
        ld (hl),2
        inc hl
        ld (hl),64
fa_next:
        ld hl,(ai_ptr)
        ld de,32
        add hl,de
        ld (ai_ptr),hl
        ld a,(ai_i)
        dec a
        ld (ai_i),a
        jr nz,fa_l
        ld a,(pdead)
        or a
        ret nz
        ld a,(efx_x)
        ld d,a
        ld a,(efx_y)
        ld e,a
        ld a,(px)
        ld b,a
        ld a,(py)
        ld c,a
        call dist
        cp 64
        ret nc
        ld a,36
        ld (pblind),a
        ret

; ---- frag: daño por radio + destello blanco
boom_frg:
        ld a,2
        ld (flashT),a
        ld hl,EBOT
        ld (ai_ptr),hl
        ld a,3
        ld (ai_i),a
fr_l:   ld hl,(ai_ptr)
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        ld c,a
        dec hl
        push hl
        ld a,(efx_x)
        ld d,a
        ld a,(efx_y)
        ld e,a
        call dist
        pop hl
        cp 46
        jr nc,fr_next
        ld b,a
        ld a,46
        sub b
        add a,a
        jr z,fr_next
        ld (reg_dmg),a
        ld a,1
        ld (nohs),a
        ld a,(ai_i)
        push hl
        call hitbot
        pop hl
        xor a
        ld (nohs),a
fr_next:
        ld hl,(ai_ptr)
        ld de,32
        add hl,de
        ld (ai_ptr),hl
        ld a,(ai_i)
        dec a
        ld (ai_i),a
        jr nz,fr_l
        ld a,(pdead)
        or a
        ret nz
        ld a,(efx_x)
        ld d,a
        ld a,(efx_y)
        ld e,a
        ld a,(px)
        ld b,a
        ld a,(py)
        ld c,a
        call dist
        cp 46
        ret nc
        ld b,a
        ld a,46
        sub b
        add a,a
        jp dmg_player

; ---------------------------------------------------------------------------
; smk_block: B = x, C = y -> A != 0 si el punto esta dentro de un humo
smk_block:
        xor a
        ld (sm_hit),a
        ld (sm_i),a
sb_l:   ld a,(sm_i)
        ld e,a
        ld d,0
        ld hl,sm_act
        add hl,de
        ld a,(hl)
        or a
        jr z,sb_next
        ld hl,sm_x
        add hl,de
        ld a,(hl)
        ld (sb_cx),a
        ld hl,sm_y
        add hl,de
        ld a,(hl)
        ld e,a
        ld a,(sb_cx)
        ld d,a
        push bc
        call dist
        pop bc
        cp 18
        jr nc,sb_next
        ld a,1
        ld (sm_hit),a
        ret
sb_next:
        ld a,(sm_i)
        inc a
        ld (sm_i),a
        cp 3
        jr nz,sb_l
        ld a,(sm_hit)
        ret

; upd_sm: decrementa duracion de los humos
upd_sm: xor a
        ld (sm_i),a
us_l:   ld a,(sm_i)
        ld e,a
        ld d,0
        ld hl,sm_act
        add hl,de
        ld a,(hl)
        or a
        jr z,us_next
        ld hl,sm_ttl
        add hl,de
        ld a,(hl)
        dec a
        ld (hl),a
        jr nz,us_next
        ld hl,sm_act
        add hl,de
        ld (hl),0
us_next:
        ld a,(sm_i)
        inc a
        ld (sm_i),a
        cp 3
        jr nz,us_l
        ret

; smkcell: B = fila, C = col -> pinta celda de humo
smkcell:
        ld a,b
        ld (sc_r),a
        ld a,c
        ld (sc_c),a
        ld a,b
        call rowc
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,c
        ld l,a
        ld h,0
        add hl,de
        ld de,SMKPAT
        ld b,8
smk_l:  ld a,(de)
        ld (hl),a
        inc de
        inc h
        djnz smk_l
        ld a,(sc_r)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,(sc_c)
        ld e,a
        ld d,0
        add hl,de
        ld de,SCRATT
        add hl,de
        ld (hl),0x38
        ret

; smk_all: A = modo (0 = restaurar celdas, 1 = pintar humo)
smk_all:
        ld (ds_mode),a
        xor a
        ld (sm_i),a
sa_l:   ld a,(sm_i)
        ld e,a
        ld d,0
        ld hl,sm_act
        add hl,de
        ld a,(hl)
        or a
        jp z,sa_next
        ld hl,sm_x
        add hl,de
        ld a,(hl)
        ld (ds_x),a
        ld hl,sm_y
        add hl,de
        ld a,(hl)
        ld (ds_y),a
        ; fila inicial
        ld a,(ds_y)
        cp 18
        jr c,sa_r0
        sub 18
        srl a
        srl a
        srl a
        jr sa_rs
sa_r0:  xor a
sa_rs:  ld (ds_r),a
        ; fila final
        ld a,(ds_y)
        cp 150
        jr nc,sa_r1c
        add a,18
        srl a
        srl a
        srl a
        cp 21
        jr c,sa_r1o
sa_r1c: ld a,20
sa_r1o: ld (ds_r1),a
sa_row:
        ; columna inicial
        ld a,(ds_x)
        cp 18
        jr c,sa_c0
        sub 18
        srl a
        srl a
        srl a
        jr sa_cs
sa_c0:  xor a
sa_cs:  ld (ds_c),a
        ; columna final
        ld a,(ds_x)
        cp 238
        jr nc,sa_c1c
        add a,18
        srl a
        srl a
        srl a
        jr sa_c1o
sa_c1c: ld a,31
sa_c1o: ld (ds_c1),a
sa_col:
        ld a,(ds_c)
        add a,a
        add a,a
        add a,a
        add a,4
        ld b,a
        ld a,(ds_r)
        add a,a
        add a,a
        add a,a
        add a,4
        ld c,a
        ld a,(ds_x)
        ld d,a
        ld a,(ds_y)
        ld e,a
        call dist
        cp 19
        jr nc,sa_cn
        ld a,(ds_r)
        ld b,a
        ld a,(ds_c)
        ld c,a
        ld a,(ds_mode)
        or a
        jr nz,sa_paint
        call recell
        jr sa_cn
sa_paint:
        call smkcell
sa_cn:  ld a,(ds_c)
        inc a
        ld (ds_c),a
        ld hl,ds_c1
        cp (hl)
        jr c,sa_col
        jr z,sa_col
        ld a,(ds_r)
        inc a
        ld (ds_r),a
        ld hl,ds_r1
        cp (hl)
        jr c,sa_row
        jr z,sa_row
sa_next:
        ld a,(sm_i)
        inc a
        ld (sm_i),a
        cp 3
        jp nz,sa_l
        ret

; upd_shots: decrementa ttl de trazadoras
upd_shots:
        ld hl,sh_ttl
        ld b,8
usx_l:  ld a,(hl)
        or a
        jr z,usx_n
        dec a
        ld (hl),a
usx_n:  inc hl
        djnz usx_l
        ret

; ---------------------------------------------------------------------------
; p3c_draw.asm — borrar/pintar entidades (jugador, bots, granadas, puntos)
; ---------------------------------------------------------------------------

; erase_player: restaura las celdas bajo el sprite del jugador
erase_player:
        ld a,(pdead)
        or a
        ret nz
        ld a,(px)
        sub 8
        ld b,a
        ld a,(py)
        sub 8
        ld c,a
        jp erase16

; draw_player: pinta el sprite del jugador
draw_player:
        ld a,(pdead)
        or a
        ret nz
        ld a,(pdir)
        srl a
        and 7
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,SPRT
        add hl,de
        ld (SPRPTR),hl
        ld a,(px)
        sub 8
        ld (SPRX0),a
        ld a,(py)
        sub 8
        ld (SPRY0),a
        ld a,0x47
        ld (SPRATTR),a
        jp draw16

; erase_bots: restaura celdas de los bots vivos
erase_bots:
        ld hl,EBOT
        ld (ai_ptr),hl
        ld a,1
        ld (ai_i),a
eb_l:   ld hl,(ai_ptr)
        push hl
        ld de,8
        add hl,de
        ld a,(hl)
        pop hl
        or a
        jr z,eb_next
        ld a,(hl)
        ld (db_x),a
        inc hl
        ld a,(hl)
        ld (db_y),a
        ld a,(db_x)
        sub 8
        ld b,a
        ld a,(db_y)
        sub 8
        ld c,a
        call erase16
eb_next:
        ld hl,(ai_ptr)
        ld de,32
        add hl,de
        ld (ai_ptr),hl
        ld a,(ai_i)
        inc a
        ld (ai_i),a
        cp 4
        jr nz,eb_l
        ret

; draw_bots: pinta los bots vivos
draw_bots:
        ld hl,EBOT
        ld (ai_ptr),hl
        ld a,1
        ld (ai_i),a
drb_l:  ld hl,(ai_ptr)
        push hl
        ld de,8
        add hl,de
        ld a,(hl)
        pop hl
        or a
        jr z,drb_next
        ld a,(hl)
        ld (db_x),a
        inc hl
        ld a,(hl)
        ld (db_y),a
        dec hl
        push hl
        ld de,4
        add hl,de
        ld a,(hl)              ; dir
        pop hl
        srl a
        and 7
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,SPRT+512
        add hl,de
        ld (SPRPTR),hl
        ld a,(db_x)
        sub 8
        ld (SPRX0),a
        ld a,(db_y)
        sub 8
        ld (SPRY0),a
        ld hl,(ai_ptr)
        ld de,8
        add hl,de
        ld a,(hl)
        cp 2
        jr z,drb_bl
        cp 3
        jr z,drb_df
        ld a,0x45
        jr drb_set
drb_bl: ld a,0x46
        jr drb_set
drb_df: ld a,0x42
drb_set:
        ld (SPRATTR),a
        call draw16
drb_next:
        ld hl,(ai_ptr)
        ld de,32
        add hl,de
        ld (ai_ptr),hl
        ld a,(ai_i)
        inc a
        ld (ai_i),a
        cp 4
        jr nz,drb_l
        ret

; erase_fx: borra granadas y trazadoras
erase_fx:
        xor a
        ld (gn_i),a
efx_l:  ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_act
        add hl,de
        ld a,(hl)
        or a
        jr z,efx_n
        ld hl,gn_x
        add hl,de
        ld a,(hl)
        ld b,a
        ld hl,gn_y
        add hl,de
        ld a,(hl)
        ld c,a
        call erasegr
efx_n:  ld a,(gn_i)
        inc a
        ld (gn_i),a
        cp 3
        jr nz,efx_l
        ld hl,sh_ttl
        ld de,0
        ld b,8
efs_l:  ld a,(hl)
        or a
        jr z,efs_n
        push bc
        push de
        push hl
        ld hl,sh_x
        add hl,de
        ld a,(hl)
        ld (dg_x),a
        ld hl,sh_y
        add hl,de
        ld a,(hl)
        ld c,a
        ld a,(dg_x)
        ld b,a
        call erasegr
        pop hl
        pop de
        pop bc
efs_n:  inc hl
        inc de
        djnz efs_l
        ret

; draw_fx: pinta granadas y trazadoras
draw_fx:
        xor a
        ld (gn_i),a
dfx_l:  ld a,(gn_i)
        ld e,a
        ld d,0
        ld hl,gn_act
        add hl,de
        ld a,(hl)
        or a
        jr z,dfx_n
        ld hl,gn_x
        add hl,de
        ld a,(hl)
        ld b,a
        ld hl,gn_y
        add hl,de
        ld a,(hl)
        ld c,a
        ld hl,gn_ty
        add hl,de
        ld a,(hl)
        cp 1
        jr z,dfx_s
        cp 2
        jr z,dfx_f
        ld a,0x42
        jr dfx_d
dfx_s:  ld a,0x45
        jr dfx_d
dfx_f:  ld a,0x47
dfx_d:  call drawgr
dfx_n:  ld a,(gn_i)
        inc a
        ld (gn_i),a
        cp 3
        jr nz,dfx_l
        ld hl,sh_ttl
        ld de,0
        ld b,8
dfs_l:  ld a,(hl)
        or a
        jr z,dfs_n
        push bc
        push de
        push hl
        ld hl,sh_x
        add hl,de
        ld a,(hl)
        ld (dg_x),a
        ld hl,sh_y
        add hl,de
        ld a,(hl)
        ld c,a
        ld a,(dg_x)
        ld b,a
        ld a,0x47
        call drawgr
        pop hl
        pop de
        pop bc
dfs_n:  inc hl
        inc de
        djnz dfs_l
        ret

; ---------------------------------------------------------------------------
; p4_ai.asm — policias: vision, ruta BFS, movimiento, disparo, desactivar
; ---------------------------------------------------------------------------

; pcell: B = x, C = y -> HL = celda (fila*32+col)
pcell:  ld a,b
        srl a
        srl a
        srl a
        ld (pc_col),a
        ld a,c
        srl a
        srl a
        srl a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,(pc_col)
        ld e,a
        ld d,0
        add hl,de
        ret

; aimdir: B,C = origen (x1,y1); D,E = destino (x2,y2) -> A = dir 0..15
aimdir: ld h,b
        ld a,d
        sub h
        ld l,a
        ld h,0
        jr nc,am1
        ld h,0xFF
am1:    push hl
        ld h,c
        ld a,e
        sub h
        ld l,a
        ld h,0
        jr nc,am2
        ld h,0xFF
am2:    ld d,h
        ld e,l
        pop hl
        jp dirto

; ---------------------------------------------------------------------------
; cellpad: HL = celda 32-ancha (0..671) -> HL = indice relleno (34x23)
cellpad:
        ld a,l
        and 31
        ld c,a                  ; col
        ld a,h
        add a,a
        add a,a
        add a,a
        ld b,a
        ld a,l
        srl a
        srl a
        srl a
        srl a
        srl a
        add a,b                 ; A = fila (0..20)
        ld l,a
        ld h,0
        add hl,hl               ; 2r
        push hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; 32r
        pop de
        add hl,de               ; 34r
        ld e,c
        ld d,0
        add hl,de               ; + col
        ld de,35                ; + 34 + 1
        add hl,de
        ret

; pad2cell: HL = indice relleno -> HL = celda 32-ancha
pad2cell:
        ld d,0
p2c_l:  ld a,h
        or a
        jr nz,p2c_s
        ld a,l
        cp 34
        jr c,p2c_d
p2c_s:  ld a,l
        sub 34
        ld l,a
        jr nc,p2c_n
        dec h
p2c_n:  inc d
        jr p2c_l
p2c_d:  ld a,l
        dec a
        ld c,a                  ; col
        ld a,d
        dec a                   ; fila
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; fila*32
        ld e,c
        ld d,0
        add hl,de
        ret

; bfs: rellena bfs_v (34x23) desde bfs_s0 hasta bfs_goal
bfs:    ld hl,(bfs_s0)
        call cellpad
        ld (bfs_s0p),hl
        ld hl,(bfs_goal)
        call cellpad
        ld (bfs_gp),hl
        ld hl,bfs_v
        ld de,bfs_v+1
        ld bc,781
        ld (hl),0xFF
        ldir
        ld de,(bfs_s0p)
        ld hl,bfs_v
        add hl,de
        ld (hl),0xFE
        ld hl,(bfs_s0p)
        ld (bfs_q),hl
        ld hl,0
        ld (bfs_head),hl
        ld hl,2
        ld (bfs_tail),hl
bfs_l:  ld hl,(bfs_head)
        ld de,(bfs_tail)
        or a
        sbc hl,de
        ret z
        ld hl,(bfs_head)
        ld de,bfs_q
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (bfs_cell),de
        ld hl,(bfs_head)
        inc hl
        inc hl
        ld (bfs_head),hl
        xor a
        ld (bfs_d),a
bfs_dl: ld a,(bfs_d)
        add a,a
        ld e,a
        ld d,0
        ld hl,BFSD
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,(bfs_cell)
        add hl,de
        ld (bfs_nb),hl
        ld de,bfs_v
        add hl,de
        ld a,(hl)
        cp 0xFF
        jp nz,bfs_dn
        push hl
        ld de,WALK
        ld hl,(bfs_nb)
        add hl,de
        ld a,(hl)
        or a
        pop hl
        jp nz,bfs_dn
        ld a,(bfs_d)
        xor 1
        ld (hl),a
        ld hl,(bfs_tail)
        ld de,bfs_q
        add hl,de
        ld de,(bfs_nb)
        ld (hl),e
        inc hl
        ld (hl),d
        ld hl,(bfs_tail)
        inc hl
        inc hl
        ld (bfs_tail),hl
        ld hl,(bfs_nb)
        ld de,(bfs_gp)
        or a
        sbc hl,de
        ret z
bfs_dn: ld a,(bfs_d)
        inc a
        ld (bfs_d),a
        cp 4
        jp nz,bfs_dl
        jp bfs_l

; bfs_path: ruta (indices rellenos) desde bfs_goal hasta bfs_s0 -> bpath en celdas
bfs_path:
        ld a,(bp_slot)
        dec a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,bpath
        add hl,de
        ld (bp_cur),hl
        ld hl,(bfs_gp)
        ld (bp_idx),hl
        xor a
        ld (bp_n),a
bp_l:   ld hl,(bp_idx)
        ld de,(bfs_s0p)
        or a
        sbc hl,de
        jr z,bp_done
        ld a,(bp_n)
        cp 8
        jr z,bp_done
        ld hl,(bp_idx)
        call pad2cell
        push hl
        ld a,(bp_n)
        add a,a
        ld e,a
        ld d,0
        ld hl,(bp_cur)
        add hl,de
        pop de
        ld (hl),e
        inc hl
        ld (hl),d
        ld a,(bp_n)
        inc a
        ld (bp_n),a
        ld hl,bfs_v
        ld de,(bp_idx)
        add hl,de
        ld a,(hl)
        cp 0xFF
        jr z,bp_done
        cp 0xFE
        jr z,bp_done
        add a,a
        ld e,a
        ld d,0
        ld hl,BFSD
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,(bp_idx)
        add hl,de
        ld (bp_idx),hl
        jr bp_l
bp_done:
        ld a,(bp_n)
        ld hl,(bp_ptr)
        ld de,13
        add hl,de
        ld (hl),a
        or a
        jr z,bp_cero
        dec a
        inc hl
        ld (hl),a
        ret
bp_cero:
        inc hl
        ld (hl),0
        ret


; mkfield: HL = celda objetivo -> llena FIELD (782) con la direccion hacia el objetivo
mkfield:
        ld (bfs_s0),hl
        ld hl,0xFFFF
        ld (bfs_goal),hl
        call bfs
        ld hl,bfs_v
        ld de,FIELD
        ld bc,782
        ldir
        ret

; ---------------------------------------------------------------------------

; ---------------------------------------------------------------------------
; p4b_ai.asm — vision, tick del bot, movimiento, disparo, desactivar
; ---------------------------------------------------------------------------

; bot_look: HL = bot base, B = slot -> A = 1 si ve al jugador
bot_look:
        ld (bl_ptr),hl
        ld a,b
        ld (bl_slot),a
        ld a,(hl)
        ld (bl_bx),a
        inc hl
        ld a,(hl)
        ld (bl_by),a
        dec hl
        ; dx = px - bx (16 bits, >>3)
        ld a,(px)
        ld l,a
        ld h,0
        push hl
        ld a,(bl_bx)
        ld e,a
        ld d,0
        pop hl
        or a
        sbc hl,de
        sra h
        rr l
        sra h
        rr l
        sra h
        rr l
        ld a,l
        ld (reg_dx),a
        ; dy = py - by (16 bits, >>3)
        ld a,(py)
        ld l,a
        ld h,0
        push hl
        ld a,(bl_by)
        ld e,a
        ld d,0
        pop hl
        or a
        sbc hl,de
        sra h
        rr l
        sra h
        rr l
        sra h
        rr l
        ld a,l
        ld (reg_dy),a
        ld a,(reg_dx)
        or a
        jr nz,bl_ray
        ld a,(reg_dy)
        or a
        jr nz,bl_ray
        ld a,1
        ret
bl_ray: ld a,(bl_slot)
        ld (reg_sh),a
        ld a,1
        ld (ray_smk),a
        ld a,140
        ld (reg_len),a
        ld a,(bl_bx)
        ld (reg_x0),a
        ld a,(bl_by)
        ld (reg_y0),a
        call ray
        push af
        xor a
        ld (ray_smk),a
        pop af
        cp 2
        jr nz,bl_no
        ld a,1
        ret
bl_no:  xor a
        ret

; ---------------------------------------------------------------------------
; bt_respawn: reaparece el bot ai_i

; spfind: elige un punto de aparicion no ocupado -> B,C
spfind: ld a,3
        call rndB
        ld (sp_try),a
        ld a,3
        ld (sp_att),a
spl_l:  ld a,(sp_try)
        add a,a
        ld e,a
        ld d,0
        ld hl,SPAWNS
        add hl,de
        ld a,(hl)
        ld (sp_cx),a
        inc hl
        ld a,(hl)
        ld (sp_cy),a
        ld hl,EBOT
        ld b,3
spl_b:  push bc
        push hl
        ld de,8
        add hl,de
        ld a,(hl)
        pop hl
        or a
        jr z,spl_next
        ld a,(sp_cx)
        ld d,a
        ld a,(hl)
        sub d
        jr nc,sx1
        neg
sx1:    cp 14
        jr nc,spl_next
        push hl
        inc hl
        ld a,(sp_cy)
        ld d,a
        ld a,(hl)
        pop hl
        sub d
        jr nc,sy1
        neg
sy1:    cp 14
        jr c,spl_occ
spl_next:
        ld de,32
        add hl,de
        pop bc
        djnz spl_b
        jr spl_free
spl_occ:
        pop bc
        ld a,(sp_att)
        dec a
        ld (sp_att),a
        jr z,spl_free
        ld a,(sp_try)
        inc a
        cp 3
        jr c,spl_t3
        xor a
spl_t3: ld (sp_try),a
        jp spl_l
spl_free:
        ld a,(sp_cx)
        ld b,a
        ld a,(sp_cy)
        ld c,a
        ret

bt_respawn:
        ld a,(ai_i)
        call botptr
        ld (ai_ptr),hl
        call spfind
        ld hl,(ai_ptr)
        ld (hl),b
        inc hl
        ld (hl),c
        inc hl
        ld (hl),0
        inc hl
        ld (hl),0
        inc hl
        ld (hl),0
        inc hl
        ld (hl),100            ; vida
        inc hl
        inc hl
        ld a,(hl)              ; nivel
        sla a
        sla a
        sla a
        add a,24
        cp 89
        jr c,btr_a
        ld a,88
btr_a:  dec hl
        ld (hl),a              ; armadura
        inc hl
        inc hl
        ld (hl),1              ; estado
        inc hl
        ld (hl),0              ; btmr
        inc hl
        ld (hl),16             ; cooldown inicial
        inc hl
        ld (hl),0              ; bsees
        inc hl
        ld (hl),0
        inc hl
        ld (hl),0              ; bpathn
        inc hl
        ld (hl),0              ; bpathi
        inc hl
        ld (hl),1              ; bneed
        inc hl
        ld (hl),0              ; bgx
        inc hl
        ld (hl),0              ; bgy
        inc hl
        inc hl
        inc hl
        ld (hl),0              ; brsp
        inc hl
        ld (hl),1              ; bthink
        ret

; ---------------------------------------------------------------------------
; bt_tick: comportamiento del bot ai_i
bt_tick:
        ld a,(ai_i)
        call botptr
        ld (ai_ptr),hl
        ld de,8
        add hl,de
        ld a,(hl)
        or a
        jr nz,bt_alive
        ; muerto: cuenta atras de reaparicion
        ld de,12
        add hl,de
        ld a,(hl)
        or a
        ret z
        dec a
        ld (hl),a
        ret nz
        jp bt_respawn
bt_alive:
        ld a,(hl)
        cp 2
        jp z,bt_blind
        cp 3
        jp z,bt_defuse
        ; ---- cooldown de disparo
        ld hl,(ai_ptr)
        ld de,10
        add hl,de
        ld a,(hl)
        or a
        jr z,bta_cd0
        dec a
        ld (hl),a
bta_cd0:
        ; ---- mirar cada 4 ticks
        ld hl,(ai_ptr)
        ld de,21
        add hl,de
        ld a,(hl)
        or a
        jr z,bta_look
        dec a
        ld (hl),a
        jr bta_nolook
bta_look:
        ld (hl),4
        ld a,(pdead)
        or a
        jr nz,bta_nolook
        ld hl,(ai_ptr)
        ld a,(ai_i)
        ld b,a
        call bot_look
        ld (bt_see),a
        ld hl,(ai_ptr)
        ld de,11
        add hl,de
        ld a,(bt_see)
        or a
        jr z,bta_nosee
        ld a,(hl)
        cp 30
        jr nc,bta_sw
        inc a
        ld (hl),a
bta_sw: ld hl,(ai_ptr)
        ld de,18
        add hl,de
        ld a,(px)
        ld (hl),a
        inc hl
        ld a,(py)
        ld (hl),a
        jr bta_nolook
bta_nosee:
        ld (hl),0
        ld a,(spotc)
        or a
        jr z,bta_nolook
        ld hl,(ai_ptr)
        ld de,18
        add hl,de
        ld a,(spotx)
        ld (hl),a
        inc hl
        ld a,(spoty)
        ld (hl),a
bta_nolook:
        call bt_move
        call bt_shoot
        jp bt_defuse

; ---------------------------------------------------------------------------
; bt_blind: cegado por flash
bt_blind:
        inc hl
        ld a,(hl)
        dec a
        ld (hl),a
        ret nz
        dec hl
        ld (hl),1
        ld hl,(ai_ptr)
        ld de,11
        add hl,de
        ld (hl),0
        ret

; ---------------------------------------------------------------------------
; bt_move: calcula objetivo, ruta BFS y mueve
bt_move:
        ld hl,(ai_ptr)
        ld de,12
        add hl,de
        ld a,(hl)
        or a
        jr z,bm_rethink
        dec a
        ld (hl),a
        jp bm_go
bm_rethink:
        ld (hl),7
        ld a,(fase)
        cp 1
        jp z,bm_field
        ld a,(bt_see)
        or a
        jr z,bm_mem
        ld a,(px)
        ld b,a
        ld a,(py)
        ld c,a
        jr bm_cell
bm_mem: ld hl,(ai_ptr)
        ld de,18
        add hl,de
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        ld c,a
        or b
        jp z,bm_field
bm_cell:
        call pcell
        ld (bfs_goal),hl
bm_goalok:
        ld hl,(ai_ptr)
        ld de,16
        add hl,de
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        ld c,a
        ld a,(bfs_goal)
        cp b
        jr nz,bm_new
        ld a,(bfs_goal+1)
        cp c
        jr nz,bm_new
        jr bm_path
bm_new: ld hl,(ai_ptr)
        ld de,16
        add hl,de
        ld a,(bfs_goal)
        ld (hl),a
        inc hl
        ld a,(bfs_goal+1)
        ld (hl),a
        ld hl,(ai_ptr)
        ld de,15
        add hl,de
        ld (hl),1
bm_path:
        ld hl,(ai_ptr)
        ld de,15
        add hl,de
        ld a,(hl)
        or a
        jr z,bm_follow
        ld (hl),0
        ld hl,(ai_ptr)
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        ld c,a
        call pcell
        ld (bfs_s0),hl
        ld hl,(ai_ptr)
        ld (bp_ptr),hl
        ld a,(ai_i)
        ld (bp_slot),a
        call bfs
        call bfs_path
bm_go:  ld hl,(ai_ptr)
        ld de,13
        add hl,de
        ld a,(hl)
        or a
        jr nz,bm_follow
        jp bm_field
bm_follow:
        ld hl,(ai_ptr)
        ld de,13
        add hl,de
        ld a,(hl)
        or a
        ret z
        ; base de bpath del slot
        ld a,(ai_i)
        dec a
        add a,a
        add a,a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld hl,bpath
        add hl,de
        ld (bp_cur),hl
        ld hl,(ai_ptr)
        ld de,14
        add hl,de
        ld a,(hl)
        add a,a
        ld e,a
        ld d,0
        ld hl,(bp_cur)
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,e
        and 31
        add a,a
        add a,a
        add a,a
        add a,4
        ld (bt_gx),a
        ld h,d
        ld l,e
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        ld a,l
        add a,a
        add a,a
        add a,a
        add a,4
        ld (bt_gy),a
        ; distancia al centro de la celda
        ld a,(bt_gx)
        ld b,a
        ld a,(bt_gy)
        ld c,a
        ld hl,(ai_ptr)
        ld a,(hl)
        ld d,a
        inc hl
        ld a,(hl)
        ld e,a
        call dist
        cp 7
        jr nc,bm_move
        ld hl,(ai_ptr)
        ld de,14
        add hl,de
        ld a,(hl)
        or a
        jr z,bm_move
        dec a
        ld (hl),a

; bm_field: paso siguiente segun el campo FIELD (hacia A o hacia la bomba)
bm_field:
        ld hl,(ai_ptr)
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        ld c,a
        call pcell
        call cellpad
        ld (bfs_nb),hl
        ld de,FIELD
        add hl,de
        ld a,(hl)
        cp 4
        jr nc,bm_fstuck
        add a,a
        ld e,a
        ld d,0
        ld hl,BFSD
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,(bfs_nb)
        add hl,de
        call pad2cell
        ld a,l
        and 31
        add a,a
        add a,a
        add a,a
        add a,4
        ld (bt_gx),a
        ld a,h
        add a,a
        add a,a
        add a,a
        ld b,a
        ld a,l
        srl a
        srl a
        srl a
        srl a
        srl a
        add a,b
        add a,a
        add a,a
        add a,a
        add a,4
        ld (bt_gy),a
        jp bm_move
bm_fstuck:
        ret

bm_move:
        ld hl,(ai_ptr)
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        ld c,a
        ld a,(bt_gx)
        ld d,a
        ld a,(bt_gy)
        ld e,a
        ; dx, dy con signo
        ld a,d
        sub b
        ld (bm_dx),a
        call absa
        ld h,a
        ld a,e
        sub c
        ld (bm_dy),a
        call absa
        ld l,a
        ; si ya esta en el centro (<=1 px) no moverse
        ld a,h
        cp 2
        jr nc,bmm_lejos
        ld a,l
        cp 2
        ret c
bmm_lejos:
        ; direccion horizontal
        ld a,(bm_dx)
        or a
        jr z,bmm_hz
        bit 7,a
        jr nz,bmm_hl
        xor a
        jr bmm_hs
bmm_hl: ld a,8
        jr bmm_hs
bmm_hz: ld a,0xFF
bmm_hs: ld (bm_hdir),a
        ld a,(bm_dy)
        or a
        jr z,bmm_vz
        bit 7,a
        jr nz,bmm_vu
        ld a,4
        jr bmm_vs
bmm_vu: ld a,12
        jr bmm_vs
bmm_vz: ld a,0xFF
bmm_vs: ld (bm_vdir),a
        ; primero el eje con mayor delta
        ld a,h
        cp l
        jr c,bmm_vfirst
        ld a,(bm_hdir)
        ld (bm_c1),a
        ld a,(bm_vdir)
        ld (bm_c2),a
        jr bmm_go
bmm_vfirst:
        ld a,(bm_vdir)
        ld (bm_c1),a
        ld a,(bm_hdir)
        ld (bm_c2),a
bmm_go: ld a,(bm_c1)
        call bm_try
        ret c
        ld a,(bm_c2)
        call bm_try
        ret c
        ld a,(bm_c2)
        cp 0xFF
        ret z
        add a,8
        and 15
        jp bm_try

; absa: A -> |A|
absa:   or a
        ret p
        neg
        ret

; addstep: D = coord, A = signo (0,1,0xFF) -> A = D + sx*bm_spd
addstep:
        or a
        jr z,ads0
        bit 7,a
        jr nz,adsn
        ld a,d
        ld hl,bm_spd
        add a,(hl)
        ret
ads0:   ld a,d
        ret
adsn:   ld a,d
        ld hl,bm_spd
        sub (hl)
        ret

; bm_try: A = direccion 0/4/8/12 -> intenta el paso; C=1 si se movio
bm_try: cp 0xFF
        jr z,bmt_fail
        ld (bm_dir),a
        ld hl,(ai_ptr)
        ld de,7
        add hl,de
        ld a,(hl)
        ld c,1
        cp 4
        jr c,bmt_s1
        ld c,2
bmt_s1: ld a,c
        ld (bm_spd),a
        ld a,(bm_dir)
        rrca
        rrca
        and 3
        ld e,a
        ld d,0
        ld hl,MVX
        add hl,de
        ld a,(hl)
        ld (bm_sx),a
        ld hl,MVY
        add hl,de
        ld a,(hl)
        ld (bm_sy),a
        ld hl,(ai_ptr)
        ld a,(hl)
        ld d,a
        ld a,(bm_sx)
        call addstep
        ld b,a
        ld (bm_nx),a
        ld hl,(ai_ptr)
        inc hl
        ld a,(hl)
        ld d,a
        ld a,(bm_sy)
        call addstep
        ld c,a
        ld (bm_ny),a
        call blocked
        or a
        jr nz,bmt_fail
        ld hl,(ai_ptr)
        ld de,4
        add hl,de
        ld a,(bm_dir)
        ld (hl),a
        ld hl,(ai_ptr)
        ld a,(bm_dir)
        ld b,a
        ld a,(bm_spd)
        ld c,a
        call emove
        scf
        ret
bmt_fail:
        or a
        ret

; ---------------------------------------------------------------------------
; ---------------------------------------------------------------------------
; bt_shoot: dispara si ve, ha reaccionado y tiene alcance
bt_shoot:
        ld a,(bt_see)
        or a
        ret z
        ld hl,(ai_ptr)
        ld de,11
        add hl,de
        ld a,(hl)
        ld (bt_sees2),a
        ld hl,(ai_ptr)
        ld de,7
        add hl,de
        ld a,(hl)
        ld (bt_lvl),a
        ld b,a
        ld a,14
        sub b
        cp 3
        jr nc,bts_r
        ld a,3
bts_r:  ld b,a
        ld a,(bt_sees2)
        cp b
        ret c
        ld hl,(ai_ptr)
        ld de,10
        add hl,de
        ld a,(hl)
        or a
        ret nz
        ; distancia al jugador
        ld hl,(ai_ptr)
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        ld c,a
        ld a,(px)
        ld d,a
        ld a,(py)
        ld e,a
        call dist
        ld (bt_dst),a
        ld a,(bt_lvl)
        add a,a
        add a,a
        add a,a
        add a,56
        ld b,a
        ld a,(bt_dst)
        cp b
        ret nc
        ; error segun nivel
        ld a,(bt_lvl)
        cp 3
        jr c,bts_e2
        cp 6
        jr c,bts_e1
        xor a
        jr bts_e0
bts_e2: ld a,2
        jr bts_e0
bts_e1: ld a,1
bts_e0: ld (bt_err),a
        or a
        jr z,bts_getaim
        add a,a
        inc a
        call rndB
        ld b,a
        ld a,(bt_err)
        ld c,a
        ld a,b
        sub c
        ld (bt_err),a
bts_getaim:
        ld hl,(ai_ptr)
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        ld c,a
        ld a,(px)
        ld d,a
        ld a,(py)
        ld e,a
        call aimdir
        ld b,a
        ld a,(bt_err)
        add a,b
        and 15
        ld (bt_dir),a
        ; daño
        ld a,(bt_lvl)
        add a,a
        add a,10
        ld (reg_dmg),a
        ld a,(ai_i)
        ld (reg_sh),a
        ld a,130
        ld (reg_len),a
        ld hl,(ai_ptr)
        ld a,(hl)
        ld (reg_x0),a
        inc hl
        ld a,(hl)
        ld (reg_y0),a
        ld a,(bt_dir)
        call fire_dir
        ld (bt_res),a
        call add_tracers
        ; cooldown
        ld hl,(ai_ptr)
        ld de,10
        add hl,de
        ld a,(bt_lvl)
        ld b,a
        ld a,16
        sub b
        cp 3
        jr nc,bts_cd
        ld a,3
bts_cd: ld (hl),a
        ld a,(bt_res)
        cp 2
        ret nz
        call prng
        and 7
        jr nz,bts_nh
        ld a,(reg_dmg)
        ld b,a
        srl a
        add a,b
        ld (reg_dmg),a
bts_nh: ld a,(reg_dmg)
        jp dmg_player

; ---------------------------------------------------------------------------
; bt_defuse: desactiva la bomba si fase 1, no ve al jugador y esta cerca
bt_defuse:
        ld a,(fase)
        cp 1
        ret nz
        ld a,(bt_see)
        or a
        ret nz
        ld hl,(ai_ptr)
        ld de,8
        add hl,de
        ld a,(hl)
        cp 3
        jr z,btd_cont
        ; centro de la bomba
        ld a,(bombcell)
        and 31
        add a,a
        add a,a
        add a,a
        add a,4
        ld (bt_gx),a
        ld hl,(bombcell)
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        ld a,l
        add a,a
        add a,a
        add a,a
        add a,4
        ld (bt_gy),a
        ld a,(bt_gx)
        ld b,a
        ld a,(bt_gy)
        ld c,a
        ld hl,(ai_ptr)
        ld a,(hl)
        ld d,a
        inc hl
        ld a,(hl)
        ld e,a
        call dist
        cp 8
        ret nc
        ld hl,(ai_ptr)
        ld de,8
        add hl,de
        ld (hl),3
        inc hl
        ld (hl),150
        ret
btd_cont:
        inc hl
        ld a,(hl)
        dec a
        ld (hl),a
        ret nz
        ld a,3
        ld (fase),a
        ret

; ---------------------------------------------------------------------------
; upd_bots: recorre los 3 policias
upd_bots:
        xor a
        ld (ai_i),a
ub_l:   ld a,(ai_i)
        inc a
        ld (ai_i),a
        call bt_tick
        ld a,(ai_i)
        cp 3
        jr nz,ub_l
        ret

; ---------------------------------------------------------------------------
; p4c_flow.asm — tick de juego, rondas, titulo, game over
; ---------------------------------------------------------------------------

; attr_flash: pone a blanco los atributos de la zona de juego
attr_flash:
        ld hl,SCRATT
        ld de,SCRATT+1
        ld bc,671
        ld (hl),0x3F
        ldir
        ret

; attr_restore: reconstruye atributos de las 21 filas desde MAP y TILEATTR
attr_restore:
        ld hl,MAP
        ld de,SCRATT
        ld bc,672
ar_l:   ld a,(hl)
        push hl
        push de
        ld e,a
        ld d,0
        ld hl,TILEATTR
        add hl,de
        ld a,(hl)
        pop de
        pop hl
        ld (de),a
        inc hl
        inc de
        dec bc
        ld a,b
        or c
        jr nz,ar_l
        ret

; ---------------------------------------------------------------------------
; play_tick: un tick de juego
play_tick:
        ld a,(fl_prev)
        or a
        jr z,pt0
        xor a
        ld (fl_prev),a
        call attr_restore
pt0:    call erase_player
        call erase_bots
        call erase_fx
        xor a
        call smk_all
        call upd_player
        call upd_bots
        call upd_gn
        call upd_shots
        call upd_sm
        ld a,(pblind)
        or a
        jr z,pt1
        dec a
        ld (pblind),a
pt1:    ld a,(fase)
        cp 1
        jr nz,pt2
        ld hl,(btime)
        dec hl
        ld (btime),hl
        ld a,h
        or l
        jr nz,pt2
        ld a,2
        ld (fase),a
pt2:    ld a,(spotc)
        or a
        jr z,pt3
        dec a
        ld (spotc),a
pt3:    ld a,(eframe)
        inc a
        ld (eframe),a
        ld a,1
        call smk_all
        call draw_bots
        call draw_player
        call draw_fx
        ld a,(hudcnt)
        inc a
        ld (hudcnt),a
        and 3
        jr nz,pt4
        call drawhud
pt4:    ld a,(flashT)
        or a
        jr z,pt5
        dec a
        ld (flashT),a
        call attr_flash
        ld a,1
        ld (fl_prev),a
pt5:    ld a,(pblind)
        or a
        jr z,pt6
        ld a,(eframe)
        and 3
        jr nz,pt6
        call attr_flash
        ld a,1
        ld (fl_prev),a
pt6:    jp chk_round

; ---------------------------------------------------------------------------
; chk_round: decide fin de ronda y muestra el cartel
chk_round:
        ld a,(fase)
        cp 2
        jr z,cr_win
        cp 3
        jr z,cr_lose
        ld a,(pdead)
        or a
        ret z
        ld a,3
        ld (fase),a
        ret
cr_win: ld a,2
        ld (gstate),a
        ld a,50
        ld (btimer),a
        jp show_banner
cr_lose:
        ld a,3
        ld (gstate),a
        ld a,50
        ld (btimer),a
        jp show_banner

; ---------------------------------------------------------------------------
; show_banner: cartel de fin de ronda
show_banner:
        ld a,(gstate)
        cp 2
        jr z,sb_win
        ; ---- derrota
        ld d,10
        ld e,0
        call clrrow
        ld d,11
        ld e,0
        call clrrow
        ld d,12
        ld e,0
        call clrrow
        ld a,0x47
        ld (tx_attr),a
        ld a,10
        ld (tx_row),a
        ld a,(pdead)
        or a
        jr z,sb_def
        ld a,2
        ld (tx_col),a
        ld hl,s_mu
        jr sb_p1
sb_def: ld a,2
        ld (tx_col),a
        ld hl,s_dfs
sb_p1:  call prstr
        ld a,11
        ld (tx_row),a
        ld a,10
        ld (tx_col),a
        ld hl,s_go
        call prstr
        ld a,12
        ld (tx_row),a
        ld a,8
        ld (tx_col),a
        ld hl,s_go2
        jp prstr
sb_win: ; ---- victoria
        ld d,10
        ld e,0
        call clrrow
        ld d,11
        ld e,0
        call clrrow
        ld d,12
        ld e,0
        call clrrow
        ld a,0x46
        ld (tx_attr),a
        ld a,10
        ld (tx_row),a
        ld a,4
        ld (tx_col),a
        ld hl,s_rw
        call prstr
        ld a,0x47
        ld (tx_attr),a
        ld a,11
        ld (tx_row),a
        ld a,10
        ld (tx_col),a
        ld hl,s_rd
        call prstr
        ld a,(nivel)
        call pr2
        ld a,13
        ld (tx_col),a
        ld hl,s_next
        jp prstr

; ---------------------------------------------------------------------------
; banner_tick: cuenta atras del cartel de fin de ronda
banner_tick:
        ld a,(btimer)
        or a
        jr z,bt_end
        dec a
        ld (btimer),a
        jr nz,bt_ret
bt_end: ld a,(gstate)
        cp 2
        jr nz,bt_over
        ; siguiente ronda
        ld hl,(score)
        ld de,200
        add hl,de
        ld (score),hl
        ld a,(nivel)
        inc a
        ld (nivel),a
        jp new_round
bt_over:
        ; game over: pantalla final
        xor a
        ld (gstate),a
        ld (tscr),a
        jp over_draw
bt_ret: ret

; ---------------------------------------------------------------------------
; over_draw: pantalla de game over (gstate 4)
over_draw:
        ld a,4
        ld (gstate),a
        ld d,9
        ld e,0
        call clrrow
        ld d,11
        ld e,0
        call clrrow
        ld d,12
        ld e,0
        call clrrow
        ld a,0x42
        ld (tx_attr),a
        ld a,9
        ld (tx_row),a
        ld a,11
        ld (tx_col),a
        ld hl,s_go
        call prstr
        ld a,0x47
        ld (tx_attr),a
        ld a,11
        ld (tx_row),a
        ld a,9
        ld (tx_col),a
        ld hl,s_pts
        call prstr
        ld hl,(score)
        call pr4
        ld a,12
        ld (tx_row),a
        ld a,8
        ld (tx_col),a
        ld hl,s_go2
        call prstr
        ret

; over_tick: espera espacio para volver al titulo
over_tick:
        ld a,(keys)
        and 1
        ret z
        ld a,(keysP)
        and 1
        ret nz
        xor a
        ld (tscr),a
        ld (gstate),a
        ret

; ---------------------------------------------------------------------------
; new_game: reinicia partida completa y lanza la primera ronda
new_game:
        ld hl,0
        ld (score),hl
        ld a,1
        ld (nivel),a
        ld (lenv),a
        ld a,(php)
        or a
        jr nz,ng_b
        ld a,100
        ld (php),a
ng_b:   ; bots a nivel 1 y muertos con reaparicion corta
        ld hl,EBOT
        ld b,3
ng_l:   push bc
        push hl
        ld de,7
        add hl,de
        ld (hl),1
        inc hl
        ld (hl),0
        ld de,12
        add hl,de
        ld (hl),4
        pop hl
        pop bc
        ld de,32
        add hl,de
        djnz ng_l
        jp new_round

; ---------------------------------------------------------------------------
; new_round: prepara la ronda (fase 0)
new_round:
        ld hl,(ACELL)
        call mkfield
        ld a,(PSPAWN)
        ld (px),a
        ld a,(PSPAWN+1)
        ld (py),a
        xor a
        ld (pfx),a
        ld (pfy),a
        ld (pdir),a
        ld (pdead),a
        ld (pplant),a
        ld (pblind),a
        ld (kills),a
        ld (spotc),a
        ld (flashT),a
        ld (fl_prev),a
        ld (pcd),a
        ld (pweap),a
        ld (fase),a
        ld (eframe),a
        ld (hudcnt),a
        ld (btimer),a
        ld hl,0
        ld (btime),hl
        ld a,100
        ld (php),a
        ld (parm),a
        ld a,1
        ld (phelm),a
        ld a,30
        ld (pak),a
        ld a,7
        ld (pdeag),a
        ld a,2
        ld (phumo),a
        ld (pflash),a
        ld (pfrag),a
        ld hl,gn_act
        ld b,3
nr_g:   ld (hl),0
        inc hl
        djnz nr_g
        ld hl,sm_act
        ld b,3
nr_s:   ld (hl),0
        inc hl
        djnz nr_s
        ld hl,sh_ttl
        ld b,8
nr_t:   ld (hl),0
        inc hl
        djnz nr_t
        call drawscene
        call clrhud
        call drawhud
        call draw_bots
        call draw_player
        ld a,1
        ld (gstate),a
        ret

; ---------------------------------------------------------------------------
; title_draw: pantalla de titulo
title_draw:
        ld d,2
        ld e,0
        call clrrow
        ld d,4
        ld e,0
        call clrrow
        ld d,6
        ld e,0
        call clrrow
        ld d,7
        ld e,0
        call clrrow
        ld d,8
        ld e,0
        call clrrow
        ld d,9
        ld e,0
        call clrrow
        ld d,10
        ld e,0
        call clrrow
        ld d,12
        ld e,0
        call clrrow
        ld a,0x46
        ld (tx_attr),a
        ld a,2
        ld (tx_row),a
        ld a,11
        ld (tx_col),a
        ld hl,s_t1
        call prstr
        ld a,0x47
        ld (tx_attr),a
        ld a,4
        ld (tx_row),a
        ld a,5
        ld (tx_col),a
        ld hl,s_t2
        call prstr
        ld a,6
        ld (tx_row),a
        ld a,4
        ld (tx_col),a
        ld hl,s_t3
        call prstr
        ld a,7
        ld (tx_row),a
        ld a,6
        ld (tx_col),a
        ld hl,s_t4
        call prstr
        ld a,8
        ld (tx_row),a
        ld a,5
        ld (tx_col),a
        ld hl,s_t5
        call prstr
        ld a,9
        ld (tx_row),a
        ld a,6
        ld (tx_col),a
        ld hl,s_t6
        call prstr
        ld a,10
        ld (tx_row),a
        ld a,3
        ld (tx_col),a
        ld hl,s_t8
        call prstr
        ld a,0x46
        ld (tx_attr),a
        ld a,12
        ld (tx_row),a
        ld a,3
        ld (tx_col),a
        ld hl,s_t7
        call prstr
        ld a,14
        ld (tx_row),a
        ld a,0x47
        ld (tx_attr),a
        ld a,9
        ld (tx_col),a
        ld hl,s_t9
        jp prstr

; ---------------------------------------------------------------------------
; title_tick: pantalla de titulo, espera espacio
title_tick:
        ld a,(tscr)
        or a
        jr nz,tt_wait
        ld a,1
        ld (tscr),a
        call title_draw
        ret
tt_wait:
        ld a,(keys)
        and 1
        jr z,tt_ret
        ld a,(keysP)
        and 1
        jr nz,tt_ret
        jp new_game
tt_ret: ret

; ---------------------------------------------------------------------------
; init_vars: estado inicial de todas las variables de juego
init_vars:
        xor a
        ld (score),a
        ld (score+1),a
        ld (gstate),a
        ld (tscr),a
        ld (fase),a
        ld (nivel),a
        ld a,1
        ld (nivel),a
        ld (pdead),a
        xor a
        ld (pdead),a
        ld (pplant),a
        ld (pblind),a
        ld (pcd),a
        ld (pweap),a
        ld (pdir),a
        ld (pfx),a
        ld (pfy),a
        ld (kills),a
        ld (spotc),a
        ld (flashT),a
        ld (fl_prev),a
        ld (eframe),a
        ld (hudcnt),a
        ld (btimer),a
        ld (tscr),a
        ld (phelm),a
        ld a,1
        ld (phelm),a
        ld a,100
        ld (php),a
        ld (parm),a
        ld a,30
        ld (pak),a
        ld a,7
        ld (pdeag),a
        ld a,2
        ld (phumo),a
        ld (pflash),a
        ld (pfrag),a
        ld de,EBOT
        ld hl,EBOT
        ; bots muertos con reaparicion corta
        ld b,3
iv_l:   push bc
        push hl
        ld de,8
        add hl,de
        ld (hl),0
        ld de,12
        add hl,de
        ld (hl),3
        pop hl
        pop bc
        ld de,32
        add hl,de
        djnz iv_l
        ; limpiar granadas/humos/trazadoras
        ld hl,gn_act
        ld b,3
iv_g:   ld (hl),0
        inc hl
        djnz iv_g
        ld hl,sm_act
        ld b,3
iv_s:   ld (hl),0
        inc hl
        djnz iv_s
        ld hl,sh_ttl
        ld b,8
iv_t:   ld (hl),0
        inc hl
        djnz iv_t
        ret

; ---------------------------------------------------------------------------
; p0_data.asm — segmento de datos (0xC000): tablas + variables + textos
; ---------------------------------------------------------------------------
        org 0xC000
DATA:   incbin "data.bin"

BIT8:   db 0x80,0x40,0x20,0x10,8,4,2,1

; ---- estado general
gstate: db 0
rng:    dw 0xACE1
keys:   db 0
keysP:  db 0
keys2:  db 0
keys2P: db 0
score:  dw 0
fase:   db 0            ; 0 asalto, 1 defendiendo, 2 ganada, 3 perdida
btime:  dw 0            ; ticks restantes de bomba
nivel:  db 1
lenv:   db 1
pshoot: db 0
hudcnt: db 0
eframe: db 0
frztmr: db 0
flashT: db 0
spotx:  db 0
spoty:  db 0
spotc:  db 0
kills:  db 0
bflcd:  db 0

; ---- jugador
px:     db 0
py:     db 0
pfx:    db 0
pfy:    db 0
pdir:   db 0
aim_ext: db 0          ; 1 = la direccion la fija el host (raton/pantalla), no las teclas
php:    db 100
parm:   db 100
phelm:  db 1
pweap:  db 0
pak:    db 30
pdeag:  db 7
pcd:    db 0
phumo:  db 2
pflash: db 2
pfrag:  db 2
pplant: db 0
pblind: db 0
pdead:  db 0

; ---- bots (3 x 32 bytes)
EBOT:   ds 96

; ---- granadas (SoA, 3 slots)
gn_act: ds 3
gn_x:   ds 3
gn_y:   ds 3
gn_vx:  ds 3
gn_vy:  ds 3
gn_fz:  ds 3
gn_ty:  ds 3
gn_fx:  ds 3
gn_fy:  ds 3
; ---- humos (SoA, 3)
sm_act: ds 3
sm_x:   ds 3
sm_y:   ds 3
sm_ttl: ds 3
; ---- trazadoras (SoA, 8)
sh_x:   ds 8
sh_y:   ds 8
sh_ttl: ds 8
; ---- varios de juego
bombcell: dw 0
ACELL:  dw 181
sp_try: db 0
sp_att: db 0
sp_cx:  db 0
sp_cy:  db 0
reg_x0: db 0
reg_y0: db 0
sp_res: db 0
sp_hx:  db 0
sp_hy:  db 0
hb_slot: db 0
hb_ptr: dw 0
dp_dmg: db 0
as_xy:  dw 0
tr_dx:  db 0
tr_dy:  db 0
tr_sx:  db 0
tr_sy:  db 0
tg_type: db 0
tg_vx:  db 0
tg_vy:  db 0
gn_i:   db 0
gn_e:   db 0
gn_tmp: db 0
sm_e:   db 0
efx_t:  db 0
efx_x:  db 0
efx_y:  db 0
pbl_t:  db 0
botfx:  db 0
bt_see: db 0
bt_dst: db 0
bt_dir: db 0
ai_i:   db 0
ai_d:   db 0
ai_x1:  db 0
ai_x2:  db 0
ai_y1:  db 0
ai_y2:  db 0
ai_cx:  db 0
ai_cy:  db 0
msgx:   db 0
msgt:   db 0
respawn_n: db 0
ray_smk: db 0
nohs:   db 0
sb_cx:  db 0
sm_hit: db 0
sm_i:   db 0
sm_hp:  db 0
ds_x:   db 0
ds_y:   db 0
ds_r:   db 0
ds_r1:  db 0
ds_c:   db 0
ds_c1:  db 0
ds_cx:  db 0
ds_cy:  db 0
ds_mode: db 0
bl_ptr: dw 0
bl_slot: db 0
bl_bx:  db 0
bl_by:  db 0
bfs_s0: dw 0
bfs_goal: dw 0
bfs_cell: dw 0
bfs_nb: dw 0
bfs_r:  db 0
bfs_c:  db 0
bfs_d:  db 0
bfs_head: dw 0
bfs_tail: dw 0
bp_ptr: dw 0
bp_idx: dw 0
bp_n:   db 0
bp_slot: db 0
bpath:  ds 48
BFSD:   dw -34,34,-1,1
KEYDIR: db 0xFF,12,4,0xFF,8,10,6,0xFF,0,14,2,0xFF,0xFF,0xFF,0xFF,0xFF
SMKPAT: db 0x66,0x99,0x66,0x99,0x66,0x99,0x66,0x99
bt_lx:  db 0
bt_ly:  db 0
bt_reac: db 0
bt_err: db 0
bt_tmp: db 0
ai_n:   db 0
ai_mode: db 0
rn_t:   db 0
sc_cell: dw 0
g_fr:   db 0
g_v:    db 0
g_d:    db 0
g_new:  db 0
db_x:   db 0
db_y:   db 0
dg_x:   db 0
sc_r:   db 0
sc_c:   db 0
pc_col: db 0
bp_cur: dw 0
bt_sees2: db 0
bt_lvl: db 0
bt_res:  db 0
bt_gx:  db 0
bm_dx:  db 0
bm_dy:  db 0
bm_hdir: db 0xFF
bm_vdir: db 0xFF
bm_c1:  db 0xFF
bm_c2:  db 0xFF
bm_dir: db 0
bm_spd: db 1
bm_sx:  db 0
bm_sy:  db 0
bm_nx:  db 0
bm_ny:  db 0
MVX:    db 1,0,0xFF,0
MVY:    db 0,1,0,0xFF
bt_gy:  db 0
fl_prev: db 0
btimer: db 0
tscr:   db 0

; ---- disparo
reg_dx:   db 0
reg_dy:   db 0
reg_dmg:  db 0
reg_len:  db 0
reg_sh:   db 0          ; 0 jugador, 1..3 slot bot
ray_x:    dw 0
ray_y:    dw 0
ray_sx:   dw 0
ray_sy:   dw 0
ray_n:    db 0
ray_ix:   db 0
ray_iy:   db 0
ray_res:  db 0
ray_d0:   db 0
hitx:     db 0
hity:     db 0

; ---- temporales de rutinas
bk_x0:  db 0
bk_x1:  db 0
bk_y0:  db 0
bk_y1:  db 0
dt_sx:  db 0
dt_sy:  db 0
dt_ax:  dw 0
dt_ay:  dw 0
dt_m:   dw 0
dt_M:   dw 0
dt_l:   dw 0
dt_axis: db 0
rc_row: db 0
rc_col: db 0
rc_tile: db 0
rc_src: dw 0
rc_attr: db 0
ds_row: db 0
ds_col: db 0
er_c0:  db 0
er_r0:  db 0
er_n:   db 0
er_r:   db 0
SPRPTR: dw 0
SPRX0:  db 0
SPRY0:  db 0
SPRATTR: db 0
dw_src: dw 0
dw_x:   db 0
dw_sh:  db 0
dw_c:   db 0
dw_dst: dw 0
dw_y:   db 0
dw_r0:  db 0
dw_ap:  dw 0
sp_attr: db 0
sp_bit: db 0
eg_x:   db 0
eg_y:   db 0
eg_r:   db 0
eg_r1:  db 0
dg_attr: db 0
dg_xy:  dw 0
tx_col: db 0
tx_row: db 0
tx_attr: db 0
tx_dst: dw 0
tx_adst: dw 0
tx_str: dw 0
tx_num: db 0
tx_num16: dw 0
cr_row: db 0
cr_attr: db 0
dh_ss:  db 0
dh_mm:  db 0
mvspd:  db 0
mvdir:  db 0
mvptr:  dw 0
tmpnew: db 0
bkptr:  dw 0
rt_x:   dw 0
rt_y:   dw 0
rt_sx:  dw 0
rt_sy:  dw 0
rt_n:   db 0
rt_ix:  db 0
rt_iy:  db 0
bfs_q:  ds 1564
bfs_v:  ds 782
WALK:   ds 782
FIELD:  ds 782
bfs_s0p: dw 0
bfs_gp: dw 0
ai_cur: db 0
ai_ptr: dw 0

; ---- textos
s_vida:  db "VIDA:",0
s_esc:   db "ESC:",0
s_casco: db "CASCO:",0
s_si:    db "SI",0
s_no:    db "NO",0
s_ak:    db "AK:",0
s_dgl:   db "DGL:",0
s_h:     db "H:",0
s_f:     db "F:",0
s_r:     db "R:",0
s_kak:   db "[AK]",0
s_kdgl:  db "[DGL]",0
s_bomba: db "BOMBA:",0
s_plant: db "PLANT ",0
s_ronda: db "R:",0
s_nv:    db "NV:",0
s_pts:   db "P:",0
s_dash:  db "--:--",0
s_t1:    db "DUST 128",0
s_t2:    db "COUNTER-STRIKE EN 128K",0
s_t3:    db "QAOP MOVER  ESPACIO DISPARAR",0
s_t4:    db "1 AK-47  2 DESERT EAGLE",0
s_t5:    db "3 HUMO  4 FLASH  5 FRAG",0
s_t6:    db "E PLANTAR EN LA ZONA A",0
s_t7:    db "PULSA ESPACIO PARA JUGAR",0
s_t8:    db "PLANTA Y DEFIENDE LA BOMBA",0
s_t9:    db "3 POLICIAS VIENEN A POR TI",0
s_rw:    db "BOMBA EXPLOTADA - GANAS",0
s_rl:    db "RONDA PERDIDA",0
s_next:  db "SIGUIENTE RONDA",0
s_go:    db "GAME OVER",0
s_go2:   db "PULSA ESPACIO",0
s_rd:    db "RONDA ",0
s_dfs:   db "LA BOMBA FUE DESACTIVADA",0
s_mu:    db "TE HAN MATADO",0
