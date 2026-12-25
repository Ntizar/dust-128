"""Prevista de pantallas del Spectrum fuera del emulador (PIL) para elegir arte."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gfxdata
from PIL import Image

PAL = [(0, 0, 0), (0, 0, 205), (205, 0, 0), (205, 0, 205), (0, 205, 0),
       (0, 205, 205), (205, 205, 0), (205, 205, 205)]
BRIGHT = [(0, 0, 0), (0, 0, 255), (255, 0, 0), (255, 0, 255), (0, 255, 0),
          (0, 255, 255), (255, 255, 0), (255, 255, 255)]


class Screen:
    def __init__(self):
        self.bmp = bytearray(6144)
        self.att = bytearray([0x38] * 768)

    def put_cell(self, col, row, rows8, attr):
        for i, v in enumerate(rows8):
            self.bmp[((row & 0x18) << 8) | (i << 8) | ((row & 7) << 5) | col] = v
        self.att[row * 32 + col] = attr

    def put_sprite(self, sp, cx, cy, attr):
        # sp: lista de 16 enteros de 16 bits
        x0, y0 = cx - 8, cy - 8
        c0, r0 = x0 >> 3, y0 >> 3
        for i, v in enumerate(sp):
            y = y0 + i
            a = 0x4000 | ((y & 0xC0) << 5) | ((y & 7) << 8) | ((y & 0x38) << 2)
            a = (a - 0x4000) + c0
            self.bmp[a] |= (v >> 8) & 255
            self.bmp[a + 1] |= v & 255
        r1 = (y0 + 15) >> 3
        for r in range(r0, r1 + 1):
            for c in (c0, c0 + 1):
                if 0 <= r < 24 and 0 <= c < 32:
                    self.att[r * 32 + c] = attr

    def put_text(self, s, col, row, attr):
        f = gfxdata.font()
        for ch in s:
            o = (ord(ch) - 32) * 8
            self.put_cell(col, row, f[o:o + 8], attr)
            col += 1

    def image(self, k=3):
        im = Image.new('RGB', (256, 192))
        px = im.load()
        for y in range(192):
            for x in range(256):
                a = self.att[(y >> 3) * 32 + (x >> 3)]
                b = self.bmp[((y & 0xC0) << 5) | ((y & 7) << 8) | ((y & 0x38) << 2) | (x >> 3)]
                bit = (b >> (7 - (x & 7))) & 1
                ink = a & 7
                pap = (a >> 3) & 7
                c = ink if bit else pap
                px[x, y] = (BRIGHT if a & 0x40 else PAL)[c]
        return im.resize((256 * k, 192 * k), Image.NEAREST)


def main(out):
    tiles = gfxdata.TILE_BMP
    S = Screen()
    for r, row in enumerate(gfxdata.MAP_ROWS):
        for c, ch in enumerate(row):
            t = gfxdata.CH2TILE[ch]
            S.put_cell(c, r, tiles[t], gfxdata.TILE_ATTR[t])
    # HUD
    for r in (21, 22, 23):
        for c in range(32):
            S.put_cell(c, r, [0] * 8, 0x07)
    S.put_text("VIDA:100 ESC:100 CASCO:SI", 0, 21, 0x47)
    S.put_text("AK:30 DGL:07 H:2 F:2 R:2 [AK]", 0, 22, 0x47)
    S.put_text("BOMBA:00:40 R:03 NV:04 P:1250", 0, 23, 0x47)
    # sprites
    sp = gfxdata.sprites()
    def spr(kind, k):
        o = (kind * 8 + k) * 64
        return [sp[o + i * 2] << 8 | sp[o + i * 2 + 1] for i in range(16)]
    px, py = gfxdata.pspawn()
    S.put_sprite(spr(0, 0), px * 8 + 4, py * 8 + 4, 0x47)      # jugador mirando este
    S.put_sprite(spr(1, 1), 15 * 8 + 4, 3 * 8 + 4, 0x45)
    S.put_sprite(spr(1, 2), 20 * 8, 6 * 8, 0x45)
    S.put_sprite(spr(1, 3), 26 * 8 + 4, 10 * 8 + 4, 0x45)
    S.put_sprite(spr(1, 0), 30 * 8, 14 * 8, 0x45)
    im = S.image(3)
    im.save(out)
    # hoja de sprites ampliada
    sheet = Image.new('RGB', (16 * 24 * 2, 24 * 16 * 2), (30, 30, 30))
    for i in range(16):
        for y in range(16):
            v = sp[i * 64 + y * 2] << 8 | sp[i * 64 + y * 2 + 1]
            for x in range(16):
                if (v >> (15 - x)) & 1:
                    for a in range(2):
                        for b in range(2):
                            sheet.putpixel((i * 32 + x * 2 + a, y * 2 + b), (255, 255, 0) if i < 8 else (0, 255, 255))
    sheet.save(out.replace('.png', '_sprites.png'))
    print('ok', out)


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else '../build/preview.png')
