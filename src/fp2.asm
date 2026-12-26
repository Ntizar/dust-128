; ---------------------------------------------------------------------------
; dustfp2.asm — DUST 128 FP parte 2: sprites, textos, HUD, juego y datos
; ---------------------------------------------------------------------------
TPS:     equ 16               ; fotogramas por segundo (se ajusta al medir)
T0FRAMES: equ TPS*60

clrscr: ld hl,0x4000
        ld de,0x4001
        ld bc,6911
        ld (hl),0
        ldir
        ret

; ============================================================ direccion de pantalla
addr_y: ld e,a
        and 0xC0
        rrca
        rrca
        rrca
        ld d,a
        ld a,e
        and 7
        or d
        or 0x40
        ld d,a
        ld a,e
        and 0x38
        add a,a
        add a,a
        or c
        ld e,a
        ret

; ============================================================ sprites
draw_sprites:
        ld a,(dir)
        ld b,a
        ld hl,DIRX
        call getdw
        ld (vdirx),de
        ld a,(dir)
        ld b,a
        ld hl,DIRY
        call getdw
        ld (vdiry),de
        xor a
        ld (i),a
ds_l:   ld a,(i)
        call slotptr
        ld (sptr),hl
        ld a,(hl)
        or a
        jr z,ds_n
        call one_sprite
ds_n:   ld a,(i)
        inc a
        ld (i),a
        cp NSLOT
        jr nz,ds_l
        ret

one_sprite:
        ld hl,(sptr)
        ld a,(hl)
        ld (t_type),a
        inc hl
        ld a,(hl)
        ld (t_x),a
        inc hl
        ld a,(hl)
        ld (t_y),a
        inc hl
        ld a,(hl)
        ld (t_el),a
        ; kx = x-22 ; ky = y-22
        ld a,(t_x)
        sub 21
        ld (t_kx),a
        ld a,(t_y)
        sub 10
        ld (t_ky),a
        ; depth = kx*dirx + ky*diry + (dirx+diry)/2
        ld hl,(vdirx)
        ld a,(t_kx)
        call muln
        ld (t_dep),hl
        ld hl,(vdiry)
        ld a,(t_ky)
        call muln
        ld de,(t_dep)
        add hl,de
        ld (t_dep),hl
        bit 7,h
        jp nz,os_far
        ld a,h
        or a
        jr nz,os_dok
        ld a,l
        cp 64
        jp c,os_far
os_dok:
        ; lateral = ky*dirx - kx*diry + (dirx-diry)/2
        ld hl,(vdirx)
        ld a,(t_ky)
        call muln
        ld (t_tmp),hl
        ld hl,(vdiry)
        ld a,(t_kx)
        call muln
        ld de,(t_tmp)
        or a
        sbc hl,de
        ld de,0
        ex de,hl
        or a
        sbc hl,de
        ld (t_lat),hl
        ; |lat| y su signo
        xor a
        ld (t_lsign),a
        ld a,(t_lat+1)
        bit 7,a
        jr z,os_ab
        ld a,1
        ld (t_lsign),a
        ld hl,(t_lat)
        ld de,0
        ex de,hl
        or a
        sbc hl,de
        ld (t_lat),hl
os_ab:  ; lat*3 > dep*2 -> fuera
        ld hl,(t_lat)
        add hl,hl
        ld de,(t_lat)
        add hl,de
        ld (t_tmp),hl
        ld hl,(t_dep)
        add hl,hl
        ld de,(t_tmp)
        or a
        sbc hl,de
        jp c,os_far
        ; q = lat*24/dep
        ld hl,(t_lat)
        add hl,hl
        add hl,hl
        add hl,hl
        ld (t_tmp),hl          ; *8
        ld hl,(t_lat)
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl              ; *16
        ld de,(t_tmp)
        add hl,de              ; *24
        ld de,(t_dep)
        call divsm
        cp 17
        jp nc,os_far
        ld (t_q),a
        ld b,a
        ld a,(t_lsign)
        or a
        jr z,os_pos
        ld a,16
        sub b
        jr os_col
os_pos: ld a,16
        add a,b
os_col: dec a
        cp 31
        jr c,os_col2
        ld a,30
os_col2:
        bit 7,a
        jr z,os_col3
        xor a
os_col3:
        ld (sprcol),a
        ; altura: t = HTAB[dep>>3]
        ld hl,(t_dep)
        sra h
        rr l
        sra h
        rr l
        sra h
        rr l
        ld a,h
        or a
        jr z,os_tab
        ld hl,511
