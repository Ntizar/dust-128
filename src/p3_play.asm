; ---------------------------------------------------------------------------
; p3_play.asm — movimiento, jugador, disparo (rayo), daño
; ---------------------------------------------------------------------------

; emove: HL = entidad (x,y,fx,fy en 0..3), B = dir (0..15), C = vel (1 o 2)
emove:  ld a,c
        ld (mvspd),a
        ld a,b
        ld (mvdir),a
        ld (mvptr),hl
        ; ---- eje X
        ld e,a
        ld d,0
        ld hl,DX16
        add hl,de
        ld b,(hl)
        ld a,(mvspd)
        cp 2
        jr nz,emx0
        sla b
emx0:   ld hl,(mvptr)
        inc hl
        inc hl
        ld a,(hl)              ; fx
        add a,b
        ld c,a
        sra a
        sra a
        sra a
        sra a
        ld b,a                 ; delta
        ld a,c
        and 15
        ld (hl),a
        ld a,b
        or a
        jr z,em_y
        dec hl
        dec hl                 ; -> x
        push hl
        inc hl
        ld c,(hl)              ; y
        dec hl
        ld a,(hl)
        add a,b
        ld (tmpnew),a
        ld b,a
        call blocked
        pop hl
        or a
        jr nz,em_y
        ld a,(tmpnew)
        ld (hl),a
em_y:   ld a,(mvdir)
        ld e,a
        ld d,0
        ld hl,DY16
        add hl,de
        ld b,(hl)
        ld a,(mvspd)
        cp 2
        jr nz,emy0
        sla b
emy0:   ld hl,(mvptr)
        inc hl
        inc hl
        inc hl
        ld a,(hl)              ; fy
        add a,b
        ld c,a
        sra a
        sra a
        sra a
        sra a
        ld b,a
        ld a,c
        and 15
        ld (hl),a
        ld a,b
        or a
        ret z
        dec hl
        dec hl
        dec hl                 ; -> x
        push hl
        inc hl
        ld a,(hl)              ; y
        add a,b
        ld (tmpnew),a
        ld c,a                 ; y nueva
        dec hl
        ld b,(hl)              ; x
        call blocked
        pop hl
        or a
        ret nz
        inc hl
        ld a,(tmpnew)
        ld (hl),a
        ret

; ---------------------------------------------------------------------------
; upd_player: movimiento, plantar, armas
; ---------------------------------------------------------------------------
upd_player:
        ld a,(pdead)
        or a
        ret nz
        ld a,(pblind)
        or a
        ret nz
        ; --- direccion por teclas QAOP
        ld a,(keys)
        and 0x1E
        jr z,up_nomove
        rrca
        ld e,a
        ld d,0
        ld hl,KEYDIR
        add hl,de
        ld a,(hl)
        cp 0xFF
        jr z,up_nomove
        ld b,a
        ld a,(aim_ext)
        or a
        jr nz,up_aim
        ld a,b
        ld (pdir),a            ; sin puntero: mira hacia donde camina
up_aim: ld hl,px
        ld c,2
        call emove
up_nomove:
        ; --- cambiar arma
        ld a,(keys)
        bit 6,a
        jr z,up_w1
        ld a,(keysP)
        bit 6,a
        jr nz,up_w1
        xor a
        ld (pweap),a
up_w1:  ld a,(keys)
        bit 7,a
        jr z,up_w2
        ld a,(keysP)
        bit 7,a
        jr nz,up_w2
        ld a,1
        ld (pweap),a
up_w2:
        ; --- granadas (flanco de tecla)
        ld a,(keys2)
        bit 0,a
        jr z,up_g1
        ld a,(keys2P)
        bit 0,a
        jr nz,up_g1
        ld a,(phumo)
        or a
        jr z,up_g1
        dec a
        ld (phumo),a
        ld a,1
        call throw_gren
up_g1:  ld a,(keys2)
        bit 1,a
        jr z,up_g2
        ld a,(keys2P)
        bit 1,a
        jr nz,up_g2
        ld a,(pflash)
        or a
        jr z,up_g2
        dec a
        ld (pflash),a
        ld a,2
        call throw_gren
up_g2:  ld a,(keys2)
        bit 2,a
        jr z,up_g3
        ld a,(keys2P)
        bit 2,a
        jr nz,up_g3
        ld a,(pfrag)
        or a
        jr z,up_g3
        dec a
        ld (pfrag),a
        ld a,3
        call throw_gren
