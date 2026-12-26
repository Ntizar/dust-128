; ---------------------------------------------------------------------------
; dustfp.asm — DUST 128 FP: visor en primera persona para ZX Spectrum 128K
; parte 1: arranque, teclado, objetivos, raycaster y sprites
; ---------------------------------------------------------------------------
        org 0x8000

PXFP:   equ 0x1580            ; jugador 21.5 en 8.8
PYFP:   equ 0x0A80            ; jugador 10.5 en 8.8
MAXSTEP: equ 20               ; pasos de media celda
VH:     equ 176               ; alto de la vista en px (filas 0..21)
NSLOT:  equ 4

; ============================================================ arranque
START:  di
        ld sp,0xF800
        xor a
        out (0xFE),a
        call clrscr
        xor a
        ld (tx_attr),a
        ld a,1
        ld (tx_attr),a
        ld a,11
        ld (tx_row),a
        ld a,7
        ld (tx_col),a
        ld hl,s_calc
        call prstr
        ld a,0x07
        ld (tx_attr),a
        ld a,14
        ld (tx_row),a
        ld a,4
        ld (tx_col),a
        call precalc
        ld hl,isr
        ld (0xBEFF),hl
        ld a,0xBE
        ld i,a
        im 2
        ei
        ld hl,(tickw)
        ld de,3
        add hl,de
        ld (nextt),hl
        call clrscr
        ld hl,0
        ld (score),hl
        ld (best),hl
        xor a
        ld (state),a
        call draw_title
        jr MAIN

MAIN:   call readkeys
        ld a,(state)
        or a
        jr nz,mn_no
        ld a,(kfire)
        or a
        jr z,mn_w
        call new_round
        jr mn_w
mn_no:  cp 1
        jr nz,mn_over
        call play_frame
        jr mn_w
mn_over:
        call over_frame
mn_w:   call wait_frame
        jr MAIN

; espera a la siguiente marca absoluta: 3 ticks de 50 Hz por fotograma (16,7 fps)
wait_frame:
        ld hl,(tickw)
        ld de,(nextt)
        or a
        sbc hl,de
        jr c,wf1
        ld hl,(nextt)
        ld de,3
        add hl,de
        ld (nextt),hl
        ret
wf1:    jr wait_frame

; rutina de interrupcion (IM 2): cuenta ticks de 50 Hz (palabra de 16 bits)
isr:    push af
        push hl
        ld hl,tickw
        inc (hl)
        jr nz,isr_e
        inc hl
        inc (hl)
isr_e:  pop hl
        pop af
        ei
        reti

tickw:  dw 0
nextt:  dw 3

; ============================================================ teclado
readkeys:
        xor a
        ld (kturn),a
        ld (kpitch),a
        ld (kfire),a
        ld a,0xDF             ; fila 5: P O
        in a,(0xFE)
        ld c,a
        and 1
        jr nz,rk_o
        ld a,2                ; derecha (P)
        ld (kturn),a
rk_o:   ld a,c
        and 2
        jr nz,rk_q
        ld a,1                ; izquierda (O)
        ld (kturn),a
rk_q:   ld a,0xFB             ; fila 2: Q
        in a,(0xFE)
        and 1
        jr nz,rk_a
        ld a,1                ; arriba
        ld (kpitch),a
rk_a:   ld a,0xFD             ; fila 1: A
        in a,(0xFE)
        and 1
        jr nz,rk_sp
        ld a,2                ; abajo
        ld (kpitch),a
rk_sp:  ld a,0x7F             ; fila 7: SPACE
        in a,(0xFE)
        and 1
        jr nz,rk_end
        ld a,1
        ld (kfire),a
rk_end: ret

; ============================================================ fotograma de juego
play_frame:
        call do_turn
        call upd_targets
        call render
        call draw_hud
        call shoot
        ld hl,(timef)
        dec hl
        ld (timef),hl
        ld a,h
        or l
        ret nz
        jp end_round

