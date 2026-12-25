"""Datos gráficos de DUST 128: fuente, tiles, mapa, sprites y tablas.

Todo el bitmap del juego vive en el segmento de datos (0xC000). Este módulo
calcula el layout y devuelve los bytes; el build inyecta las equ's de direcciones.
"""
import math

COLS, ROWS = 32, 21            # zona de juego en celdas de 8x8 (filas 0..20; 21..23 HUD)
MAPW, MAPH = 32, 21

# ---------------------------------------------------------------- mapa
# '#' muro  '.' suelo  'C' caja  'A' zona bomba  'D' puerta/entrada  'P' inicio jugador
MAP_ROWS = [
    "##############DD################",
    "#..CC.....#...CC...............#",
    "#..CC.....#...CC...............#",
    "#.........#.....CC..AAAA..CC...#",
    "#.........#.....CC..AAAA..CC...#",
    "#.........D.........AAAA.......#",
    "#.........D....................D",
    "#.........#.....CC..AAAA..CC...#",
    "#.........#.....CC..AAAA..CC...#",
    "#.........#.........AAAA.......D",
    "#.....CC..#....................#",
    "#.........#....................#",
    "#.........#...CC...............#",
    "#.........#...CC...........CC..#",
    "#.........#................CC..#",
    "#.........#.........CC.........#",
    "#.P.......#.........CC.........#",
    "#.........#.CC.................#",
    "#.........#....................#",
    "##############DD################",
    "################################",
]
CH2TILE = {'.': 0, '#': 1, 'C': 2, 'A': 3, 'D': 4, 'P': 0}

# ---------------------------------------------------------------- tiles
TILE_N = 5
TILE_BMP = [
    # 0 suelo: arena con motas
    [0x00, 0x08, 0x00, 0x00, 0x02, 0x00, 0x00, 0x40],
    # 1 muro: ladrillo
    [0xFF, 0x80, 0x9C, 0x80, 0xFF, 0x38, 0x28, 0x38],
    # 2 caja: madera con aspas
    [0xFF, 0x81, 0xA5, 0x99, 0x99, 0xA5, 0x81, 0xFF],
    # 3 zona A: letra A
    [0x3C, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x66, 0x00],
    # 4 puerta: suelo con umbral
    [0x00, 0x00, 0xAA, 0x00, 0x00, 0x55, 0x00, 0x00],
]
TILE_ATTR = [0x30, 0x02, 0x06, 0x32, 0x30]
SOLID = [0, 1, 1, 0, 0]

# ---------------------------------------------------------------- fuente 5x7
GLYPHS = {
    ' ': "..... ..... ..... ..... ..... ..... .....",
    'A': ".###. #...# #...# ##### #...# #...# #...#",
    'B': "####. #...# #...# ####. #...# #...# ####.",
    'C': ".###. #...# #.... #.... #.... #...# .###.",
    'D': "####. #...# #...# #...# #...# #...# ####.",
    'E': "##### #.... #.... ####. #.... #.... #####",
    'F': "##### #.... #.... ####. #.... #.... #....",
    'G': ".###. #...# #.... #.### #...# #...# .###.",
    'H': "#...# #...# #...# ##### #...# #...# #...#",
    'I': ".###. ..#.. ..#.. ..#.. ..#.. ..#.. .###.",
    'J': "..### ...#. ...#. ...#. ...#. #..#. .##..",
    'K': "#...# #..#. #.#.. ##... #.#.. #..#. #...#",
    'L': "#.... #.... #.... #.... #.... #.... #####",
    'M': "#...# ##.## #.#.# #.#.# #...# #...# #...#",
    'N': "#...# ##..# #.#.# #..## #...# #...# #...#",
    'O': ".###. #...# #...# #...# #...# #...# .###.",
    'P': "####. #...# #...# ####. #.... #.... #....",
    'Q': ".###. #...# #...# #...# #.#.# #..#. .##.#",
    'R': "####. #...# #...# ####. #.#.. #..#. #...#",
    'S': ".#### #.... #.... .###. ....# ....# ####.",
    'T': "##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..",
    'U': "#...# #...# #...# #...# #...# #...# .###.",
    'V': "#...# #...# #...# #...# #...# .#.#. ..#..",
    'W': "#...# #...# #...# #.#.# #.#.# ##.## #...#",
    'X': "#...# #...# .#.#. ..#.. .#.#. #...# #...#",
    'Y': "#...# #...# .#.#. ..#.. ..#.. ..#.. ..#..",
    'Z': "##### ....# ...#. ..#.. .#... #.... #####",
    '0': ".###. #...# #..## #.#.# ##..# #...# .###.",
    '1': "..#.. .##.. ..#.. ..#.. ..#.. ..#.. .###.",
    '2': ".###. #...# ....# ...#. ..#.. .#... #####",
    '3': "####. ....# ....# .###. ....# ....# ####.",
    '4': "...#. ..##. .#.#. #..#. ##### ...#. ...#.",
    '5': "##### #.... ####. ....# ....# #...# .###.",
    '6': ".###. #.... #.... ####. #...# #...# .###.",
    '7': "##### ....# ...#. ..#.. .#... .#... .#...",
    '8': ".###. #...# #...# .###. #...# #...# .###.",
    '9': ".###. #...# #...# .#### ....# ....# .###.",
    ':': "..... ..#.. ..#.. ..... ..#.. ..#.. .....",
    '-': "..... ..... ..... ##### ..... ..... .....",
    '.': "..... ..... ..... ..... ..... ..##. ..##.",
    '!': "..#.. ..#.. ..#.. ..#.. ..#.. ..... ..#..",
    '/': "....# ...#. ...#. ..#.. .#... .#... #....",
    '+': "..... ..#.. ..#.. ##### ..#.. ..#.. .....",
    '[': ".###. .#... .#... .#... .#... .#... .###.",
    ']': ".###. ...#. ...#. ...#. ...#. ...#. .###.",
    '>': "#.... .#... ..#.. ...#. ..#.. .#... #....",
    '<': "....# ...#. ..#.. .#... ..#.. ...#. ....#",
    '*': "..... #.#.# .###. ##### .###. #.#.# .....",
    '(': "...#. ..#.. .#... .#... .#... ..#.. ...#.",
    ')': ".#... ..#.. ...#. ...#. ...#. ..#.. .#...",
}