os_tab: add hl,hl
        ld de,HTAB
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (sprh),de
        ; ybot
        ld a,(t_el)
        or a
        jr nz,os_el
        ld hl,(sprh)
        srl h
        rr l
        jr os_yb
os_el:  ld hl,(sprh)
        srl h
        rr l
        srl h
        rr l
        ld (t_tmp),hl          ; t/4
        ld hl,(sprh)
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        ld de,(t_tmp)
        or a
        sbc hl,de              ; t/4 - t/16
os_yb:  ld a,(horz)
        ld e,a
        ld d,0
        add hl,de
        ld (t_bot2),hl
        ld de,(sprh)
        or a
        sbc hl,de
        ld (t_top2),hl
        ; recortes
        ld hl,(t_top2)
        bit 7,h
        jr z,os_t1
        ld hl,0
os_t1:  ld a,h
        or a
        jp nz,os_far
        ld a,l
        ld (s_top),a
        ld hl,(t_bot2)
        bit 7,h
        jp nz,os_far
        ld a,h
        or a
        jr z,os_b2
        ld a,VH
        jr os_b3
os_b2:  ld a,l
os_b3:  ld (s_bot),a
        ld b,a
        ld a,(s_top)
        cp b
        jp z,os_far
        jp nc,os_far
        ; zbuf
        ld hl,zbuf
        ld a,(sprcol)
        add a,l
        ld l,a
        jr nc,zb1
        inc h
zb1:    ld a,(hl)
        ld (zbl),a
        inc hl
        ld a,(hl)
        ld (zbr),a
        ld hl,(t_dep)
        call sar4
        ld a,l
        ld (t_depb),a
        ld b,a
        xor a
        ld (lvis),a
        ld (rvis),a
        ld a,(zbl)
        cp b
        jr c,zv1
        ld a,1
        ld (lvis),a
zv1:    ld a,(zbr)
        cp b
        jr c,zv2
        ld a,1
        ld (rvis),a
zv2:    ld a,(lvis)
        ld b,a
        ld a,(rvis)
        or b
        jp z,os_far
        ; guardar en el slot: +6 col +7 top +8 bot +9 heady +10 dep
        ld hl,(sptr)
        ld de,6
        add hl,de
        ld a,(sprcol)
        ld (hl),a
        inc hl
        ld a,(s_top)
        ld (hl),a
        inc hl
        ld a,(s_bot)
        ld (hl),a
        inc hl
        push hl
        ; heady = top + t/3 aprox (t/4 + t/16)
        ld hl,(sprh)
        srl h
        rr l
        srl h
        rr l
        ld (t_tmp),hl
        ld hl,(sprh)
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        ld de,(t_tmp)
        add hl,de
        ld a,(s_top)
        ld e,a
        ld d,0
        add hl,de
        ld a,h
        or a
        jr z,os_hy
        ld a,VH
        jr os_hy2
os_hy:  ld a,l
os_hy2: pop hl
        ld (hl),a              ; +9 heady
        inc hl
        ld a,(t_depb)
        ld (hl),a              ; +10 dep
        ; sprite base
        ld hl,SPRCOP
        ld a,(t_type)
        cp 3
        jr nz,os_cop
        ld hl,SPRSTAR
os_cop: ld (sprp),hl
        ld a,24
        ld (sprrows),a
        ld a,(t_type)
        cp 3
        jr nz,os_go
        ld a,16
        ld (sprrows),a
os_go:  ld a,(s_top)
        ld (s_y),a
        ld a,0xFF
        ld (s_blk),a
        xor a
        ld (r_cnt),a
os_row: call os_one_row
        ld a,(s_y)
        inc a
        ld (s_y),a
        ld hl,r_cnt
        inc (hl)
        ld a,(hl)
        ld b,a
        ld a,(sprrows)
        cp b
        jr nz,os_row
        ret
os_far:
        ld hl,(sptr)
        ld de,6
        add hl,de
        ld (hl),0xFF
        ret

os_one_row:
        ld a,(s_y)
        cp VH
        ret nc
        ld a,(s_y)
        srl a
        srl a
        srl a
        ld c,a
        ld a,(s_blk)
        cp c
        jr z,or_rows
        ld a,c
        ld (s_blk),a
        call or_setattr