do_turn:
        ld a,(kturn)
        or a
        jr z,dt_pitch
        cp 1
        jr z,dt_left
        ld a,(dir)
        add a,2
        and 127
        jr dt_st
dt_left:
        ld a,(dir)
        sub 2
        and 127
dt_st:  ld (dir),a
dt_pitch:
        ld a,(kpitch)
        or a
        jr z,dt_end
        cp 1
        jr z,dt_up
        ld a,(pitch)
        cp 224
        jr z,dt_end
        sub 4
        ld (pitch),a
        ret
dt_up:  ld a,(pitch)
        cp 32
        jr z,dt_end
        add a,4
        ld (pitch),a
dt_end: ret

; ============================================================ azar
rnd:    ld hl,(rng)
        srl h
        rr l
        jr nc,rnd1
        ld a,h
        xor 0xB4
        ld h,a
rnd1:   ld (rng),hl
        ret

; ============================================================ slots
slotptr:
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,de
        ld de,slots
        add hl,de
        ret

count_alive:
        ld hl,slots
        ld b,NSLOT
        ld c,0
ca_l:   ld a,(hl)
        or a
        jr z,ca_z
        inc c
ca_z:   ld de,12
        add hl,de
        djnz ca_l
        ld a,c
        ret

; ============================================================ objetivos
upd_targets:
        xor a
        ld (i),a
ut_l:   ld a,(i)
        call slotptr
        ld a,(hl)
        or a
        jr z,ut_nxt
        ld (t_type),a
        ld (sptr),hl
        ld de,4
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        dec de
        ld (hl),d
        dec hl
        ld (hl),e
        ld a,d
        or e
        jr nz,ut_nxt
        ld hl,(sptr)
        xor a
        ld (hl),a
        ld a,(t_type)
        cp 3
        jr z,ut_nxt
        xor a
        ld (combo),a
ut_nxt: ld a,(i)
        inc a
        ld (i),a
        cp NSLOT
        jr nz,ut_l
        ; ---- premio pendiente
        ld a,(prize_pend)
        or a
        jr z,ut_spawn
        xor a
        ld (prize_pend),a
        ld a,3
        ld (force_t),a
        call spawn_one
        xor a
        ld (force_t),a
        ret
ut_spawn:
        call count_alive
        ld (t_alive),a
        ld a,(kills)
        srl a
        srl a
        srl a
        add a,3
        cp 5
        jr c,ut_mx
        ld a,4
ut_mx:  ld b,a
        ld a,(t_alive)
        cp b
        ret nc
        call rnd
        ld a,h
        and 3
        cp 2
        ret nc
        call spawn_one
        ret

spawn_one:
        xor a
        ld (i),a
so_f:   ld a,(i)
        call slotptr
        ld a,(hl)
        or a
        jr z,so_found
        ld a,(i)
        inc a
        ld (i),a
        cp NSLOT
        jr nz,so_f
        ret
so_found:
        ld (sptr),hl
        call rnd
        ld a,h
        and 63
        add a,a
        ld c,a
        ld b,0
        ld hl,SPOTS
        add hl,bc
        ld a,(hl)
        ld (t_x),a
        inc hl
        ld a,(hl)
        ld (t_y),a
        xor a
        ld (i),a
so_c:   ld a,(i)
        call slotptr
        ld a,(hl)
        or a
        jr z,so_cn
        inc hl
        ld a,(hl)
        ld c,a
        inc hl
        ld a,(hl)
        ld d,a
        ld a,(t_x)
        cp c
        jr nz,so_cn
        ld a,(t_y)
        cp d
        jr z,so_abort
so_cn:  ld a,(i)
        inc a
        ld (i),a
        cp NSLOT
        jr nz,so_c
        ld hl,(sptr)
        ld a,(force_t)
        or a
        jr nz,so_tok
        call rnd
        ld a,h
        cp 220
        ld a,1
        jr c,so_tok
        ld a,2
