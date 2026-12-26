#!/usr/bin/env python3
"""build_fp.py — ensambla DUST 128 FP (visor en primera persona para ZX Spectrum 128K).

Genera el bloque de datos (fuente, mapa, tabla de alturas, direcciones, sprites),
ensambla src/fp.asm y produce build/dustfp.bin + build/dustfp.tap + docs/fpimg.js
"""
import base64
import json
import math
import pathlib
import sys

ROOT = pathlib.Path(__file__).parent
sys.path.insert(0, str(ROOT / 'tools'))

import gfxdata                                    # noqa: E402
from z80asm import assemble                       # noqa: E402
from build import tap_basic, tap_code, basic_line  # noqa: E402

# ---------------------------------------------------------------- mapa (32x21)
MAP_ROWS = [
    "##############dd################",
    "#..cc.....#...cc...............#",
    "#..cc.....#...cc...............#",
    "#.........#.....cc..aaaa..cc...#",
    "#.........#.....cc..aaaa..cc...#",
    "#.........d.........aaaa.......#",
    "#.........d....................d",
    "#.........#.....cc..aaaa..cc...#",
    "#.........#.....cc..aaaa..cc...#",
    "#.........#.........aaaa.......d",
    "#.....cc..#....................#",
    "#.........#....................#",
    "#.........#...cc...............#",
    "#.........#...cc...........cc..#",
    "#.........#................cc..#",
    "#.........#.........cc.........#",
    "#.........#.........cc.........#",
    "#.........#.cc.................#",
    "#.........#....................#",
    "##############dd################",
    "################################",
]
MW, MH = 32, 21
CH2T = {'.': 0, '#': 1, 'c': 2, 'a': 3, 'd': 4}
SOLID = [0, 1, 1, 0, 0]
PX, PY = 21.5, 10.5
FOV = 1.0
PROJ = 128                      # px que ocupa una pared de 1 celda a distancia 1 (FOV 90 grados)
NDIR = 128
NSPOT = 64

TILES = [[CH2T[c] for c in row] for row in MAP_ROWS]
MAPB = bytes(t for row in TILES for t in row)
assert len(MAPB) == MW * MH


def solid(c, r):
    return c < 0 or r < 0 or c >= MW or r >= MH or SOLID[TILES[r][c]] != 0


def spots():
    """celdas con linea de vision desde el jugador, a 2..10 celdas"""
    out = []
    for r in range(1, MH - 1):
        for c in range(1, MW - 1):
            if solid(c, r):
                continue
            d = math.hypot(c + 0.5 - PX, r + 0.5 - PY)
            if d < 2.0 or d > 10:
                continue
            ok = True
            n = int(d * 8)
            for i in range(1, n):
                t = i / n
                if solid(int(PX + (c + 0.5 - PX) * t), int(PY + (r + 0.5 - PY) * t)):
                    ok = False
                    break
            if ok:
                out.append((c, r))
    # reparto uniforme hasta NSPOT exacto
    if not out:
        return out
    if len(out) >= NSPOT:
        step = len(out) / NSPOT
        out = [out[int(i * step)] for i in range(NSPOT)]
    else:
        while len(out) < NSPOT:
            out = out + out
        out = out[:NSPOT]
    return out


SPOTS = spots()

# ---------------------------------------------------------------- tabla de alturas
# indice i = distancia en 1/32 de celda -> altura en px de una pared de 1 celda
HTAB = [0] * 512
for i in range(1, 512):
    HTAB[i] = min(65535, round(PROJ * 32 / i))

# ---------------------------------------------------------------- direcciones
DIRX, DIRY, PLX, PLY = [], [], [], []
for i in range(NDIR):
    a = 2 * math.pi * i / NDIR
    ca, sa = math.cos(a), math.sin(a)
    DIRX.append(round(ca * 256) & 0xFFFF)
    DIRY.append(round(sa * 256) & 0xFFFF)
    PLX.append(round(-sa * FOV * 256) & 0xFFFF)
    PLY.append(round(ca * FOV * 256) & 0xFFFF)

# ---------------------------------------------------------------- sprites (silueta, 16 px = 2 bytes/fila)
COP = [
    ".....#########..",
    "....###########.",
    "....###########.",
    "....##.....##...",
    "....##.....##...",
    ".....#######....",
    "......#####.....",
    ".......###......",
    "....#########...",
    "...###########..",
    "..#############.",
    "..#############.",
    "..###.#####.###.",
    "..##...###...##.",
    "..##...###...##.",
    ".......###......",
    "......#####.....",
    ".....###.###....",
    ".....###.###....",
    ".....###.###....",
    "....####.####...",
    "....###...###...",
    "....###...###...",
    "...####...####..",
]
STAR = [
    ".......###......",
    "......#####.....",
    "......#####.....",
    ".....#######....",
    "###############.",
    ".#############..",
    "..###########...",
    "...#########....",
    "...#########....",
    "..###########...",
    "..#####.#####...",
    ".#####...#####..",
    ".####.....####..",
    ".###.......###..",
    "..#.........#...",
    "................",
]


