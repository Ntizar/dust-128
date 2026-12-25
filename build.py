#!/usr/bin/env python3
"""build.py — ensambla DUST 128 y produce bin + tap"""
import pathlib
import sys
from pathlib import Path

ROOT = pathlib.Path(__file__).parent
sys.path.insert(0, str(ROOT / 'tools'))

import gfxdata
from z80asm import assemble

CONSTS = {'SCRATT': 0x5800}

PARTS = ['p1_core.asm', 'p2_render.asm', 'p2b_hud.asm', 'p3_play.asm',
         'p3b_gren.asm', 'p3c_draw.asm', 'p4_ai.asm', 'p4b_ai.asm',
         'p4c_flow.asm', 'p0_data.asm']


def tap_block(flag, body):
    b = bytearray()
    blk = bytearray([flag]) + bytes(body)
    ck = 0
    for x in blk:
        ck ^= x
    blk.append(ck)
    b += bytes([len(blk) & 255, (len(blk) >> 8) & 255]) + blk
    return bytes(b)


def tap_basic(name, program, autostart=10):
    hdr = bytearray([0])
    hdr += name.ljust(10)[:10].encode()
    hdr += bytes([len(program) & 255, (len(program) >> 8) & 255])
    hdr += bytes([autostart & 255, autostart >> 8])
    hdr += bytes([len(program) & 255, (len(program) >> 8) & 255])
    return tap_block(0, hdr) + tap_block(0xFF, program)


def tap_code(name, start, data):
    hdr = bytearray([3])
    hdr += name.ljust(10)[:10].encode()
    hdr += bytes([len(data) & 255, (len(data) >> 8) & 255])
    hdr += bytes([start & 255, start >> 8])
    hdr += bytes([0x00, 0x80])
    return tap_block(0, hdr) + tap_block(0xFF, data)


def basic_line(num, text):
    """text usa tokens con {CLEAR} etc."""
    toks = {'CLEAR': 0xFD, 'LOAD': 0xEF, 'CODE': 0xAF, 'RANDOMIZE': 0xF9,
            'USR': 0xC0, 'BORDER': 0xE7, 'PAPER': 0xDA, 'INK': 0xD9, 'PRINT': 0xF5}
    out = bytearray()
    i = 0
    while i < len(text):
        if text[i] == '{':
            j = text.index('}', i)
            out.append(toks[text[i + 1:j]])
            i = j + 1
        else:
            out.append(ord(text[i]))
            i += 1
    body = bytes([num >> 8, num & 255, (len(out) + 1) & 255, (len(out) + 1) >> 8]) + out + b'\r'
    return body


def main():
    data, eq, off = gfxdata.build()
    build = ROOT / 'build'
    build.mkdir(exist_ok=True)
    (build / 'data.bin').write_bytes(data)
    print(f'data: {len(data)} bytes')

    eqs = ''.join(f'{k}: equ 0x{v:04X}\n' for k, v in {**eq, **CONSTS}.items())
    src = eqs + '\n'.join((ROOT / 'src' / p).read_text() for p in PARTS)
    (build / 'dust_all.asm').write_text(src)

    segs, sym = assemble(src, {'data.bin': data})
    print('segmentos:', [(hex(o), len(b)) for o, b in segs])
    code = None
    dseg = None
    for o, b in segs:
        if o == 0x8000:
            code = b
        elif o == 0xC000:
            dseg = b
    if code is None or dseg is None:
        raise SystemExit('faltan segmentos 0x8000 / 0xC000')
    print(f'code: {len(code)} bytes (0x8000..0x{0x8000 + len(code):04X})  libre hasta 0xC000: {0xC000 - 0x8000 - len(code)}')
    if 0x8000 + len(code) > 0xC000:
        raise SystemExit('codigo no cabe antes de 0xC000')
    if len(dseg) < len(data):
        raise SystemExit('datos no contienen data.bin')
    print(f'datos: {len(dseg)} bytes (0xC000..0x{0xC000 + len(dseg):04X})  libre hasta 0xF800: {0xF800 - (0xC000 + len(dseg))}')
    if 0xC000 + len(dseg) > 0xF800:
        raise SystemExit('datos no caben antes de la pila (0xF800)')

    img = bytearray(0xC000 - 0x8000 + len(dseg))
    img[0:len(code)] = code
    img[0xC000 - 0x8000:0xC000 - 0x8000 + len(dseg)] = dseg
    (build / 'dust128.bin').write_bytes(img)

    prog = basic_line(10, '{BORDER} 0: {PAPER} 0: {INK} 7: {CLEAR} 32767')
    prog += basic_line(20, '{PRINT} "DUST 128"')
    prog += basic_line(30, '{LOAD} "" {CODE}')
    prog += basic_line(40, '{RANDOMIZE} {USR} 32768')
    tap = tap_basic('dust128', prog) + tap_code('dustcode', 0x8000, bytes(img))
    (build / 'dust128.tap').write_bytes(tap)
    print(f'bin: {len(img)}  tap: {len(tap)}')
    import json
    (build / 'sym.json').write_text(json.dumps({k: v for k, v in sym.items()}))
    # copia para la web (GitHub Pages): imagen en base64 y direcciones que usa la pagina
    import base64
    web = Path(__file__).resolve().parent / 'docs'
    if web.is_dir():
        (web / 'img.js').write_text('window.IMG="' + base64.b64encode(bytes(img)).decode() + '";\n')
        clave = ['px', 'py', 'pdir', 'aim_ext', 'gstate', 'fase', 'kills', 'php', 'pweap', 'pak',
                 'MAP', 'SOLID', 'EBOT', 'bombcell', 'btime', 'nivel', 'score', 'pdead', 'pplant',
                 'parm', 'phelm', 'phumo', 'pflash', 'pfrag', 'pblind', 'flashT', 'wait_frame', 'pdeag',
                 'erase_player', 'erase_bots', 'erase_fx', 'draw_bots', 'draw_player', 'draw_fx',
                 'drawhud', 'smk_all', 'attr_flash', 'attr_restore']
        (web / 'sym.js').write_text('window.SYM=' + json.dumps({k: sym[k] for k in clave}) + ';\n')
        print('web: docs/img.js y docs/sym.js actualizados')
    (build / 'syms.txt').write_text('\n'.join(f'{k} = {v}' for k, v in sorted(sym.items(), key=lambda kv: kv[1])))


if __name__ == '__main__':
    main()