so_tok: ld hl,(sptr)
        ld (hl),a
        inc hl
        ld a,(t_x)
        ld (hl),a
        inc hl
        ld a,(t_y)
        ld (hl),a
        inc hl
        call rnd
        ld a,h
        ld c,a
        ld a,(force_t)
        cp 3
        jr z,so_el0            ; la estrella siempre a la altura de la mira
        ld a,c
        and 7
        cp 3
        jr c,so_el1
so_el0: xor a
        jr so_elset
so_el1: ld a,1
so_elset:
        ld c,a
        ld hl,(sptr)
        ld de,3
        add hl,de
        ld (hl),a
        inc hl
        ld a,(force_t)
        cp 3
        jr z,so_prize_life
        ld a,(kills)
        ld b,a
        add a,a
        add a,b
        ld b,a
        ld a,150
        sub b
        cp 96
        jr nc,so_life
        ld a,96
        jr so_life
so_prize_life:
        ld a,225
so_life:
        ld (hl),a
        inc hl
        xor a
        ld (hl),a
        inc hl
        dec a
        ld (hl),a
        ret
so_abort:
        ret

; ============================================================ render
getdw:  push hl
        ld h,0
        ld l,b
        add hl,hl
        pop de
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ret

sar1:   sra h
        rr l
        ret
sar4:   sra h
        rr l
        sra h
        rr l
        sra h
        rr l
        sra h
        rr l
        ret

render:
        call setup_rays
        ; tabla: base = rayd + dir*32
        ld a,(dir)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,rayd
        add hl,de
        ld (rtab),hl
        ld de,rayi
        ld a,(dir)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,de
        ld (ritab),hl
        xor a
        ld (ccol),a
r_col:  ld hl,(rtab)
        ld a,(ccol)
        add a,l
        ld l,a
        jr nc,rc1
        inc h
rc1:    ld b,(hl)             ; profundidad (1/16 celda)
        ld hl,zbuf
        ld a,(ccol)
        add a,l
        ld l,a
        jr nc,rc2
        inc h
rc2:    ld (hl),b
        ld hl,(ritab)
        ld a,(ccol)
        add a,l
        ld l,a
        jr nc,rc3
        inc h
rc3:    ld a,(hl)
        ld (cink),a
        ; altura: HTAB[idb*2]
        ld a,b
        add a,a
        jr nc,rc4
        ld a,255
rc4:    ld l,a
        ld h,0
        add hl,hl
        ld de,HTAB
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        call tbtop
        call fillcol
        ld a,(ccol)
        inc a
        ld (ccol),a
        cp 32
        jr nz,r_col
        call crosshair
        call draw_sprites
        ret

; ---- setup_rays: de dir saca dirx,diry,planos,rayo 0 y paso por columna
setup_rays:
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
        ld a,(dir)
        ld b,a
        ld hl,PLX
        call getdw
        ld (vplx),de
        ld a,(dir)
        ld b,a
        ld hl,PLY
        call getdw
        ld (vply),de
        ld hl,(vdirx)
        ld de,(vplx)
        or a
        sbc hl,de
        ld (rdx),hl
        ld hl,(vplx)
        call sar4
        ld (ddx),hl
        ld hl,(vdiry)
        ld de,(vply)
        or a
        sbc hl,de
        ld (rdy),hl
        ld hl,(vply)
        call sar4
        ld (ddy),hl
        ld a,(pitch)
        add a,88
        ld (horz),a
        ret

; ---- tbtop: DE = altura de pared (px) -> ctop, cbot recortados
tbtop:  srl d
        rr e
        ld (t_half),de
        ld a,(horz)
        ld l,a
        ld h,0
        or a
        sbc hl,de
        ld (t_top),hl
        ld de,(t_half)
        add hl,de
        add hl,de
        ld (t_bot),hl
        ld hl,(t_top)
        bit 7,h
        jr z,tb1
        ld hl,0
tb1:    ld a,h
        or a
        jr z,tb2
        ld hl,VH
tb2:    ld a,l
        ld (ctop),a
        ld hl,(t_bot)
        bit 7,h
        jr z,tb3
        ld hl,0
