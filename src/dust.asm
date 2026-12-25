; ============================================================================
; DUST 128 - Counter-Strike (fan game) para ZX Spectrum 128K / 48K en RAM
; Código en 0x8000 (una sola pasada del cargador), datos+tables en 0xC000.
; Ensamblador: tools/z80asm.py (dos pasadas, sin IX/IY).
; ============================================================================

        org 0x8000

START:
        di
        ld sp,0xF800
        xor a
        ld (0x5C3A),a?       ; (no: sin ROM calls; se elimina en build)
        out (0xFE),a         ; borde negro
        call init_pal
        call drawscene
        call title_screen

; ----------------------------------------------------------------------------
; Bucle principal: un "tick" = 1/25 s aprox (espera calibrada en wait_frame)
; ----------------------------------------------------------------------------
MAIN:
        ld hl,(rng)
        ld a,h
        or l
        jr nz,MN1
        ld hl,0xACE1
        ld (rng),hl
MN1:
        call readkeys
        call tick
        ld a,(eframe)
        inc a
        ld (eframe),a
        call wait_frame
        jr MAIN

; espera: bucle anidado; 1 tick ~ 140.000 T-estados
wait_frame:
        push bc
        push de
        ld b,200
WF1:    ld de,0
WF2:    dec de
        ld a,d
        or e
        jr nz,WF2
        djnz WF1
        pop de
        pop bc
        ret

; ----------------------------------------------------------------------------
; tick: reparte según el estado de juego
; ----------------------------------------------------------------------------
tick:
        ld a,(gstate)
        or a
        jr z,tk_title
        cp 1
        jp z,play_tick
        cp 4
        jp z,go_over_tick
        call play_tick          ; 2/3: banner de fin de ronda
        ret
tk_title:
        ret

; ----------------------------------------------------------------------------
; init_pal: pinta la paleta de atributos (48 celdas) con el mapa de atributos
; ----------------------------------------------------------------------------
init_pal:
        ld hl,paltab
        ld de,SCRATT
        ld bc,768
        ldir
        ret

; ============================================================================
; TABLAS: paltab en data (se genera abajo en DATA, fuera de código)
; ============================================================================

; ----------------------------------------------------------------------------
; drawscene: repinta las 21 filas de juego desde MAP
; ----------------------------------------------------------------------------
drawscene:
        ld a,0
        ld (sc_row),a
DS1:
        ld a,0
        ld (sc_col),a
DS2:
        call recell_cur
        ld a,(sc_col)
        inc a
        ld (sc_col),a
        cp 32
        jr nz,DS2
        ld a,(sc_row)
        inc a
        ld (sc_row),a
        cp 21
        jr nz,DS1
        ret

; recell_cur: repinta la celda (sc_col, sc_row) desde MAP/TILES a pantalla
recell_cur:
        ld a,(sc_row)
        ld b,a
        ld a,(sc_col)
        ld c,a
        call tptr               ; HL = &MAP[row*32+col], A = tile
        ld (rc_tile),a
        ; HL -> ptr mapa, conservar
        push hl
        ld e,a
        ld d,0
        ld hl,TILES
        add hl,de
        add hl,de
        add hl,de
        ld a,l
        ld l,h
        ld h,a                  ; ×8
        push hl? 
        pop de
        ; DE = &TILES[tile*8]  (se recompone abajo)
        pop hl
        ret

; ============================================================================
; El resto del código está en src/ai.asm (se concatena en build.py)
; ============================================================================
