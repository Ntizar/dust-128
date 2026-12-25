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
