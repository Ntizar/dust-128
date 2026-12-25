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