up_g3:
        ; --- plantar la bomba (E mantenida en zona A)
        ld a,(fase)
        or a
        jr nz,up_plant_end
        ld a,(keys)
        and 0x20
        jr z,up_plant_dec
        ld a,(px)
        srl a
        srl a
        srl a
        ld c,a
        ld a,(py)
        srl a
        srl a
        srl a
        ld b,a
        call tptr
        cp 3
        jr nz,up_plant_dec
        ld a,(pplant)
        inc a
        ld (pplant),a
        cp 32
        jr c,up_plant_end
        ; ---- bomba armada
        xor a
        ld (pplant),a
        ld a,1
        ld (fase),a
        ld hl,1250
        ld (btime),hl
        ; celda de la bomba
        ld a,(px)
        ld b,a
        ld a,(py)
        ld c,a
        call pcell
        ld (bombcell),hl
        call mkfield
        jr up_plant_end
up_plant_dec:
        ld a,(pplant)
        or a
        jr z,up_plant_end
        dec a
        ld (pplant),a
up_plant_end:
        call shoot_player
        ret

; ---------------------------------------------------------------------------
; shoot_player: gestiona cooldown, municion, recarga y disparo
shoot_player:
        ld a,(pcd)
        or a
        jr z,sp_chk
        dec a
        ld (pcd),a
        ret
sp_chk: ld a,(keys)
        and 1
        ret z
        ld a,(pblind)
        or a
        ret nz
        ld a,(pweap)
        or a
        jr nz,sp_dg
        ld a,(pak)
        or a
        jr nz,sp_akf
        ld a,30
        ld (pak),a
        ld a,10
        ld (pcd),a
        ret
sp_akf: dec a
        ld (pak),a
        ld a,3
        ld (pcd),a
        ld a,33
        jr sp_go
sp_dg:  ld a,(pdeag)
        or a
        jr nz,sp_dgf
        ld a,7
        ld (pdeag),a
        ld a,14
        ld (pcd),a
        ret
sp_dgf: dec a
        ld (pdeag),a
        ld a,9
        ld (pcd),a
        ld a,55
sp_go:  ld (reg_dmg),a
        xor a
        ld (reg_sh),a
        ld a,120
        ld (reg_len),a
        ld a,(px)
        ld (reg_x0),a
        ld a,(py)
        ld (reg_y0),a
        ; disparo principal
        ld a,(pweap)
        or a
        jr z,sp_akshot
        ld a,(pdir)
        call fire_dir
        jr sp_eval
sp_akshot:
        ld a,(pdir)
        call fire_dir_spr
sp_eval:
        cp 3
        jr nc,sp_gotbot
        ld (sp_res),a
        ld a,(hitx)
        ld (sp_hx),a
        ld a,(hity)
        ld (sp_hy),a
        ; asistencia: dir-1
        ld a,(pdir)
        dec a
        and 15
        call fire_dir
        cp 3
        jr nc,sp_gotbot
        ; asistencia: dir+1
        ld a,(pdir)
        inc a
        and 15
        call fire_dir
        cp 3
        jr nc,sp_gotbot
        ; ninguno: restaurar resultado original
        ld a,(sp_res)
        ld (ray_res),a
        ld a,(sp_hx)
        ld (hitx),a
        ld a,(sp_hy)
        ld (hity),a
        jr sp_trace
sp_gotbot:
        ld (ray_res),a
sp_trace:
        call add_tracers
        ld a,(ray_res)
        cp 3
        ret c
        sub 2
        jp hitbot

; fire_dir: A = dir -> prepara reg_dx/reg_dy y llama ray -> A
fire_dir:
        ld e,a
        ld d,0
        ld hl,DX16
        add hl,de
        ld a,(hl)
        ld (reg_dx),a
        ld hl,DY16
        add hl,de
        ld a,(hl)
        ld (reg_dy),a
        jp ray

; fire_dir_spr: como fire_dir pero con dispersion +-1 (AK)
fire_dir_spr:
        ld e,a
        ld d,0
        ld hl,DX16
        add hl,de
        ld a,(hl)
        ld (reg_dx),a
        ld hl,DY16
        add hl,de
        ld a,(hl)
        ld (reg_dy),a
        call prng
        and 1
        add a,a
        dec a
        ld b,a
        ld a,(reg_dx)
        add a,b
        ld (reg_dx),a
        call prng
        and 1
        add a,a
        dec a
        ld b,a
        ld a,(reg_dy)
        add a,b
        ld (reg_dy),a
        jp ray