tb3:    ld a,h
        or a
        jr z,tb4
        ld hl,VH
tb4:    ld a,l
        ld (cbot),a
        ; guardar muro por columna para los sprites
        ld a,(ccol)
        ld l,a
        ld h,0
        ld de,wtop
        add hl,de
        ld a,(ctop)
        ld (hl),a
        ld a,(ccol)
        ld l,a
        ld h,0
        ld de,wbot
        add hl,de
        ld a,(cbot)
        ld (hl),a
        ret

; ---- cast_ray
cast_ray:
        ld hl,(rdx)
        call sar1
        ld (stx),hl
        ld hl,(rdy)
        call sar1
        ld (sty),hl
        ld hl,PXFP
        ld de,PYFP
        ld a,MAXSTEP
        ld (steps),a
cr_l:   ld bc,(stx)
        add hl,bc
        ld bc,(sty)
        ex de,hl
        add hl,bc
        ex de,hl
        push hl
        ld a,d
        and 31
        ld b,a
        and 7
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a
        ld c,a
        ld a,h
        and 31
        add a,c
        ld l,a
        ld a,b
        srl a
        srl a
        srl a
        add a,MAPH
        ld h,a
        ld a,(hl)
        pop hl
        cp 3
        jr nc,cr_pass
        or a
        jr nz,cr_hit
cr_pass:
        ld a,(steps)
        dec a
        ld (steps),a
        jr nz,cr_l
        ld hl,2560
        ld (dhi),hl
        ld a,5
        ld (cink),a
        jr cr_draw
cr_hit: ld (pxin),hl
        ex de,hl
        ld (pyin),hl
        ld (t_tile),a
        ld a,(steps)
        ld b,a
        ld a,MAXSTEP
        sub b
        inc a                  ; el impacto está en el paso (steps_used+1)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld (dhi),hl
        ld de,128
        or a
        sbc hl,de
        ld (dlo),hl
        ld hl,(pxin)
        ld de,(stx)
        or a
        sbc hl,de
        ld (pxout),hl
        ld hl,(pyin)
        ld de,(sty)
        or a
        sbc hl,de
        ld (pyout),hl
        ld b,3
cr_bis: push bc
        call bisect
        pop bc
        djnz cr_bis
        ld a,(t_tile)
        cp 1
        jr nz,cr_t2
        ld a,2
        jr cr_ink
cr_t2:  cp 2
        jr nz,cr_t3
        ld a,7
        jr cr_ink
cr_t3:  ld a,5
cr_ink: ld (cink),a
cr_draw:
        ld hl,(dhi)
        call sar4
        ld a,l
        ld (d_idx),a
        ret

bisect: ld hl,(pxin)
        sra h
        rr l
        ld de,(pxout)
        ex de,hl
        sra h
        rr l
        add hl,de
        ld (pxmid),hl
        ld hl,(pyin)
        sra h
        rr l
        ld de,(pyout)
        ex de,hl
        sra h
        rr l
        add hl,de
        ld (pymid),hl
        ld hl,(dhi)
        sra h
        rr l
        ld de,(dlo)
        ex de,hl
        sra h
        rr l
        add hl,de
        ld (dmid),hl
        ld hl,(pxmid)
        ld de,(pymid)
        call celltest
        or a
        jr z,bis_out
        ld hl,(pxmid)
        ld (pxin),hl
        ld hl,(pymid)
        ld (pyin),hl
        ld hl,(dmid)
        ld (dhi),hl
        ret
bis_out:
        ld hl,(pxmid)
        ld (pxout),hl
        ld hl,(pymid)
        ld (pyout),hl
        ld hl,(dmid)
        ld (dlo),hl
        ret

celltest:
        ld a,d
        and 31
        ld b,a
        and 7
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a
        ld c,a
        ld a,h
        and 31
        add a,c
        ld l,a
        ld a,b
        srl a
        srl a
        srl a
        add a,MAPH
        ld h,a
        ld a,(hl)
        ret