def mask(rows, w=16):
    """bytes: bit a 1 = pixel del objeto (se dibuja con ink blanco); 0 = fondo"""
    out = bytearray()
    for r in rows:
        v = 0
        for x in range(w):
            if r[x] != '.':
                v |= 1 << (15 - x)
        out += bytes([v >> 8, v & 255])
    return bytes(out)


SPRCOP = mask(COP)
SPRSTAR = mask(STAR)

# ---------------------------------------------------------------- layout de datos (0xC000, alineado a 256)
def pad_to(buf, n):
    while len(buf) % n:
        buf.append(0)
    return buf


FONT = gfxdata.font()
data = bytearray()
offs = {}
cur = 0xC000


def put(name, blob, align=1):
    global data, cur
    pad_to(data, align)
    offs[name] = cur + len(data)
    data += blob


put('FONT', FONT)                       # 512
put('MAP', MAPB, 256)                   # 672, alineado a 256
put('SPOTS', bytes(v for xy in SPOTS for v in xy))
put('HTAB', b''.join(v.to_bytes(2, 'little') for v in HTAB))
put('DIRX', b''.join(v.to_bytes(2, 'little') for v in DIRX))
put('DIRY', b''.join(v.to_bytes(2, 'little') for v in DIRY))
put('PLX', b''.join(v.to_bytes(2, 'little') for v in PLX))
put('PLY', b''.join(v.to_bytes(2, 'little') for v in PLY))
put('SPRCOP', SPRCOP)
put('SPRSTAR', SPRSTAR)
offs['NSPOTS'] = len(SPOTS)
offs['MAPH'] = (offs['MAP'] >> 8) & 255
offs['FONTH'] = (offs['FONT'] >> 8) & 255


def main():
    build = ROOT / 'build'
    build.mkdir(exist_ok=True)
    eqs = ''.join(f'{k}: equ 0x{v:04X}\n' for k, v in offs.items())
    src = eqs + (ROOT / 'src' / 'fp.asm').read_text() + '\n' + (ROOT / 'src' / 'fp2.asm').read_text()
    (build / 'fp_all.asm').write_text(src)
    segs, sym = assemble(src, {'fpdata.bin': bytes(data)})
    code = data_seg = None
    for o, b in segs:
        if o == 0x8000:
            code = b
        elif o == 0xC000:
            data_seg = b
    if code is None or data_seg is None:
        raise SystemExit('faltan segmentos 0x8000 / 0xC000: %s' % [(hex(o), len(b)) for o, b in segs])
    print(f'codigo: {len(code)} bytes (0x8000..0x{0x8000 + len(code):04X})  libre hasta 0xC000: {0xC000 - 0x8000 - len(code)}')
    print(f'datos:  {len(data_seg)} bytes (0xC000..0x{0xC000 + len(data_seg):04X})  spots: {len(SPOTS)}')
    if 0x8000 + len(code) > 0xC000:
        raise SystemExit('el codigo no cabe antes de 0xC000')
    img = bytearray(0xC000 - 0x8000 + len(data_seg))
    img[0:len(code)] = code
    img[0xC000 - 0x8000:0xC000 - 0x8000 + len(data_seg)] = data_seg
    (build / 'dustfp.bin').write_bytes(img)
    prog = basic_line(10, '{BORDER} 0: {PAPER} 0: {INK} 7: {CLEAR} 32767')
    prog += basic_line(20, '{PRINT} "DUST 128 FP"')
    prog += basic_line(30, '{LOAD} "" {CODE}')
    prog += basic_line(40, '{RANDOMIZE} {USR} 32768')
    tap = tap_basic('dust128fp', prog) + tap_code('dustfpcod', 0x8000, bytes(img))
    (build / 'dustfp.tap').write_bytes(tap)
    print(f'bin: {len(img)}  tap: {len(tap)}')
    (build / 'fpsym.json').write_text(json.dumps(sym))
    web = ROOT / 'docs'
    if web.is_dir():
        (web / 'fpimg.js').write_text('window.FPIMG="' + base64.b64encode(bytes(img)).decode() + '";\n'
                                      + 'window.FPSYM=' + json.dumps(sym) + ';\n')
        print('docs/fpimg.js escrito')
        # copia web del emulador (sin dependencias de Node), generada para no divergir
        z = (ROOT / 'tools' / 'z80.mjs').read_text()
        i0 = z.index('const T0=')
        i1 = z.index('// el titulo espera una tecla')
        (web / 'z80.mjs').write_text('// Z80 + memoria 128K (copia generada desde tools/z80.mjs sin Node)\n' + z[i0:i1].rstrip() + '\n')
        print('docs/z80.mjs escrito')


if __name__ == '__main__':
    main()