; ---------------------------------------------------------------------------
; ray: rayo desde reg_x0/reg_y0 con direccion reg_dx/reg_dy, reg_len pasos
;   salida A: 0 nada, 1 muro, 2 jugador, 3..5 bot (slot+2)
;   hitx/hity = punto de impacto
; ---------------------------------------------------------------------------
ray:    ld a,(reg_dx)
        ld l,a
        ld h,0
        bit 7,a
        jr z,ry1
        dec h
ry1:    add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld (ray_sx),hl
        ld a,(reg_dy)
        ld l,a
        ld h,0
        bit 7,a
        jr z,ry2
        dec h
ry2:    add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld (ray_sy),hl
        ld hl,0
        ld (ray_x),hl
        ld (ray_y),hl
        ld a,(reg_x0)
        ld (ray_x+1),a
        ld a,(reg_y0)
        ld (ray_y+1),a
        ld a,(reg_len)
        ld (ray_n),a
ry_loop:
        ld hl,(ray_x)
        ld de,(ray_sx)
        add hl,de
        ld (ray_x),hl
        ld a,h
        ld (ray_ix),a
        ld hl,(ray_y)
        ld de,(ray_sy)
        add hl,de
        ld (ray_y),hl
        ld a,h
        ld (ray_iy),a
        ld a,(ray_ix)
        srl a
        srl a
        srl a
        cp 32
        jr nc,ry_wall
        ld c,a
        ld a,(ray_iy)
        srl a
        srl a
        srl a
        cp 21
        jr nc,ry_wall
        ld b,a
        call tptr
        call issolid
        or a
        jr nz,ry_wall
        ld a,(ray_smk)
        or a
        jr z,ry_nosmk
        ld a,(ray_ix)
        ld b,a
        ld a,(ray_iy)
        ld c,a
        call smk_block
        or a
        jr nz,ry_smk
ry_nosmk:
        call ray_ent
        or a
        jr nz,ry_hit
        ld a,(ray_n)
        dec a
        ld (ray_n),a
        jr nz,ry_loop
        xor a
        ret
ry_smk: ld a,6
        jr ry_hit
ry_wall:
        ld a,1
ry_hit: ld (ray_res),a
        ld a,(ray_ix)
        ld (hitx),a
        ld a,(ray_iy)
        ld (hity),a
        ld a,(ray_res)
        ret

; ray_ent: comprueba entidades en (ray_ix, ray_iy) -> A = 0 o resultado
ray_ent:
        ld a,(reg_sh)
        or a
        jr z,re_bots
        ld a,(pdead)
        or a
        jr nz,re_bots
        ld a,(px)
        ld c,a
        ld a,(ray_ix)
        call near
        jr nc,re_bots
        ld a,(py)
        ld c,a
        ld a,(ray_iy)
        call near
        jr nc,re_bots
        ld a,2
        ret
re_bots:
        ld hl,EBOT
        ld b,1
re_bl:  push bc
        push hl
        ld a,(reg_sh)
        cp b
        jr z,re_nx
        push hl
        ld de,8
        add hl,de
        ld a,(hl)
        pop hl
        or a
        jr z,re_nx
        ld a,(hl)
        ld c,a
        ld a,(ray_ix)
        call near
        jr nc,re_nx
        inc hl
        ld a,(hl)
        ld c,a
        dec hl
        ld a,(ray_iy)
        call near
        jr nc,re_nx
        pop hl
        pop bc
        ld a,b
        add a,2
        ret
re_nx:  pop hl
        pop bc
        ld de,32
        add hl,de
        inc b
        ld a,b
        cp 4
        jr nz,re_bl
        xor a
        ret

; ---------------------------------------------------------------------------
; add_shot: B = x, C = y -> busca hueco y añade trazadora (ttl 2)
add_shot:
        ld (as_xy),bc
        push bc
        ld hl,sh_ttl
        ld b,8
        ld de,0
as_l:   ld a,(hl)
        or a
        jr z,as_ok
        inc hl
        inc de
        djnz as_l
        pop bc
        ret
as_ok:  pop bc
        ld hl,sh_ttl
        add hl,de
        ld (hl),2
        ld hl,sh_x
        add hl,de
        ld a,b
        ld (hl),a
        ld hl,sh_y
        add hl,de
        ld a,c
        ld (hl),a
        ret

