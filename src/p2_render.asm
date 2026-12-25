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
