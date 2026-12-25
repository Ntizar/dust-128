; ---------------------------------------------------------------------------
; p0_data.asm — segmento de datos (0xC000): tablas + variables + textos
; ---------------------------------------------------------------------------
        org 0xC000
DATA:   incbin "data.bin"

BIT8:   db 0x80,0x40,0x20,0x10,8,4,2,1

; ---- estado general
gstate: db 0
rng:    dw 0xACE1
keys:   db 0
keysP:  db 0
keys2:  db 0
keys2P: db 0
score:  dw 0
fase:   db 0            ; 0 asalto, 1 defendiendo, 2 ganada, 3 perdida
btime:  dw 0            ; ticks restantes de bomba
nivel:  db 1
lenv:   db 1
pshoot: db 0
hudcnt: db 0
eframe: db 0
frztmr: db 0
flashT: db 0
spotx:  db 0
spoty:  db 0
spotc:  db 0
kills:  db 0
bflcd:  db 0

; ---- jugador
px:     db 0
py:     db 0
pfx:    db 0
pfy:    db 0
pdir:   db 0
aim_ext: db 0          ; 1 = la direccion la fija el host (raton/pantalla), no las teclas
php:    db 100
parm:   db 100
phelm:  db 1
pweap:  db 0
pak:    db 30
pdeag:  db 7
pcd:    db 0
phumo:  db 2
pflash: db 2
pfrag:  db 2
pplant: db 0
pblind: db 0
pdead:  db 0

; ---- bots (3 x 32 bytes)
EBOT:   ds 96

; ---- granadas (SoA, 3 slots)
gn_act: ds 3
gn_x:   ds 3
gn_y:   ds 3
gn_vx:  ds 3
gn_vy:  ds 3
gn_fz:  ds 3
gn_ty:  ds 3
gn_fx:  ds 3
gn_fy:  ds 3
; ---- humos (SoA, 3)
sm_act: ds 3
sm_x:   ds 3
sm_y:   ds 3
sm_ttl: ds 3
; ---- trazadoras (SoA, 8)
sh_x:   ds 8
sh_y:   ds 8
sh_ttl: ds 8
; ---- varios de juego
bombcell: dw 0
ACELL:  dw 181
sp_try: db 0
sp_att: db 0
sp_cx:  db 0
sp_cy:  db 0
reg_x0: db 0
reg_y0: db 0
sp_res: db 0
sp_hx:  db 0
sp_hy:  db 0
hb_slot: db 0
hb_ptr: dw 0
dp_dmg: db 0
as_xy:  dw 0
tr_dx:  db 0
tr_dy:  db 0
tr_sx:  db 0
tr_sy:  db 0
tg_type: db 0
tg_vx:  db 0
tg_vy:  db 0
gn_i:   db 0
gn_e:   db 0
gn_tmp: db 0
sm_e:   db 0
efx_t:  db 0
efx_x:  db 0
efx_y:  db 0
pbl_t:  db 0
botfx:  db 0
bt_see: db 0
bt_dst: db 0
bt_dir: db 0
ai_i:   db 0
ai_d:   db 0
ai_x1:  db 0
ai_x2:  db 0
ai_y1:  db 0
ai_y2:  db 0
ai_cx:  db 0
ai_cy:  db 0
msgx:   db 0
msgt:   db 0
respawn_n: db 0
ray_smk: db 0
nohs:   db 0
sb_cx:  db 0
sm_hit: db 0
sm_i:   db 0
sm_hp:  db 0
ds_x:   db 0
ds_y:   db 0
ds_r:   db 0
ds_r1:  db 0
ds_c:   db 0
ds_c1:  db 0
ds_cx:  db 0
ds_cy:  db 0
ds_mode: db 0
bl_ptr: dw 0
bl_slot: db 0
bl_bx:  db 0
bl_by:  db 0
bfs_s0: dw 0
bfs_goal: dw 0
bfs_cell: dw 0
bfs_nb: dw 0
bfs_r:  db 0
bfs_c:  db 0
bfs_d:  db 0
bfs_head: dw 0
bfs_tail: dw 0
bp_ptr: dw 0
bp_idx: dw 0
bp_n:   db 0
bp_slot: db 0
bpath:  ds 48
BFSD:   dw -34,34,-1,1
KEYDIR: db 0xFF,12,4,0xFF,8,10,6,0xFF,0,14,2,0xFF,0xFF,0xFF,0xFF,0xFF
SMKPAT: db 0x66,0x99,0x66,0x99,0x66,0x99,0x66,0x99
bt_lx:  db 0
bt_ly:  db 0
bt_reac: db 0
bt_err: db 0
bt_tmp: db 0
ai_n:   db 0
ai_mode: db 0
rn_t:   db 0
sc_cell: dw 0
g_fr:   db 0
g_v:    db 0
g_d:    db 0
g_new:  db 0
db_x:   db 0
db_y:   db 0
dg_x:   db 0
sc_r:   db 0
sc_c:   db 0
pc_col: db 0
bp_cur: dw 0
bt_sees2: db 0
bt_lvl: db 0
bt_res:  db 0
bt_gx:  db 0
bm_dx:  db 0
bm_dy:  db 0
bm_hdir: db 0xFF
bm_vdir: db 0xFF
bm_c1:  db 0xFF
bm_c2:  db 0xFF
bm_dir: db 0
bm_spd: db 1
bm_sx:  db 0
bm_sy:  db 0
bm_nx:  db 0
bm_ny:  db 0
MVX:    db 1,0,0xFF,0
MVY:    db 0,1,0,0xFF
bt_gy:  db 0
fl_prev: db 0
btimer: db 0
tscr:   db 0