; add_tracers: 3 puntos entre (reg_x0,reg_y0) y (hitx,hity)
add_tracers:
        ld a,(hitx)
        ld (tr_dx),a
        ld a,(hitx)
        ld b,a
        ld a,(reg_x0)
        ld (tr_sx),a
        sub b
        neg
        ld (tr_dx),a          ; hitx - x0 (mod 256, se usa con signo por >>)
        ld a,(hity)
        ld (tr_dy),a
        ld b,a
        ld a,(reg_y0)
        ld (tr_sy),a
        sub b
        neg
        ld (tr_dy),a
        ; punto 1 = x0 + dx/2
        ld a,(tr_dx)
        sra a
        ld c,a
        ld a,(tr_sx)
        add a,c
        ld b,a
        ld a,(tr_dy)
        sra a
        ld c,a
        ld a,(tr_sy)
        add a,c
        ld c,a
        push bc
        call add_shot
        pop bc
        ; punto 2 = p1 + dx/4
        ld a,(tr_dx)
        sra a
        sra a
        add a,b
        ld b,a
        ld a,(tr_dy)
        sra a
        sra a
        add a,c
        ld c,a
        push bc
        call add_shot
        pop bc
        ; punto 3 = impacto
        ld a,(hitx)
        ld b,a
        ld a,(hity)
        ld c,a
        jp add_shot

; ---------------------------------------------------------------------------
; hitbot: A = slot (1..3); aplica reg_dmg (con tirada de cabeza)
hitbot:        ld (hb_slot),a
        call botptr
        ld (hb_ptr),hl
        ld a,(nohs)
        or a
        jr nz,hb_nh
        call prng
        and 3
        jr nz,hb_nh
        ld a,(reg_dmg)
        add a,a
        ld (reg_dmg),a
hb_nh:  ld hl,(hb_ptr)
        ld de,6
        add hl,de
        ld a,(hl)              ; armadura
        or a
        jr z,hb_arm0
        srl a
        ld (hl),a
        ld a,(reg_dmg)
        srl a
        ld (reg_dmg),a
hb_arm0:
        ld hl,(hb_ptr)
        ld de,5
        add hl,de
        ld a,(hl)              ; vida
        ld b,a
        ld a,(reg_dmg)
        cp b
        jr nc,hb_kill
        ld c,a
        ld a,b
        sub c
        ld (hl),a
        ret
hb_kill:
        ld (hl),0
        ld hl,(hb_ptr)
        ld de,8
        add hl,de
        ld (hl),0              ; estado muerto
        dec hl
        ld a,(hl)              ; nivel
        inc a
        cp 10
        jr c,hb_lvl
        ld a,9
hb_lvl: ld (hl),a
        add a,a
        ld b,a
        ld a,34
        sub b
        jr nc,hb_rs
        ld a,8
hb_rs:  ld hl,(hb_ptr)
        ld de,20
        add hl,de
        ld (hl),a              ; respawn
        ld hl,(score)
        ld de,100
        add hl,de
        ld (score),hl
        ld a,(kills)
        inc a
        ld (kills),a
        ld a,(px)
        ld (spotx),a
        ld a,(py)
        ld (spoty),a
        ld a,150
        ld (spotc),a
        ld hl,(hb_ptr)
        ld de,18
        add hl,de
        ld a,(px)
        ld (hl),a
        inc hl
        ld a,(py)
        ld (hl),a
        ; explosión de sangre visual: 2 trazadoras
        ret

; ---------------------------------------------------------------------------
; dmg_player: A = daño recibido (escudo reduce a la mitad)
dmg_player:
        ld (dp_dmg),a
        ld a,(parm)
        or a
        jr z,dp_na
        srl a
        ld (parm),a
        ld a,(dp_dmg)
        srl a
        ld (dp_dmg),a
dp_na:  ld a,(php)
        ld b,a
        ld a,(dp_dmg)
        cp b
        jr nc,dp_kill
        ld c,a
        ld a,b
        sub c
        ld (php),a
        ret
dp_kill:
        xor a
        ld (php),a
        ld a,1
        ld (pdead),a
        ; los policias aprenden del jugador: +1 nivel (max 9)
        ld hl,EBOT+7
        ld b,3
dpk_l:  ld a,(hl)
        cp 9
        jr nc,dpk_n
        inc a
        ld (hl),a
dpk_n:  ld de,32
        add hl,de
        djnz dpk_l
        ret
