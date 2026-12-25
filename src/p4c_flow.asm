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