or_rows:
        ld a,(sprcol)
        ld c,a
        ld a,(s_y)
        call addr_y
        push de
        ld hl,(sprp)
        ld a,(hl)
        ld (t_b0),a
        inc hl
        ld a,(hl)
        ld (t_b1),a
        inc hl
        ld (sprp),hl
        pop de
        ld a,(lvis)
        or a
        jr z,or_nol
        ld a,(t_b0)
        ld (de),a
or_nol: inc de
        ld a,(rvis)
        or a
        jr z,or_nor
        ld a,(t_b1)
        ld (de),a
or_nor: ret

; or_setattr: fija atributos de los bloques que toca la fila actual
or_setattr:
        ld a,(s_blk)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,0x5800
        add hl,de
        ld a,(sprcol)
        add a,l
        ld l,a
        jr nc,oa1
        inc h
oa1:    push hl
        ld b,a
        ld a,(sprcol)
        ld b,a
        call or_attr
        pop hl
        ld (hl),a
        inc hl
        ld a,(rvis)
        or a
        jr z,oa_nor
        ld a,(sprcol)
        inc a
        ld b,a
        call or_attr
        ld (hl),a
oa_nor: ret

; or_attr: B = columna -> A = atributo segun muro/cielo/suelo
or_attr:
        ; B = columna -> A = atributo (0x0F cielo, 0x37 suelo, 0x07 muro)
        push bc
        ld a,(s_blk)
        add a,a
        add a,a
        add a,a
        ld (oa_r),a
        add a,8
        ld (oa_r8),a
        ld hl,wtop
        ld d,0
        ld e,b
        add hl,de
        ld a,(oa_r8)
        cp (hl)
        jr z,oa_w
        jr c,oa_w
        pop bc
        ld a,0x0F
        ret
oa_w:   ld hl,wbot
        add hl,de
        ld a,(oa_r)
        cp (hl)
        jr z,oa_s
        jr nc,oa_s
        pop bc
        ld a,0x07
        ret
oa_s:   pop bc
        ld a,0x37
        ret

; ============================================================ mira
crosshair:
        ld hl,0x5800+336
        ld (hl),0x0F
        ld hl,0x5800+368
        ld (hl),0x0F
        ld b,80
ch_l:   xor a
        ld (ch_v),a
        ld a,b
        cp 86
        jr z,ch_arm
        cp 87
        jr z,ch_arm
        cp 88
        jr z,ch_mid
        cp 89
        jr z,ch_arm
        cp 90
        jr z,ch_arm
        jr ch_w
ch_arm: ld a,0x08
        ld (ch_v),a
        jr ch_w
ch_mid: ld a,0x3E
        ld (ch_v),a
ch_w:   ld a,b
        ld c,16
        call addr_y
        ld a,(ch_v)
        ex de,hl
        ld (hl),a
        ld a,b
        inc a
        ld b,a
        cp 96
        jr nz,ch_l
        ret

; ============================================================ textos
rowbase: ld c,a
        and 0x18
        or 0x40
        ld h,a
        ld a,c
        and 7
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a
        ld l,a
        ret

prpos:  ld a,(tx_row)
        call rowbase
        ld a,(tx_col)
        add a,l
        ld l,a
        jr nc,pp1
        inc h
pp1:    ld (tx_dst),hl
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
        ld de,0x5800
        add hl,de
        ld (tx_adst),hl
        ret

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
pc_l:   ld a,(hl)
        inc hl
        ld (de),a
        inc d
        djnz pc_l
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

; prw: HL = valor, B = ancho (1..5)
prw:    ld (tx_num),hl
        ld a,5
        sub b
        ld (tx_i),a
        ld a,b
        ld (tx_cnt),a
        xor a
        ld (tx_zero),a
pw_l:   ld a,(tx_i)
        add a,a
        ld c,a
        ld b,0
        ld hl,TABDIV
        add hl,bc
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,(tx_num)
        ld b,0
pw_s:   or a
        sbc hl,de
        jr c,pw_e
        inc b
        jr pw_s
pw_e:   add hl,de
        ld (tx_num),hl
        ld a,b
        or a
        jr nz,pw_pr
        ld a,(tx_zero)
        or a
        jr nz,pw_pr
        ld a,(tx_i)
        cp 4
        jr nz,pw_sp
pw_pr:  ld a,1
        ld (tx_zero),a
        ld a,b
        add a,48
        call pchar
        jr pw_nx
