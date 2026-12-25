; ---------------------------------------------------------------------------
; p4_ai.asm — policias: vision, ruta BFS, movimiento, disparo, desactivar
; ---------------------------------------------------------------------------

; pcell: B = x, C = y -> HL = celda (fila*32+col)
pcell:  ld a,b
        srl a
        srl a
        srl a
        ld (pc_col),a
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
        ld a,(pc_col)
        ld e,a
        ld d,0
        add hl,de
        ret

; aimdir: B,C = origen (x1,y1); D,E = destino (x2,y2) -> A = dir 0..15
aimdir: ld h,b
        ld a,d
        sub h
        ld l,a
        ld h,0
        jr nc,am1
        ld h,0xFF
am1:    push hl
        ld h,c
        ld a,e
        sub h
        ld l,a
        ld h,0
        jr nc,am2
        ld h,0xFF
am2:    ld d,h
        ld e,l
        pop hl
        jp dirto

; ---------------------------------------------------------------------------
; cellpad: HL = celda 32-ancha (0..671) -> HL = indice relleno (34x23)
cellpad:
        ld a,l
        and 31
        ld c,a                  ; col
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
        add a,b                 ; A = fila (0..20)
        ld l,a
        ld h,0
        add hl,hl               ; 2r
        push hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; 32r
        pop de
        add hl,de               ; 34r
        ld e,c
        ld d,0
        add hl,de               ; + col
        ld de,35                ; + 34 + 1
        add hl,de
        ret

; pad2cell: HL = indice relleno -> HL = celda 32-ancha
pad2cell:
        ld d,0
p2c_l:  ld a,h
        or a
        jr nz,p2c_s
        ld a,l
        cp 34
        jr c,p2c_d
p2c_s:  ld a,l
        sub 34
        ld l,a
        jr nc,p2c_n
        dec h
p2c_n:  inc d
        jr p2c_l
p2c_d:  ld a,l
        dec a
        ld c,a                  ; col
        ld a,d
        dec a                   ; fila
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; fila*32
        ld e,c
        ld d,0
        add hl,de
        ret

; bfs: rellena bfs_v (34x23) desde bfs_s0 hasta bfs_goal
bfs:    ld hl,(bfs_s0)
        call cellpad
        ld (bfs_s0p),hl
        ld hl,(bfs_goal)
        call cellpad
        ld (bfs_gp),hl
        ld hl,bfs_v
        ld de,bfs_v+1
        ld bc,781
        ld (hl),0xFF
        ldir
        ld de,(bfs_s0p)
        ld hl,bfs_v
        add hl,de
        ld (hl),0xFE
        ld hl,(bfs_s0p)
        ld (bfs_q),hl
        ld hl,0
        ld (bfs_head),hl
        ld hl,2
        ld (bfs_tail),hl
bfs_l:  ld hl,(bfs_head)
        ld de,(bfs_tail)
        or a
        sbc hl,de
        ret z
        ld hl,(bfs_head)
        ld de,bfs_q
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (bfs_cell),de
        ld hl,(bfs_head)
        inc hl
        inc hl
        ld (bfs_head),hl
        xor a
        ld (bfs_d),a
bfs_dl: ld a,(bfs_d)
        add a,a
        ld e,a
        ld d,0
        ld hl,BFSD
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,(bfs_cell)
        add hl,de
        ld (bfs_nb),hl
        ld de,bfs_v
        add hl,de
        ld a,(hl)
        cp 0xFF
        jp nz,bfs_dn
        push hl
        ld de,WALK
        ld hl,(bfs_nb)
        add hl,de
        ld a,(hl)
        or a
        pop hl
        jp nz,bfs_dn
        ld a,(bfs_d)
        xor 1
        ld (hl),a
        ld hl,(bfs_tail)
        ld de,bfs_q
        add hl,de
        ld de,(bfs_nb)
        ld (hl),e
        inc hl
        ld (hl),d
        ld hl,(bfs_tail)
        inc hl
        inc hl
        ld (bfs_tail),hl
        ld hl,(bfs_nb)
        ld de,(bfs_gp)
        or a
        sbc hl,de
        ret z
bfs_dn: ld a,(bfs_d)
        inc a
        ld (bfs_d),a
        cp 4
        jp nz,bfs_dl
        jp bfs_l

; bfs_path: ruta (indices rellenos) desde bfs_goal hasta bfs_s0 -> bpath en celdas
bfs_path:
        ld a,(bp_slot)
        dec a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,bpath
        add hl,de
        ld (bp_cur),hl
        ld hl,(bfs_gp)
        ld (bp_idx),hl
        xor a
        ld (bp_n),a
bp_l:   ld hl,(bp_idx)
        ld de,(bfs_s0p)
        or a
        sbc hl,de
        jr z,bp_done
        ld a,(bp_n)
        cp 8
        jr z,bp_done
        ld hl,(bp_idx)
        call pad2cell
        push hl
        ld a,(bp_n)
        add a,a
        ld e,a
        ld d,0
        ld hl,(bp_cur)
        add hl,de
        pop de
        ld (hl),e
        inc hl
        ld (hl),d
        ld a,(bp_n)
        inc a
        ld (bp_n),a
        ld hl,bfs_v
        ld de,(bp_idx)
        add hl,de
        ld a,(hl)
        cp 0xFF
        jr z,bp_done
        cp 0xFE
        jr z,bp_done
        add a,a
        ld e,a
        ld d,0
        ld hl,BFSD
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,(bp_idx)
        add hl,de
        ld (bp_idx),hl
        jr bp_l
bp_done:
        ld a,(bp_n)
        ld hl,(bp_ptr)
        ld de,13
        add hl,de
        ld (hl),a
        or a
        jr z,bp_cero
        dec a
        inc hl
        ld (hl),a
        ret
bp_cero:
        inc hl
        ld (hl),0
        ret


; mkfield: HL = celda objetivo -> llena FIELD (782) con la direccion hacia el objetivo
mkfield:
        ld (bfs_s0),hl
        ld hl,0xFFFF
        ld (bfs_goal),hl
        call bfs
        ld hl,bfs_v
        ld de,FIELD
        ld bc,782
        ldir
        ret

; ---------------------------------------------------------------------------
