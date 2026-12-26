FONT: equ 0xC000
MAP: equ 0xC200
SPOTS: equ 0xC4A0
HTAB: equ 0xC520
DIRX: equ 0xC920
DIRY: equ 0xCA20
PLX: equ 0xCB20
PLY: equ 0xCC20
SPRCOP: equ 0xCD20
SPRSTAR: equ 0xCD50
NSPOTS: equ 0x0040
MAPH: equ 0x00C2
FONTH: equ 0x00C0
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
os_ab:  ; |lat| > dep -> fuera (FOV de 90 grados)
        ld hl,(t_dep)
        ld de,(t_lat)
        or a
        sbc hl,de
        jp c,os_far
        ; q = lat*16/dep
        ld hl,(t_lat)
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl              ; *16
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
        ld a,0x06
        ld (tx_attr),a
        ld a,2
        ld (tx_row),a
        ld a,10
        ld (tx_col),a
        ld hl,s_t1
        call prstr
        ld a,0x05
        ld (tx_attr),a
        ld a,5
        ld (tx_row),a
        ld a,8
        ld (tx_col),a
        ld hl,s_t2
        call prstr
        ld a,0x07
        ld (tx_attr),a
        ld a,9
        ld (tx_row),a
        ld a,11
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
        ld a,0x04
        ld (tx_attr),a
        ld a,17
        ld (tx_row),a
        ld a,10
        ld (tx_col),a
        ld hl,s_t6
        call prstr
        ld a,0x05
        ld (tx_attr),a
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
        ld a,10
        ld (tx_col),a
        ld hl,s_e1
        call prstr
        ld a,6
        ld (tx_row),a
        ld a,10
        ld (tx_col),a
        ld hl,s_e2
        call prstr
        ld a,19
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
        ld a,19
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