fillcol:
        ; ¿cambia algo respecto al fotograma anterior?
        ld a,(ccol)
        ld e,a
        ld d,0
        ld hl,ptop
        add hl,de
        ld a,(ctop)
        cp (hl)
        jr nz,fc_do
        ld hl,pbot
        add hl,de
        ld a,(cbot)
        cp (hl)
        jr nz,fc_do
        ld hl,pink
        add hl,de
        ld a,(cink)
        cp (hl)
        ret z
fc_do:
        ld a,(ccol)
        ld e,a
        ld d,0
        ld hl,ptop
        add hl,de
        ld a,(ctop)
        ld (hl),a
        ld hl,pbot
        add hl,de
        ld a,(cbot)
        ld (hl),a
        ld hl,pink
        add hl,de
        ld a,(cink)
        ld (hl),a
        ld a,(ccol)
        ld hl,0x4000
        add a,l
        ld l,a
        ld a,(ccol)
        ld de,0x5800
        add a,e
        ld e,a
        xor a
        ld (fc_r),a
        ; ---- 1) cielo
        ld a,(ctop)
        srl a
        srl a
        srl a
        ld b,a
        ld a,0x08
        ld (wattr),a
        xor a
        ld (wval),a
        call fc_blk
        ; ---- 2) mixto arriba
        ld a,(cbot)
        ld b,a
        ld a,(ctop)
        cp b
        jr nc,fc_flr_l
        ld a,(ctop)
        and 7
        jr z,fc_no_top
        ld a,8
        ld c,a
        ld a,(ctop)
        and 7
        ld b,a
        ld a,c
        sub b
        ld b,a
        ld a,(cink)
        add a,0x08
        ld (wattr),a
        call fc_part2
fc_no_top:
        ; ---- 3) muros completos
        ld a,(cbot)
        srl a
        srl a
        srl a
        ld c,a
        ld a,(fc_r)
        ld b,a
        ld a,c
        sub b
        jr z,fc_no_wall
        jr c,fc_no_wall
        ld b,a
        ld a,0xFF
        ld (wval),a
        ld a,(cink)
        ld c,a
        add a,a
        add a,a
        add a,a
        or c
        ld (wattr),a
        call fc_blk
fc_no_wall:
        ; ---- 4) mixto abajo
        ld a,(cbot)
        and 7
        jr z,fc_no_bot
        ld a,(fc_r)
        cp 22
        jr nc,fc_no_bot
        ld a,(cbot)
        and 7
        ld b,a
        ld a,(cink)
        add a,0x30
        ld (wattr),a
        call fc_part
fc_no_bot:
        ; ---- 5) suelo
fc_flr_l:
        ld a,(fc_r)
        ld b,a
        ld a,22
        sub b
        jr z,fc_end
        jr c,fc_end
        ld b,a
        xor a
        ld (wval),a
        ld a,0x30
        ld (wattr),a
        call fc_blk
fc_end: ret

fc_adv: ld a,l
        add a,32
        ld l,a
        jr nc,fcv1
        ld a,h
        add a,8
        ld h,a
fcv1:   ld a,e
        add a,32
        ld e,a
        jr nc,fcv2
        inc d
fcv2:   ld a,(fc_r)
        inc a
        ld (fc_r),a
        ret

fc_blk: ld a,b
        or a
        ret z
        ld a,(fc_r)
        add a,b
        ld (fc_r),a
fcb0:   ld a,h
        add a,7
        ld h,a
        ld a,(wval)
        ld (hl),a
        dec h
        ld (hl),a
        dec h
        ld (hl),a
        dec h
        ld (hl),a
        dec h
        ld (hl),a
        dec h
        ld (hl),a
        dec h
        ld (hl),a
        dec h
        ld (hl),a
        ld (hl),a
        ld a,(wattr)
        ld (de),a
        ld a,l
        add a,32
        ld l,a
        jr nc,fcb1
        ld a,h
        add a,8
        ld h,a
fcb1:   ld a,e
        add a,32
        ld e,a
        jr nc,fcb2
        inc d
