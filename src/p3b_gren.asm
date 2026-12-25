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