pw_sp:  ld a,32
        call pchar
pw_nx:  ld a,(tx_i)
        inc a
        ld (tx_i),a
        ld a,(tx_cnt)
        dec a
        ld (tx_cnt),a
        jr nz,pw_l
        ret

pr5:    ld b,5
        jr prw
pr2:    ld b,2
        jr prw
pr1:    ld b,1
        jr prw

TABDIV: dw 10000,1000,100,10,1

; ============================================================ pantallas
s_t1:   db "DUST 128 FP",0
s_t2:   db "ZX SPECTRUM 128K",0
s_t3:   db "O P  GIRAR",0
s_t4:   db "Q A  MIRAR ARRIBA ABAJO",0
s_t5:   db "SPACE  DISPARAR",0
s_t6:   db "SPACE  JUGAR",0
s_t7:   db "RAYCASTER 32 COLUMNAS",0
s_h1:   db "PTS ",0
s_h2:   db " T ",0
s_h3:   db " M ",0
s_h4:   db " V ",0
s_h5:   db "COMBO ",0
s_h6:   db " PREMIO ",0
s_e1:   db "FIN DE RONDA",0
s_e2:   db "PUNTOS",0
s_e3:   db "MUERTOS",0
s_e4:   db "RECORD",0
s_e5:   db "SPACE  OTRA RONDA",0
s_calc: db "CALCULANDO MAPA",0
s_sp:   db "                                ",0

draw_title:
        ld a,0x07
        ld (tx_attr),a
        ld a,2
        ld (tx_row),a
        ld a,6
        ld (tx_col),a
        ld hl,s_t1
        call prstr
        ld a,5
        ld (tx_row),a
        ld a,4
        ld (tx_col),a
        ld hl,s_t2
        call prstr
        ld a,9
        ld (tx_row),a
        ld a,8
        ld (tx_col),a
        ld hl,s_t3
        call prstr
        ld a,11
        ld (tx_row),a
        ld a,4
        ld (tx_col),a
        ld hl,s_t4
        call prstr
        ld a,13
        ld (tx_row),a
        ld a,8
        ld (tx_col),a
        ld hl,s_t5
        call prstr
        ld a,17
        ld (tx_row),a
        ld a,9
        ld (tx_col),a
        ld hl,s_t6
        call prstr
        ld a,21
        ld (tx_row),a
        ld a,5
        ld (tx_col),a
        ld hl,s_t7
        call prstr
        ret

new_round:
        ld a,1
        ld (state),a
        xor a
        ld (dir),a
        ld (pitch),a
        ld (kills),a
        ld (combo),a
        ld (prize_pend),a
        ld (force_t),a
        ld (turncd),a
        ld (t25),a
        ld (firecd),a
        ld hl,0
        ld (score),hl
        ld hl,T0FRAMES
        ld (timef),hl
        ld a,0xFF
        ld (oldsig),a
        ld b,NSLOT*12
        ld hl,slots
nr_l:   ld (hl),0
        inc hl
        djnz nr_l
        ; limpiar filas 22 y 23
        ld a,0x07
        ld (tx_attr),a
        ld a,22
        ld (tx_row),a
        xor a
        ld (tx_col),a
        ld hl,s_sp
        call prstr
        ld a,23
        ld (tx_row),a
        xor a
        ld (tx_col),a
        ld hl,s_sp
        call prstr
        ret

draw_hud:
        ld hl,(score)
        ld (sig),hl
        ld hl,(timef)
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        ld a,l
        ld (sig+2),a
        ld a,(kills)
        ld (sig+3),a
        call count_alive
        ld (sig+4),a
        ld a,(combo)
        ld (sig+5),a
        ld hl,sig
        ld de,oldsig
        ld b,6
dh_c:   ld a,(de)
        cp (hl)
        jr nz,dh_draw
        inc hl
        inc de
        djnz dh_c
        ret
dh_draw:
        ld hl,sig
        ld de,oldsig
        ld b,6
dh_cp:  ld a,(hl)
        ld (de),a
        inc hl
        inc de
        djnz dh_cp
        ld a,0x07
        ld (tx_attr),a
        ld a,22
        ld (tx_row),a
        ld a,0
        ld (tx_col),a
        ld hl,s_h1
        call prstr
        ld hl,(score)
        call pr5
        ld hl,s_h2
        call prstr
        ld hl,(timef)
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        call pr2
        ld hl,s_h3
        call prstr
        ld a,(kills)
        ld l,a
        ld h,0
        call pr2
        ld hl,s_h4
        call prstr
        call count_alive
        ld l,a
        ld h,0
        call pr1
        ld a,23
        ld (tx_row),a
        ld a,0
        ld (tx_col),a
        ld hl,s_h5
        call prstr
        ld a,(combo)
        ld l,a
        ld h,0
        call pr2
        ld hl,s_h6
        call prstr
        ld a,(kills)