fcb2:   djnz fcb0
        ret

; bloque parcial de ARRIBA: (8-b) filas de cielo (0) y luego b filas de muro (0xFF)
fc_part2:
        ld a,b
        ld (fc_n),a
        ld a,8
        sub b
        ld b,a
        or a
        jr z,fp2_w
        xor a
fp2_c:  ld (hl),a
        inc h
        djnz fp2_c
fp2_w:  ld a,(fc_n)
        ld b,a
        or a
        jr z,fp_e
        ld a,0xFF
fp2_a:  ld (hl),a
        inc h
        djnz fp2_a
        jr fp_e

fc_part: ld a,b
        ld (fc_n),a
        or a
        jr z,fp_b
fp_a:   ld a,0xFF
        ld (hl),a
        inc h
        djnz fp_a
fp_b:   ld a,8
        ld b,a
        ld a,(fc_n)
        ld c,a
        ld a,b
        sub c
        ld b,a
        or a
        jr z,fp_e
        xor a
fp_c:   ld (hl),a
        inc h
        djnz fp_c
fp_e:   ld a,h
        sub 8
        ld h,a
        ld a,(wattr)
        ld (de),a
        call fc_adv
        ret

; ---- precalc: raycastea las 128 direcciones x 32 columnas (jugador fijo)
precalc:
        ld hl,rayd
        ld (rtab),hl
        ld hl,rayi
        ld (ritab),hl
        xor a
        ld (dir),a
pc_d:   call setup_rays
        xor a
        ld (ccol),a
pc_c:   call cast_ray
        ld hl,(rtab)
        ld a,(d_idx)
        ld (hl),a
        inc hl
        ld (rtab),hl
        ld hl,(ritab)
        ld a,(cink)
        ld (hl),a
        inc hl
        ld (ritab),hl
        ld hl,(rdx)
        ld de,(ddx)
        add hl,de
        ld (rdx),hl
        ld hl,(rdy)
        ld de,(ddy)
        add hl,de
        ld (rdy),hl
        ld a,(ccol)
        inc a
        ld (ccol),a
        cp 32
        jr nz,pc_c
        ; progreso: un punto cada 8 direcciones en la fila 14
        ld a,(dir)
        and 7
        jr nz,pc_n
        push af
        ld a,46
        call pchar
        pop af
pc_n:   ld a,(dir)
        inc a
        ld (dir),a
        cp 128
        jr nz,pc_d
        xor a
        ld (dir),a
        ret

; ============================================================ sprites
mulni:  ld b,a
        ld d,0
        ld e,0
mn_l:   ld a,b
        or a
        jr z,mn_e
        rra
        ld b,a
        jr nc,mn_n
        ex de,hl
        add hl,de
        ex de,hl
mn_n:   add hl,hl
        jr mn_l
mn_e:   ex de,hl
        ret

; muln: HL *= A (A con signo -31..31)
muln:   push af
        bit 7,a
        jr z,mn_pos
        neg
        call mulni
        ld de,0
        ex de,hl
        or a
        sbc hl,de
        pop af
        ret
mn_pos: call mulni
        pop af
        ret

; divsm: HL = num, DE = divisor (>0) -> A = cociente (0..31)
divsm:  ld (dv_n),hl
        ex de,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld (dv_d),hl
        ld a,16
        ld (dv_bit),a
        xor a
        ld (dv_q),a
        ld b,5
dv_l:   ld hl,(dv_n)
        ld de,(dv_d)
        or a
        sbc hl,de
        jr c,dv_skip
        ld (dv_n),hl
        ld a,(dv_q)
        ld c,a
        ld a,(dv_bit)
        add a,c
        ld (dv_q),a
dv_skip:
        ld hl,(dv_d)
        srl h
        rr l
        ld (dv_d),hl
        ld a,(dv_bit)
        srl a
        ld (dv_bit),a
        djnz dv_l
        ld a,(dv_q)
        ret

; addr_y: A = y, C = col -> DE = direccion de pantalla (no toca B)