def font():
    out = bytearray()
    for code in range(32, 96):          # 64 glifos: ASCII 32..95
        ch = chr(code)
        g = GLYPHS.get(ch)
        rows = g.split() if g else ["....."] * 7
        for r in rows:
            b = 0
            for i, c in enumerate(r):
                if c == '#':
                    b |= 0x80 >> i
            out.append(b)
        out.append(0)
    return bytes(out)


# ---------------------------------------------------------------- sprites 16x16
N = 4


def _cover(test):
    rows = []
    for y in range(16):
        v = 0
        for x in range(16):
            c = sum(test(x + (i + .5) / N - .5, y + (j + .5) / N - .5)
                    for i in range(N) for j in range(N))
            if c >= N * N * 0.46:
                v |= 1 << (15 - x)
        rows.append(v)
    return rows


def _soldier(angle_deg):
    """Silueta cenital: tronco, cabeza adelantada, fusil y brazos."""
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)

    def loc(x, y):
        fx, fy = x - 7.5, y - 7.5
        return fx * ca + fy * sa, -fx * sa + fy * ca     # (alante, cruce)

    def seg(al, ac, p1, p2, r):
        ax, ay = p1
        bx, by = p2
        dx, dy = bx - ax, by - ay
        L = dx * dx + dy * dy
        t = max(0, min(1, ((al - ax) * dx + (ac - ay) * dy) / L)) if L else 0
        return math.hypot(al - ax - t * dx, ac - ay - t * dy) <= r

    def shape(x, y):
        al, ac = loc(x, y)
        if (al / 4.3) ** 2 + (ac / 5.5) ** 2 <= 1:
            return True
        if math.hypot(al - 0.9, ac) <= 2.7:
            return True
        if seg(al, ac, (1.5, 1.6), (8.6, 1.2), 0.95):     # fusil
            return True
        if seg(al, ac, (0.6, -3.6), (5.4, 1.0), 0.95):    # brazo izq
            return True
        if seg(al, ac, (0.6, 3.6), (5.0, 1.6), 0.95):     # brazo der
            return True
        return False

    rows = _cover(shape)
    # cortes: anillo alrededor de la cabeza
    for y in range(16):
        for x in range(16):
            al, ac = loc(x, y)
            d = math.hypot(al - 0.9, ac)
            if 2.35 <= d <= 2.95:
                rows[y] &= ~(1 << (15 - x))
    return rows


def sprites():
    """16 sprites: 8 direcciones (0,2,...,14) del jugador y 8 del policia."""
    out = bytearray()
    for _kind in range(2):
        for k in range(16):
            rows = _soldier(k * 22.5)
            for v in rows:
                out.append(v >> 8)
                out.append(v & 255)
    return bytes(out)


# ---------------------------------------------------------------- tablas
def dxdy():
    dx = bytearray()
    dy = bytearray()
    for k in range(16):
        a = math.radians(k * 22.5)
        dx.append(round(16 * math.cos(a)) & 255)
        dy.append(round(16 * math.sin(a)) & 255)
    return bytes(dx), bytes(dy)


def rowaddr():
    out = bytearray()
    for y in range(192):
        a = 0x4000 | ((y & 0xC0) << 5) | ((y & 7) << 8) | ((y & 0x38) << 2)
        out.append(a & 255)
        out.append(a >> 8)
    return bytes(out)


def mapbytes():
    out = bytearray()
    for r, row in enumerate(MAP_ROWS):
        assert len(row) == 32, (r, len(row), row)
        for c in row:
            out.append(CH2TILE[c])
    return bytes(out)


def spawns():
    """Celdas de entrada de los policias: centro en pixeles."""
    return [(16, 2), (14, 18), (30, 9)]     # arriba, abajo, derecha


def pspawn():
    for r, row in enumerate(MAP_ROWS):
        c = row.find('P')
        if c >= 0:
            return (c, r)


def build():
    """Devuelve (bytes, equates dict, offsets dict)."""
    b = bytearray()
    eq = {}
    off = {}

    def put(name, data, align=1):
        while len(b) % align:
            b.append(0)
        off[name] = len(b)
        eq[name] = 0xC000 + len(b)
        b.extend(data)

    put('MAP', mapbytes())
    tiles = bytearray()
    for t in TILE_BMP:
        assert len(t) == 8
        tiles.extend(t)
    put('TILES', bytes(tiles))
    put('TILEATTR', bytes(TILE_ATTR))
    put('SOLID', bytes(SOLID))
    put('FONT', font())
    put('SPRT', sprites())
    put('ROWADDR', rowaddr(), 2)
    dx, dy = dxdy()
    put('DX16', dx)
    put('DY16', dy)
    sp = spawns()
    put('SPAWNS', bytes([v for cell in sp for v in (cell[0] * 8 + 4, cell[1] * 8 + 4)]))
    pc, pr = pspawn()
    put('PSPAWN', bytes([pc * 8 + 4, pr * 8 + 4]))
    return bytes(b), eq, off


if __name__ == '__main__':
    data, eq, off = build()
    print('data', len(data), 'bytes')
    for k, v in eq.items():
        print(f'{k:10s} 0x{v:04X}')