dm_l:   cp 5
        jr c,dm_e
        sub 5
        jr dm_l
dm_e:   ld l,a
        ld h,0
        call pr1
        ld a,47
        call pchar
        ld a,53
        call pchar
        ret

end_round:
        ld hl,(score)
        ld de,(best)
        or a
        sbc hl,de
        jr c,er_nb
        ld hl,(score)
        ld (best),hl
er_nb:  ld a,2
        ld (state),a
        call clrscr
        ld a,0x07
        ld (tx_attr),a
        ld a,2
        ld (tx_row),a
        ld a,9
        ld (tx_col),a
        ld hl,s_e1
        call prstr
        ld a,6
        ld (tx_row),a
        ld a,10
        ld (tx_col),a
        ld hl,s_e2
        call prstr
        ld a,16
        ld (tx_col),a
        ld hl,(score)
        call pr5
        ld a,9
        ld (tx_row),a
        ld a,10
        ld (tx_col),a
        ld hl,s_e3
        call prstr
        ld a,19
        ld (tx_col),a
        ld a,(kills)
        ld l,a
        ld h,0
        call pr2
        ld a,12
        ld (tx_row),a
        ld a,10
        ld (tx_col),a
        ld hl,s_e4
        call prstr
        ld a,17
        ld (tx_col),a
        ld hl,(best)
        call pr5
        ld a,17
        ld (tx_row),a
        ld a,7
        ld (tx_col),a
        ld hl,s_e5
        call prstr
        ret

over_frame:
        ld a,(kfire)
        or a
        ret z
        xor a
        ld (state),a
        call clrscr
        call draw_title
        ret

; ============================================================ disparo
add_score:
        ld de,(score)
        add hl,de
        ld (score),hl
        ret

shoot:
        ld a,(firecd)
        or a
        jr z,sh_ck
        dec a
        ld (firecd),a
sh_ck:  ld a,(kfire)
        or a
        ret z
        ld a,(firecd)
        or a
        ret nz
        ld a,5
        ld (firecd),a
        ld hl,60
        ld bc,700
        call beep
        xor a
        ld (i),a
sh_l:   ld a,(i)
        call slotptr
        ld a,(hl)
        or a
        jr z,sh_nxt
        ld (sptr),hl
        push hl
        ld de,6
        add hl,de
        ld a,(hl)
        pop hl
        cp 15
        jr z,sh_maybe
        cp 16
        jr z,sh_maybe
        jr sh_nxt
sh_maybe:
        push hl
        ld de,7
        add hl,de
        ld a,(hl)
        ld b,a
        inc hl
        ld a,(hl)
        pop hl
        cp 89
        jr c,sh_nxt
        ld a,b
        cp 89
        jr nc,sh_nxt
        jr sh_hit
sh_nxt: ld a,(i)
        inc a
        ld (i),a
        cp NSLOT
        jr nz,sh_l
        ret
sh_hit: ld hl,(sptr)
        ld a,(hl)
        ld (t_type),a
        xor a
        ld (hl),a
        push hl
        ld de,9
        add hl,de
        ld a,(hl)
        pop hl
        ld b,0
        cp 89
        jr c,sh_nh
        ld b,1
sh_nh:  ld a,b
        ld (t_head),a
        ld a,(t_type)
        cp 3
        jr z,sh_prize
        cp 2
        jr z,sh_gold
        ld hl,100
        jr sh_base
sh_gold: ld hl,250
sh_base:
        ld a,(t_head)
        or a
        jr z,sh_nh2
        ld d,h
        ld e,l
        srl d
        rr e
        add hl,de
sh_nh2: ld (t_base),hl
        ld a,(combo)
        inc a
        cp 9
        jr c,sh_c1
        ld a,8
        ld (t_tmp),a
        ld a,8