; ---- disparo
reg_dx:   db 0
reg_dy:   db 0
reg_dmg:  db 0
reg_len:  db 0
reg_sh:   db 0          ; 0 jugador, 1..3 slot bot
ray_x:    dw 0
ray_y:    dw 0
ray_sx:   dw 0
ray_sy:   dw 0
ray_n:    db 0
ray_ix:   db 0
ray_iy:   db 0
ray_res:  db 0
ray_d0:   db 0
hitx:     db 0
hity:     db 0

; ---- temporales de rutinas
bk_x0:  db 0
bk_x1:  db 0
bk_y0:  db 0
bk_y1:  db 0
dt_sx:  db 0
dt_sy:  db 0
dt_ax:  dw 0
dt_ay:  dw 0
dt_m:   dw 0
dt_M:   dw 0
dt_l:   dw 0
dt_axis: db 0
rc_row: db 0
rc_col: db 0
rc_tile: db 0
rc_src: dw 0
rc_attr: db 0
ds_row: db 0
ds_col: db 0
er_c0:  db 0
er_r0:  db 0
er_n:   db 0
er_r:   db 0
SPRPTR: dw 0
SPRX0:  db 0
SPRY0:  db 0
SPRATTR: db 0
dw_src: dw 0
dw_x:   db 0
dw_sh:  db 0
dw_c:   db 0
dw_dst: dw 0
dw_y:   db 0
dw_r0:  db 0
dw_ap:  dw 0
sp_attr: db 0
sp_bit: db 0
eg_x:   db 0
eg_y:   db 0
eg_r:   db 0
eg_r1:  db 0
dg_attr: db 0
dg_xy:  dw 0
tx_col: db 0
tx_row: db 0
tx_attr: db 0
tx_dst: dw 0
tx_adst: dw 0
tx_str: dw 0
tx_num: db 0
tx_num16: dw 0
cr_row: db 0
cr_attr: db 0
dh_ss:  db 0
dh_mm:  db 0
mvspd:  db 0
mvdir:  db 0
mvptr:  dw 0
tmpnew: db 0
bkptr:  dw 0
rt_x:   dw 0
rt_y:   dw 0
rt_sx:  dw 0
rt_sy:  dw 0
rt_n:   db 0
rt_ix:  db 0
rt_iy:  db 0
bfs_q:  ds 1564
bfs_v:  ds 782
WALK:   ds 782
FIELD:  ds 782
bfs_s0p: dw 0
bfs_gp: dw 0
ai_cur: db 0
ai_ptr: dw 0

; ---- textos
s_vida:  db "VIDA:",0
s_esc:   db "ESC:",0
s_casco: db "CASCO:",0
s_si:    db "SI",0
s_no:    db "NO",0
s_ak:    db "AK:",0
s_dgl:   db "DGL:",0
s_h:     db "H:",0
s_f:     db "F:",0
s_r:     db "R:",0
s_kak:   db "[AK]",0
s_kdgl:  db "[DGL]",0
s_bomba: db "BOMBA:",0
s_plant: db "PLANT ",0
s_ronda: db "R:",0
s_nv:    db "NV:",0
s_pts:   db "P:",0
s_dash:  db "--:--",0
s_t1:    db "DUST 128",0
s_t2:    db "COUNTER-STRIKE EN 128K",0
s_t3:    db "QAOP MOVER  ESPACIO DISPARAR",0
s_t4:    db "1 AK-47  2 DESERT EAGLE",0
s_t5:    db "3 HUMO  4 FLASH  5 FRAG",0
s_t6:    db "E PLANTAR EN LA ZONA A",0
s_t7:    db "PULSA ESPACIO PARA JUGAR",0
s_t8:    db "PLANTA Y DEFIENDE LA BOMBA",0
s_t9:    db "3 POLICIAS VIENEN A POR TI",0
s_rw:    db "BOMBA EXPLOTADA - GANAS",0
s_rl:    db "RONDA PERDIDA",0
s_next:  db "SIGUIENTE RONDA",0
s_go:    db "GAME OVER",0
s_go2:   db "PULSA ESPACIO",0
s_rd:    db "RONDA ",0
s_dfs:   db "LA BOMBA FUE DESACTIVADA",0
s_mu:    db "TE HAN MATADO",0
