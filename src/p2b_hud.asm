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