sh_c1:  ld (combo),a
        ; bonus = base*combo/8
        ld b,a
        ld hl,(t_base)
        ld a,b
        call mulni
        sra h
        rr l
        sra h
        rr l
        sra h
        rr l
        ld de,(t_base)
        add hl,de
        call add_score
        ld hl,kills
        inc (hl)
        ld a,(kills)
pm_l:   cp 5
        jr c,pm_e
        sub 5
        jr pm_l
pm_e:   or a
        jr nz,pm_no
        ld a,1
        ld (prize_pend),a
pm_no:  ld hl,140
        ld bc,1600
        call beep
        ret
sh_prize:
        ld hl,500
        call add_score
        ld hl,(timef)
        ld de,TPS*10
        add hl,de
        ld (timef),hl
        ld hl,220
        ld bc,2600
        call beep
        ret

; ============================================================ sonido (AY)
ayw:    push bc
        ld b,0xFF
        ld c,0xFD
        out (c),a
        ld b,0xBF
        ld a,e
        out (c),a
        pop bc
        ret

; beep: HL = periodo, BC = duracion
beep:   push bc
        push hl
        ld a,0
        ld e,l
        call ayw
        ld a,1
        ld e,h
        call ayw
        ld a,7
        ld e,0xFE
        call ayw
        ld a,8
        ld e,15
        call ayw
        pop hl
        pop bc
bw_l:   dec bc
        ld a,b
        or c
        jr nz,bw_l
        ld a,8
        ld e,0
        call ayw
        ret

; ============================================================ variables
state:    db 0
dir:      db 0
pitch:    db 0
kills:    db 0
combo:    db 0
secs:     db 0
t25:      db 0
firecd:   db 0
turncd:   db 0
kturn:    db 0
kpitch:   db 0
kfire:    db 0
prize_pend: db 0
force_t:  db 0
i:        db 0
t_type:   db 0
t_head:   db 0
t_alive:  db 0
t_x:      db 0
t_y:      db 0
t_el:     db 0
t_kx:     db 0
t_ky:     db 0
t_elx:    db 0
t_depb:   db 0
t_tile:   db 0
t_q:      db 0
t_lsign:  db 0
oa_r:     db 0
oa_r8:    db 0
ccol:     db 0
cink:     db 0
ctop:     db 0
cbot:     db 0
rr:       db 0
steps:    db 0
horz:     db 0
wval:     db 0
wattr:    db 0
fc_r:     db 0
fc_n:     db 0
d_idx:    db 0
sprcol:   db 0
s_y:      db 0
s_top:    db 0
s_bot:    db 0
sprrows:  db 0
r_cnt:    db 0
lvis:     db 0
rvis:     db 0
zbl:      db 0
zbr:      db 0
s_blk:    db 0
t_b0:     db 0
t_b1:     db 0
ch_v:     db 0
tx_row:   db 0
tx_col:   db 0
tx_attr:  db 0
tx_i:     db 0
tx_cnt:   db 0
tx_zero:  db 0
dv_bit:   db 0
dv_q:     db 0
score:    dw 0
best:     dw 0
timef:    dw 0
rng:      dw 0xACE1
vdirx:    dw 0
vdiry:    dw 0
vplx:     dw 0
vply:     dw 0
ddx:      dw 0
ddy:      dw 0
rdx:      dw 0
rdy:      dw 0
stx:      dw 0
sty:      dw 0
dhi:      dw 0
dlo:      dw 0
dmid:     dw 0
rtab:     dw 0
ritab:    dw 0
pxin:     dw 0
pyin:     dw 0
pxout:    dw 0
pyout:    dw 0
pxmid:    dw 0
pymid:    dw 0
lineh:    dw 0
t_half:   dw 0
t_top:    dw 0
t_bot:    dw 0
t_dep:    dw 0
t_lat:    dw 0
t_tmp:    dw 0
t_base:   dw 0
t_bot2:   dw 0
t_top2:   dw 0
sprh:     dw 0
sprp:     dw 0
baddr:    dw 0
aaddr:    dw 0
sptr:     dw 0
tx_dst:   dw 0
tx_adst:  dw 0
tx_str:   dw 0
tx_num:   dw 0
dv_n:     dw 0
dv_d:     dw 0
zbuf:     ds 32
wtop:     ds 32
wbot:     ds 32
ptop:     ds 32
pbot:     ds 32
pink:     ds 32
slots:    ds 48
rayd:     ds 4096
rayi:     ds 4096
sig:      ds 6
oldsig:   ds 6

        org 0xC000
        incbin "fpdata.bin"
