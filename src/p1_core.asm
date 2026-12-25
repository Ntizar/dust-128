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
