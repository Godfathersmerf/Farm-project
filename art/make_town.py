"""Town-square art for the farm demo, in the style of demo/art/make_art.py and
make_villagers.py: hard 16x16 pixels, top-down 3/4 view, warm palette, dark outlines.
Run: python3 make_town.py <out_dir> [tileset.png for the contact-sheet grass]"""
from PIL import Image
import os, sys, random
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
H = lambda s: tuple(int(s[i:i+2], 16) for i in (1, 3, 5)) + (255,)
def sh(c, f):  # shade a colour by factor f
    return tuple(max(0, min(255, int(v*f))) for v in c[:3]) + (255,)
CLEAR = (0, 0, 0, 0)
OL = H('#3a2a22')      # shared dark outline (warm near-black)

class Cv:
    def __init__(s, w, h, bg=CLEAR):
        s.im = Image.new('RGBA', (w, h), bg); s.p = s.im.load(); s.w, s.h = w, h
    def px(s, x, y, c):
        if 0 <= x < s.w and 0 <= y < s.h: s.p[x, y] = c
    def get(s, x, y): return s.p[x, y] if 0 <= x < s.w and 0 <= y < s.h else CLEAR
    def rect(s, x0, y0, x1, y1, c):
        for y in range(y0, y1+1):
            for x in range(x0, x1+1): s.px(x, y, c)
    def box(s, x0, y0, x1, y1, fill, edge=OL, round_=False):
        s.rect(x0, y0, x1, y1, edge); s.rect(x0+1, y0+1, x1-1, y1-1, fill)
        if round_:
            for q in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)): s.px(*q, CLEAR)
    def hl(s, x0, x1, y, c): s.rect(x0, y, x1, y, c)
    def vl(s, x, y0, y1, c): s.rect(x, y0, x, y1, c)
    def ell(s, cx, cy, rx, ry, c):
        for y in range(int(cy-ry)-1, int(cy+ry)+2):
            for x in range(int(cx-rx)-1, int(cx+rx)+2):
                if ((x+.5-cx)/rx)**2 + ((y+.5-cy)/ry)**2 <= 1: s.px(x, y, c)
    def outline(s, c=OL, open_=()):
        """Darken every opaque pixel that touches transparency (or the canvas edge,
        unless that side is listed in open_: 'l','r','t','b')."""
        edge = []
        for y in range(s.h):
            for x in range(s.w):
                if s.p[x, y][3] == 0: continue
                for dx, dy, side in ((1, 0, 'r'), (-1, 0, 'l'), (0, 1, 'b'), (0, -1, 't')):
                    nx, ny = x+dx, y+dy
                    if not (0 <= nx < s.w and 0 <= ny < s.h):
                        if side in open_: continue
                        edge.append((x, y)); break
                    if s.p[nx, ny][3] == 0: edge.append((x, y)); break
        for q in edge: s.p[q] = c
    def save(s, name): s.im.save(f'{OUT}/{name}')

# ---------------------------------------------------------------- palette
W = dict(  # woods
    w=H('#c9965c'), W=H('#a8784e'), d=H('#8a5c34'), D=H('#6b4428'),
    lw=H('#e0bf8a'), lW=H('#c9a06c'))
S = dict(  # stones
    s1=H('#b7a58c'), s2=H('#a8957c'), s3=H('#c2b199'), s4=H('#9d8a72'), mo=H('#7d6c5a'),
    g1=H('#a9aeb5'), g2=H('#8a8f96'), g3=H('#c8ccd1'), g4=H('#6a6e75'))
LEAF = dict(t=H('#2f6b2f'), T=H('#3f8a3a'), L=H('#5bab4a'), l=H('#7cc95a'))
FL = [H('#e86f9a'), H('#f2d64b'), H('#ffffff'), H('#e2483a'), H('#9b7fd4'), H('#f08a2c')]
GLASS, GLASS_L, GLASS_D = H('#7fb8d9'), H('#cfe9f5'), H('#5a90b8')

# ---------------------------------------------------------------- ground tiles
def cobble(seed):
    c = Cv(16, 16, S['mo']); fixed = random.Random(42); r = random.Random(seed)
    stones = [S['s1'], S['s2'], S['s3'], S['s4']]
    for y0, hh in ((0, 5), (5, 5), (10, 6)):
        a = fixed.randrange(11, 15); b = fixed.randrange(1, 4)        # straddling stone (same in all variants)
        segs = [(a, b + 16, fixed.choice(stones))]
        lo, hi = b + 2, a - 2                                          # free interior, varies per variant
        x = lo
        while x <= hi:
            wdt = r.choice((3, 4, 5, 6))
            if hi - (x + wdt) < 2: wdt = hi - x + 1
            segs.append((x, x + wdt - 1, r.choice(stones))); x += wdt + 1
        for x0, x1, col in segs:
            for xx in range(x0, x1 + 1):
                for yy in range(y0, y0 + hh - 1):
                    v = col
                    if yy == y0: v = sh(col, 1.08)
                    if yy == y0 + hh - 2: v = sh(col, 0.88)
                    c.px(xx % 16, yy, v)
            for xx in (x0, x1):  # rounded corners
                c.px(xx % 16, y0, sh(S['mo'], 1.1)); c.px(xx % 16, y0 + hh - 2, sh(S['mo'], 1.1))
            if x1 - x0 >= 3 and r.random() < .5: c.px((x0 + 2) % 16, y0 + 1, sh(col, 1.12))
    return c.im

def plaza(seed):
    c = Cv(16, 16, H('#a89a80')); r = random.Random(seed)
    tints = [H('#dccfb4'), H('#d3c5a9'), H('#e3d7be'), H('#cfc0a3')]
    for (y0, joints) in ((0, (7, 15)), (8, (3, 11))):
        starts = [(j + 1) % 16 for j in joints]
        for st in starts:
            col = r.choice(tints)
            for i in range(7):
                for yy in range(y0, y0 + 7):
                    v = col
                    if yy == y0 or i == 0: v = sh(col, 1.05)
                    if yy == y0 + 6 or i == 6: v = sh(col, 0.94)
                    c.px((st + i) % 16, yy, v)
            if r.random() < .6:  # a speck / worn spot
                c.px((st + r.randrange(2, 5)) % 16, y0 + r.randrange(2, 5), sh(col, 0.9))
    return c.im

def plaza_b(seed):
    im = plaza(seed); c = Cv(16, 16); c.im = im; c.p = im.load()
    for x, y in ((9, 2), (10, 3), (10, 4), (11, 5)): c.px(x, y, H('#a89a80'))   # hairline crack
    for x, y in ((3, 7), (4, 7), (12, 15)): c.px(x, y, H('#7a9a5a'))           # moss in the joints
    return im

def boardwalk():
    c = Cv(16, 16); r = random.Random(5)
    base = [W['w'], H('#c08d55'), W['w'], H('#bb8850')]
    for k, y0 in enumerate((0, 4, 8, 12)):
        col = base[k]
        for x in range(16):
            c.px(x, y0, sh(col, 1.1)); c.px(x, y0 + 1, col); c.px(x, y0 + 2, sh(col, 0.9)); c.px(x, y0 + 3, W['D'])
        for x in range(16):
            if r.random() < .25: c.px(x, y0 + 1, sh(col, 0.92))   # grain
        j = (10, 4, 13, 7)[k]
        for yy in range(y0, y0 + 3): c.px(j, yy, W['D'])
        c.px(j - 1, y0 + 1, W['d']); c.px(j + 1, y0 + 1, W['d'])   # nails
    return c.im

def water():
    c = Cv(16, 16, H('#3f7fc2')); r = random.Random(9)
    for _ in range(18): c.px(r.randrange(16), r.randrange(16), H('#3a74b3'))
    for _ in range(10): c.px(r.randrange(16), r.randrange(16), H('#4b8dd0'))
    for x, y, n in ((2, 3, 3), (9, 6, 4), (4, 11, 3), (11, 13, 3)):
        for i in range(n): c.px(x + i, y, H('#a9d8f5'))
        c.px(x + 1, y + 1, H('#6aa6e0'))
    return c.im

def soil():
    c = Cv(16, 16, H('#5a3d28')); r = random.Random(13)
    for _ in range(30): c.px(r.randrange(16), r.randrange(16), r.choice((H('#4a3220'), H('#6b4a32'))))
    for x, y in ((3, 5), (10, 3), (12, 11), (5, 12)):
        c.px(x, y, LEAF['L']); c.px(x - 1, y - 1, LEAF['l']); c.px(x + 1, y - 1, LEAF['L']); c.px(x, y + 1, H('#3e2a1c'))
    return c.im

TILES = [cobble(1), cobble(2), cobble(3), plaza(4), plaza_b(5), boardwalk(), water(), soil()]
strip = Image.new('RGBA', (128, 16))
for i, t in enumerate(TILES): strip.paste(t, (16 * i, 0))
strip.save(f'{OUT}/town_tiles.png')

# ---------------------------------------------------------------- building kit
ROOF_TOP, EAVE, WALL_BOT = 6, 35, 63
def roof(c, x0, x1, base, y0=ROOF_TOP, y1=EAVE):
    dark, light = sh(base, .78), sh(base, 1.15)
    for y in range(y0, y1 + 1):
        k, rr = divmod(y - y0, 4)
        for x in range(x0, x1 + 1):
            v = base
            if rr == 0: v = light
            elif rr == 3: v = dark
            elif (x + (k % 2) * 3) % 6 == 0: v = dark
            c.px(x, y, v)
    c.hl(x0, x1, y1, sh(base, .6)); c.hl(x0, x1, y1 - 1, dark)          # eave trim
    c.box(x0 + 2, y0 - 3, x1 - 2, y0 + 1, sh(base, .85))                  # ridge cap
    c.hl(x0 + 3, x1 - 3, y0 - 2, light)
    for q in ((x0, y0), (x1, y0)): c.px(*q, CLEAR)

def wall(c, x0, x1, style, base, y0=EAVE + 1, y1=WALL_BOT):
    r = random.Random(x1)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            v = base
            if style == 'planks':
                if (y - y0) % 4 == 3: v = sh(base, .82)
            elif style == 'brick':
                row = (y - y0) // 3
                if (y - y0) % 3 == 2 or (x + (row % 2) * 3) % 6 == 0: v = sh(base, .78)
            elif style == 'plaster' and r.random() < .04: v = sh(base, .94)
            c.px(x, y, v)
    c.hl(x0, x1, y0, sh(base, .62)); c.hl(x0, x1, y0 + 1, sh(base, .8))   # shadow under the eave
    c.rect(x0, y1 - 2, x1, y1, S['g2'])                                     # stone footing
    c.hl(x0, x1, y1 - 2, S['g1'])
    for x in range(x0 + 2, x1, 5): c.px(x, y1 - 1, S['g4'])

def window(c, x0, y0, x1, y1, trim=H('#f3e8d0'), glass=True):
    c.box(x0, y0, x1, y1, trim)
    c.rect(x0 + 2, y0 + 2, x1 - 2, y1 - 2, GLASS if glass else H('#5a3d28'))
    if glass:
        c.hl(x0 + 2, x1 - 2, y0 + 2, GLASS_D)
        for i in range(3): c.px(x0 + 3 + i, y1 - 3 - i, GLASS_L)
        mx, my = (x0 + x1) // 2, (y0 + y1) // 2
        c.vl(mx, y0 + 2, y1 - 2, trim); c.hl(x0 + 2, x1 - 2, my, trim)
    c.hl(x0 - 1, x1 + 1, y1 + 1, OL); c.hl(x0, x1, y1, sh(trim, .8))      # sill

def door(c, col, colr=H('#8a5c34'), top=45):
    x0, x1 = col * 16 + 3, col * 16 + 12
    c.box(x0, top, x1, WALL_BOT, colr)
    c.px(x0, top, CLEAR if c.get(x0 - 1, top)[3] == 0 else c.get(x0 - 1, top))
    c.px(x0 + 1, top + 1, OL); c.px(x1 - 1, top + 1, OL)
    for x in (x0 + 3, x1 - 3): c.vl(x, top + 2, WALL_BOT - 2, sh(colr, .8))
    c.hl(x0 + 1, x1 - 1, top + 1, sh(colr, 1.15))
    c.px(x1 - 2, top + 10, H('#f2d64b'))                                  # knob
    c.rect(x0 - 1, WALL_BOT, x1 + 1, WALL_BOT, S['g3'])                    # door step
    c.hl(x0 + 1, x1 - 1, WALL_BOT - 1, sh(colr, .7))
    return (col, 3)

def chimney(c, x0, y0=0, y1=14):
    c.box(x0, y0 + 2, x0 + 7, y1, H('#b0553c'))
    for y in range(y0 + 4, y1, 3): c.hl(x0 + 1, x0 + 6, y, H('#8a3f2c'))
    c.box(x0 - 1, y0, x0 + 8, y0 + 2, H('#7a5a4a'))

def flower_box(c, x0, x1, y):
    c.box(x0, y, x1, y + 3, W['d'])
    r = random.Random(x0)
    for x in range(x0 + 1, x1, 2):
        c.px(x, y - 1, LEAF['T']); c.px(x, y - 2, r.choice(FL)); c.px(x + 1, y - 1, LEAF['L'])

DOORS = {}
def finish(c, name, doorcell):
    c.save(name); DOORS[name] = doorcell

# bakery 80x64: cream walls, red-brown roof, big window with loaves, sign with bread, chimney
def bakery():
    c = Cv(80, 64)
    roof(c, 0, 79, H('#a8503a')); chimney(c, 60)
    wall(c, 2, 77, 'plaster', H('#f0dfb8'))
    # big display window over columns 0-1
    window(c, 5, 40, 30, 56, trim=H('#7a4a2e'))
    c.rect(7, 42, 28, 54, H('#f3d9a4'))                                    # warm lit interior
    c.hl(7, 28, 50, W['d']); c.hl(7, 28, 51, W['D'])                         # shelf
    for bx in (8, 14, 20):
        c.rect(bx, 47, bx + 4, 49, H('#c9803a')); c.hl(bx + 1, bx + 3, 46, H('#c9803a'))
        c.hl(bx + 1, bx + 3, 47, H('#e8a85a')); c.px(bx + 2, 48, H('#9a5a28'))
    for bx in (9, 16, 23):                                                  # round loaves bottom shelf
        c.rect(bx, 52, bx + 3, 54, H('#b86e30')); c.hl(bx + 1, bx + 2, 52, H('#e8a85a'))
    c.vl(17, 42, 45, H('#7a4a2e')); c.hl(7, 28, 44, H('#d9b87a'))
    for x in range(5, 31, 4): c.rect(x, 37, x + 1, 39, H('#d9534a'))      # little scalloped awning
    for x in range(7, 31, 4): c.rect(x, 37, x + 1, 39, H('#f7f1e6'))
    c.hl(4, 31, 36, OL)
    d = door(c, 2, H('#9a5a34'))
    window(c, 55, 41, 70, 52)
    # hanging sign with a bread icon on an iron bracket
    c.hl(46, 54, 40, OL); c.px(47, 41, OL); c.px(53, 41, OL)
    c.box(45, 42, 55, 51, H('#e0bf8a'))
    c.rect(47, 45, 53, 48, H('#c9803a')); c.hl(48, 52, 44, H('#c9803a'))
    c.hl(48, 52, 45, H('#e8a85a')); c.px(49, 47, H('#9a5a28')); c.px(51, 47, H('#9a5a28'))
    c.outline(); finish(c, 'bakery.png', d)

def house_a():
    c = Cv(64, 64)
    roof(c, 0, 63, H('#4a7ab8'))
    wall(c, 2, 61, 'planks', H('#e0bf8a'))
    d = door(c, 1, H('#7a4a2e'))
    window(c, 38, 40, 55, 52)
    flower_box(c, 37, 56, 54)
    c.rect(4, 40, 13, 50, H('#e0bf8a')); window(c, 5, 40, 13, 50)
    c.outline(); finish(c, 'house_a.png', d)

def house_b():
    c = Cv(64, 64)
    roof(c, 0, 63, H('#5a9a4a')); chimney(c, 10, 0, 12)
    wall(c, 2, 61, 'brick', H('#b8705a'))
    d = door(c, 2, H('#5a7a9a'))
    window(c, 6, 40, 19, 53); window(c, 48, 40, 59, 53)
    c.outline(); finish(c, 'house_b.png', d)

def post_office():
    c = Cv(80, 64)
    roof(c, 0, 79, H('#3f9a92'))
    wall(c, 2, 77, 'plaster', H('#f4f1ea'))
    d = door(c, 2, H('#2d7570'))
    window(c, 6, 40, 27, 54); window(c, 52, 40, 63, 54)
    # envelope sign on the roof edge above the door
    c.box(32, 24, 47, 34, H('#f7f1e6'))
    for i in range(6): c.px(33 + i, 25 + i, OL); c.px(46 - i, 25 + i, OL)
    c.rect(38, 30, 41, 31, H('#d8434e'))                                    # wax seal
    # red mailbox on a post, in front of the right wall
    c.box(67, 44, 75, 52, H('#d8434e'), round_=False)
    c.px(67, 44, CLEAR); c.px(75, 44, CLEAR); c.hl(68, 74, 44, OL)
    c.hl(68, 74, 45, H('#ef6a6a')); c.hl(69, 73, 48, H('#8a2028'))
    c.vl(71, 53, 62, OL); c.vl(70, 53, 62, H('#4a4a52'))
    c.rect(76, 45, 76, 49, H('#f2d64b'))                                     # little flag
    c.outline(); finish(c, 'post_office.png', d)

def general_store():
    c = Cv(96, 64)
    roof(c, 0, 95, H('#8a6a9a'))
    wall(c, 2, 93, 'planks', H('#c9a06c'))
    # sign board across the eave
    c.box(28, 25, 67, 35, H('#6b4428')); c.box(30, 27, 65, 33, H('#e0bf8a'))
    for x0, x1 in ((33, 40), (43, 52), (55, 62)): c.hl(x0, x1, 30, H('#6b4428'))
    # wide window with shelves of jars, under a striped awning
    window(c, 4, 44, 44, 58, trim=H('#7a4a2e'))
    c.rect(6, 46, 42, 56, H('#f3d9a4'))
    c.hl(6, 42, 51, W['D']); c.hl(6, 42, 56, W['D'])
    jar = [H('#e2483a'), H('#f2d64b'), H('#7cc95a'), H('#f08a2c'), H('#9b7fd4')]
    for i, x in enumerate(range(7, 41, 5)):
        for row, yb in ((0, 50), (1, 55)):
            col = jar[(i + row * 2) % 5]
            c.rect(x, yb - 3, x + 2, yb, col); c.hl(x, x + 2, yb - 4, H('#d9d9d9')); c.px(x, yb - 2, H('#fff4d0'))
    for x in range(3, 46):
        c.rect(x, 37, x, 42, H('#d8434e') if (x // 3) % 2 == 0 else H('#f7f1e6'))
    for x in range(3, 46, 3): c.px(x + 1, 43, H('#d8434e') if (x // 3) % 2 == 0 else H('#f7f1e6'))
    c.hl(2, 46, 36, OL)
    d = door(c, 3, H('#7a4a2e'))
    window(c, 67, 41, 86, 54)
    # crate of apples by the door
    c.box(63, 57, 72, 63, W['W']); c.hl(64, 71, 60, W['d'])
    for x in range(64, 72, 2): c.px(x, 56, H('#e2483a')); c.px(x + 1, 56, H('#b52f27'))
    c.outline(); finish(c, 'general_store.png', d)

# ---------------------------------------------------------------- props
def fountain():
    sheet = Image.new('RGBA', (96, 48))
    for f in range(2):
        c = Cv(48, 48)
        cx = 24
        c.ell(cx, 34, 22, 12, S['g2'])                    # outer wall (front face)
        c.rect(2, 24, 45, 34, S['g2'])
        for y in (30, 36):
            for x in range(2, 46):
                if c.get(x, y)[3]: c.px(x, y, S['g4'])
        for x in range(5, 44, 6):
            for y in range(31, 36): c.px(x, y, S['g4']) if c.get(x, y)[3] else None
        for x in range(8, 41, 6):
            for y in range(25, 30): c.px(x, y, S['g4']) if c.get(x, y)[3] else None
        c.ell(cx, 24, 22, 12, S['g1'])                    # rim top
        c.ell(cx, 24, 20, 10, S['g3'])
        c.ell(cx, 25, 18, 9, H('#3f7fc2'))               # water
        c.ell(cx, 24, 17, 7, H('#4b8dd0'))
        for x, y, n in ((12, 22, 3), (31, 27, 3), (16, 29, 2), (33, 20, 2)):
            for i in range(n): c.px(x + i + f, y, H('#a9d8f5'))
        # central pillar + bowl
        c.rect(21, 14, 26, 27, S['g2']); c.vl(21, 14, 27, OL); c.vl(26, 14, 27, OL); c.vl(22, 14, 27, S['g1'])
        c.hl(20, 27, 27, OL)
        c.ell(cx, 14, 8, 3, OL); c.ell(cx, 14, 7, 2, S['g1']); c.ell(cx, 13, 5, 1.5, H('#4b8dd0'))
        c.rect(23, 6, 24, 12, S['g2']); c.vl(22, 6, 12, OL); c.vl(25, 6, 12, OL); c.hl(22, 25, 5, OL)
        # water jet + splash
        WL, WM = H('#cfe9f5'), H('#7fbff0')
        c.vl(23, 1, 5, WL); c.vl(24, 1, 5, WM); c.hl(22, 25, 0, WL)
        arcs = [((20, 2), (18, 4), (17, 7), (16, 10), (27, 2), (29, 4), (30, 7), (31, 10)),
                ((21, 1), (19, 3), (17, 6), (16, 9), (26, 1), (28, 3), (30, 6), (31, 9))][f]
        for x, y in arcs: c.px(x, y, WL); c.px(x, y + 1, WM)
        drops = [((14, 12), (33, 13), (18, 16), (29, 17)), ((15, 15), (32, 11), (17, 13), (30, 15))][f]
        for x, y in drops: c.px(x, y, WL)
        rings = [((15, 18), (31, 19)), ((14, 19), (32, 18))][f]
        for x, y in rings: c.hl(x - 1, x + 1, y, WL)
        sil = Cv(48, 48); sil.ell(cx, 34, 22, 12, OL); sil.rect(2, 24, 45, 34, OL); sil.ell(cx, 24, 22, 12, OL)
        sil.outline()
        for y in range(48):
            for x in range(48):
                if sil.p[x, y][3] and (x, y) and c.p[x, y][3] and c.p[x, y][:3] in (S['g1'][:3], S['g2'][:3], S['g4'][:3]):
                    # outline only the basin silhouette
                    n = [sil.get(x + 1, y), sil.get(x - 1, y), sil.get(x, y + 1), sil.get(x, y - 1)]
                    if any(q[3] == 0 for q in n): c.px(x, y, OL)
        sheet.paste(c.im, (48 * f, 0))
    sheet.save(f'{OUT}/fountain.png')

def lamp():
    c = Cv(16, 32)
    GL, GLL = H('#f7cf3b'), H('#fff2a8')
    c.rect(6, 12, 9, 29, H('#3a3a44')); c.vl(7, 12, 29, H('#5a5a68'))
    c.rect(5, 26, 10, 27, H('#3a3a44')); c.rect(4, 28, 11, 31, H('#2c2c34')); c.hl(5, 10, 28, H('#5a5a68'))
    c.rect(5, 10, 10, 11, H('#3a3a44'))
    c.rect(4, 3, 11, 9, GL); c.rect(6, 4, 9, 8, GLL); c.vl(4, 3, 9, H('#2c2c34')); c.vl(11, 3, 9, H('#2c2c34'))
    c.vl(7, 4, 8, H('#e0a030'))
    c.hl(3, 12, 2, H('#2c2c34')); c.hl(4, 11, 1, H('#3a3a44')); c.hl(6, 9, 0, H('#2c2c34'))
    c.outline()
    for x, y in ((1, 5), (14, 5), (2, 9), (13, 9), (2, 2), (13, 2)): c.px(x, y, H('#fff2a8'))   # sparkle of light
    c.save('lamp.png')

def bench():
    c = Cv(32, 16)
    for y0 in (1, 4):
        c.rect(2, y0, 29, y0 + 1, W['w']); c.hl(2, 29, y0, W['lw'])
    c.vl(4, 1, 8, W['D']); c.vl(27, 1, 8, W['D'])
    c.rect(1, 8, 30, 10, W['W']); c.hl(1, 30, 8, W['lw']); c.hl(1, 30, 10, W['d'])
    c.rect(1, 11, 30, 11, W['D'])
    for x in (3, 4, 27, 28): c.vl(x, 12, 15, H('#3a3a44'))
    c.rect(0, 6, 2, 8, H('#3a3a44')); c.rect(29, 6, 31, 8, H('#3a3a44'))
    c.outline(); c.save('bench.png')

def notice_board():
    c = Cv(32, 32)
    for x in (4, 26): c.rect(x, 6, x + 2, 31, W['d']); c.vl(x, 6, 31, W['W'])
    c.box(1, 4, 30, 23, W['W']); c.rect(2, 5, 29, 22, H('#c9a06c'))
    for y in range(7, 22, 4): c.hl(2, 29, y, H('#b8905c'))
    c.rect(0, 1, 31, 4, W['D']); c.hl(1, 30, 1, W['d'])                      # little roof plank
    notes = [(4, 7, 11, 14, H('#f7f1e6')), (13, 6, 20, 12, H('#f2e08a')), (22, 8, 27, 15, H('#f4c0cc')),
             (12, 14, 19, 20, H('#f7f1e6')), (5, 16, 9, 20, H('#bfe0f0'))]
    pins = [H('#e2483a'), H('#3f7fc2'), H('#f2d64b'), H('#5bab4a'), H('#e2483a')]
    for (x0, y0, x1, y1, col), pin in zip(notes, pins):
        c.rect(x0, y0, x1, y1, col); c.hl(x0, x1, y1, sh(col, .85))
        for y in range(y0 + 2, y1 - 1, 2): c.hl(x0 + 1, x1 - 2, y, H('#8a8f96'))
        c.px((x0 + x1) // 2, y0, pin)
    c.outline(); c.save('notice_board.png')

def well():
    c = Cv(32, 32)
    c.ell(16, 26, 12, 5, S['g2']); c.rect(4, 18, 27, 26, S['g2'])
    for y in (21, 25):
        for x in range(4, 28): c.px(x, y, S['g4'])
    for y0, off in ((18, 0), (22, 3), (26, 0)):
        for x in range(5 + off, 28, 6):
            for y in range(y0, y0 + 3): c.px(x, y, S['g4']) if c.get(x, y)[3] else None
    c.ell(16, 18, 12, 5, S['g1']); c.ell(16, 18, 9, 3, H('#2a3a4a')); c.ell(16, 19, 6, 1.5, H('#3f6a90'))
    for x in (5, 26): c.rect(x, 7, x + 1, 19, W['d']); c.vl(x, 7, 19, W['W'])
    c.hl(6, 26, 10, W['D'])                                                  # crank axle
    c.vl(16, 11, 15, H('#d9c8a0'))                                           # rope
    c.box(14, 15, 18, 19, W['W'])                                            # bucket
    for y in range(0, 8):                                                    # roof
        x0, x1 = 15 - y * 2 - 1, 16 + y * 2 + 1
        c.hl(max(1, x0), min(30, x1), y, H('#a8503a') if y % 2 else H('#c46a4a'))
    c.hl(1, 30, 7, H('#7a3a2a'))
    c.outline(); c.save('well.png')

def crates():
    c = Cv(16, 16)
    c.box(1, 4, 10, 12, W['W']); c.hl(2, 9, 8, W['d']); c.vl(2, 5, 11, W['lW'])
    c.box(6, 8, 15, 15, W['w']); c.hl(7, 14, 11, W['W']); c.vl(7, 9, 14, W['lw'])
    for x, col in ((2, H('#e2483a')), (4, H('#b52f27')), (6, H('#e2483a')), (8, H('#f08a2c'))): c.rect(x, 2, x + 1, 3, col)
    c.px(3, 1, LEAF['T']); c.px(7, 1, LEAF['T'])
    for x in (11, 13): c.rect(x, 6, x + 1, 7, H('#f2d64b'))
    c.outline(); c.save('crates.png')

def barrel():
    c = Cv(16, 16)
    rows = [(4, 11), (3, 12), (3, 12), (2, 13), (2, 13), (2, 13), (2, 13), (2, 13), (2, 13), (3, 12), (3, 12), (4, 11)]
    for i, (a, b) in enumerate(rows):
        y = 3 + i
        for x in range(a, b + 1):
            v = W['W']
            if x - a < 2: v = W['w']
            if b - x < 2: v = W['d']
            if (x - 2) % 3 == 0 and a < x < b: v = sh(v, .88)
            c.px(x, y, v)
        if i in (2, 9): c.hl(a, b, y, H('#5a5a68'))
    c.ell(8, 3.5, 4.5, 1.8, W['lW']); c.hl(6, 10, 3, W['W'])
    c.outline(); c.save('barrel.png')

def flowerbed():
    c = Cv(16, 16)
    c.box(0, 9, 15, 15, W['W']); c.hl(1, 14, 10, W['w']); c.hl(1, 14, 13, W['d'])
    c.hl(1, 14, 9, H('#5a3d28'))
    r = random.Random(21)
    for x in range(1, 15, 2):
        h = r.randrange(3, 6); col = FL[x // 2 % len(FL)]
        c.vl(x, 9 - h + 1, 8, LEAF['T']); c.px(x + 1, 8, LEAF['L'])
        c.px(x, 9 - h, col); c.px(x - 1, 9 - h, col); c.px(x + 1, 9 - h, col); c.px(x, 8 - h, col)
        c.px(x, 9 - h, H('#f2d64b') if col != FL[1] else H('#e2483a'))
    c.outline(); c.save('flowerbed.png')

def hedge():
    sheet = Image.new('RGBA', (64, 16))
    for i, (lcap, rcap) in enumerate(((False, False), (True, False), (False, True), (True, True))):
        c = Cv(16, 16); r = random.Random(30 + i)
        for y in range(2, 16):
            for x in range(16):
                ins = 0
                cap_rows = {2: 3, 3: 2, 4: 1, 14: 1, 15: 2}
                ins = cap_rows.get(y, 0)
                if (lcap and x < 1 + ins) or (rcap and x > 14 - ins): continue
                if y >= 15 and not (lcap or rcap): pass
                v = LEAF['L'] if y < 9 else (LEAF['T'] if y < 13 else LEAF['t'])
                if y == 2 or (y == 3 and r.random() < .5): v = LEAF['l']
                if r.random() < .18: v = LEAF['l'] if y < 9 else LEAF['t']
                c.px(x, y, v)
        open_ = ('t',) + (() if lcap else ('l',)) + (() if rcap else ('r',))
        c.outline(H('#1f4a22'), open_=tuple(s for s in open_ if s != 't'))
        sheet.paste(c.im, (16 * i, 0))
    sheet.save(f'{OUT}/hedge.png')

def tree_big():
    c = Cv(32, 48)
    K, k = H('#523720'), H('#6b4a2e')
    c.rect(13, 30, 18, 45, k); c.vl(14, 30, 45, H('#7d5a3a')); c.vl(18, 30, 45, K)
    c.rect(11, 44, 20, 46, k); c.px(10, 46, k); c.px(21, 46, k); c.hl(12, 19, 46, K)
    blobs = [(16, 14, 14, 12), (8, 20, 7, 8), (24, 20, 7, 8), (16, 25, 11, 7), (11, 9, 7, 6), (21, 9, 7, 6)]
    for x, y, rx, ry in blobs: c.ell(x, y, rx, ry, LEAF['T'])
    r = random.Random(3)
    for y in range(48):
        for x in range(32):
            if c.p[x, y] == LEAF['T']:
                if y > 24 and r.random() < .5 or y > 28: c.px(x, y, sh(LEAF['T'], .85))
    for x, y, rx, ry in ((11, 8, 4, 3), (20, 6, 3, 2), (7, 17, 3, 3), (17, 14, 4, 3), (25, 16, 3, 2), (13, 21, 3, 2)):
        c.ell(x, y, rx, ry, LEAF['L'])
    for x, y in ((10, 6), (11, 6), (19, 5), (6, 15), (16, 12), (17, 12), (24, 15)): c.px(x, y, LEAF['l'])
    for x, y in ((22, 22), (9, 26), (27, 12)):                                # apples-ish fruit
        c.px(x, y, H('#e2483a')); c.px(x + 1, y, H('#b52f27'))
    c.outline(LEAF['t'])
    for y in range(30, 47):
        for x in range(32):
            if c.p[x, y] == LEAF['t'] and y > 32: c.px(x, y, OL)
    c.save('tree_big.png')

def tree_pine():
    c = Cv(16, 32)
    c.rect(7, 25, 8, 30, H("#6b4a2e")); c.vl(8, 25, 30, H('#523720')); c.hl(6, 9, 30, H('#523720'))
    PD, PM, PL = H('#2a5a3a'), H('#3a7a4a'), H('#5a9a5a')
    tiers = [(1, 10, 5), (6, 18, 7), (12, 25, 8)]
    for y0, y1, half in tiers:
        for y in range(y0, y1 + 1):
            w = max(1, round(half * (y - y0 + 1) / (y1 - y0 + 1)))
            for x in range(8 - w, 8 + w):
                c.px(x, y, PL if x < 7 and y < y1 - 1 else (PM if x < 9 else PD))
        c.hl(8 - half + 1, 8 + half - 2, y1, PD)
    c.px(7, 0, PM)
    c.outline(H('#1f3a28'))
    c.save('tree_pine.png')

def market_stall():
    c = Cv(48, 32)
    for x in (3, 43): c.rect(x, 8, x + 1, 31, W['d']); c.vl(x, 8, 31, W['W'])
    # canopy
    for y in range(0, 10):
        ins = max(0, 3 - y)
        for x in range(ins, 48 - ins):
            c.px(x, y, H('#4a7ab8') if (x // 4) % 2 == 0 else H('#f4f1ea'))
    for x in range(48):
        if x % 4 in (1, 2): c.px(x, 10, H('#4a7ab8') if (x // 4) % 2 == 0 else H('#f4f1ea'))
    for x in range(48):
        if c.get(x, 9)[3]: c.px(x, 9, sh(c.get(x, 9), .85))
    # counter
    c.box(1, 20, 46, 31, W['W'])
    for y in (24, 28): c.hl(2, 45, y, W['d'])
    c.hl(0, 47, 19, W['D']); c.hl(1, 46, 20, W['lw'])
    # baskets with produce
    BK, bk = H('#c9a06c'), H('#a8784e')
    goods = [(H('#e2483a'), H('#b52f27')), (H('#f08a2c'), H('#c9661c')), (H('#7cc95a'), H('#4f9a3a')), (H('#9b7fd4'), H('#6a4fa0'))]
    for i, x0 in enumerate((4, 15, 26, 36)):
        a, b = goods[i]
        for xx in range(x0, x0 + 8, 2):
            c.rect(xx, 14, xx + 1, 15, a); c.px(xx + 1, 15, b)
        c.rect(x0 + 1, 13, x0 + 6, 13, a); c.px(x0 + 3, 12, a); c.px(x0 + 3, 13, b)
        c.box(x0, 16, x0 + 7, 19, BK); c.hl(x0 + 1, x0 + 6, 17, bk)
    c.outline(); c.save('market_stall.png')

def arch():
    c = Cv(48, 32)
    for x in (3, 41):
        c.rect(x, 4, x + 3, 31, W['W']); c.vl(x, 4, 31, W['w']); c.vl(x + 3, 4, 31, W['d'])
        c.rect(x - 1, 29, x + 4, 31, S['g2'])
    c.rect(0, 2, 47, 5, W['d']); c.hl(0, 47, 2, W['W'])                    # crossbeam
    c.box(9, 6, 38, 15, H('#e0bf8a')); c.hl(10, 37, 7, H('#f0d6a8')); c.hl(10, 37, 14, H('#c9a06c'))
    for x in (12, 35): c.vl(x, 4, 6, OL)                                    # hanging ropes
    c.rect(1, 0, 8, 1, W['D']); c.rect(39, 0, 46, 1, W['D'])
    for x, y in ((2, 8), (3, 11), (6, 9), (42, 9), (44, 12), (41, 14), (4, 15)):   # vines
        c.px(x, y, LEAF['T']); c.px(x + 1, y, LEAF['L'])
    for x, y, col in ((3, 9, FL[0]), (43, 11, FL[1]), (5, 13, FL[2])): c.px(x, y, col)
    c.outline(); c.save('arch.png')

for fn in (bakery, house_a, house_b, post_office, general_store, fountain, lamp, bench, notice_board,
           well, crates, barrel, flowerbed, hedge, tree_big, tree_pine, market_stall, arch): fn()

# ---------------------------------------------------------------- contact sheet (3x, on grass)
grass = None
if len(sys.argv) > 2:
    ts = Image.open(sys.argv[2]).convert('RGBA'); grass = [ts.crop((16 * i, 0, 16 * i + 16, 16)) for i in range(3)]
def grass_bg(w, h):
    im = Image.new('RGBA', (w, h), H('#5a9e4b')); r = random.Random(1)
    if grass:
        for y in range(0, h, 16):
            for x in range(0, w, 16): im.paste(r.choice(grass), (x, y))
    return im
names = ['bakery', 'house_a', 'house_b', 'post_office', 'general_store', 'fountain', 'market_stall', 'arch',
         'tree_big', 'tree_pine', 'lamp', 'notice_board', 'well', 'bench', 'hedge', 'crates', 'barrel', 'flowerbed']
items = [Image.open(f'{OUT}/{n}.png') for n in names]
# ground demo: tiles shown one by one, plus random mixes of cobble and plaza, a pond edge and a hedge row
demo = Image.new('RGBA', (16 * 24, 16 * 4)); r = random.Random(7)
for y in range(4):
    for x in range(24):
        if x < 8: t = TILES[r.choice((0, 1, 2))]
        elif x < 16: t = TILES[r.choice((3, 4))]
        elif x < 20: t = TILES[5] if y in (1, 2) else TILES[6]
        else: t = TILES[7]
        demo.paste(t, (16 * x, 16 * y))
rows, row, wsum = [], [], 0
for im in items:
    if wsum + im.width + 16 > 400 and row: rows.append(row); row, wsum = [], 0
    row.append(im); wsum += im.width + 16
rows.append(row)
SW = 416; SH = 16 + 64 + 16 + strip.height + 16 + sum(max(i.height for i in rw) + 16 for rw in rows) + 16
SH = (SH + 15) // 16 * 16
sheetc = grass_bg(SW, SH)
sheetc.alpha_composite(demo, (16, 16)); y = 16 + 64 + 16
sheetc.alpha_composite(strip, (16, y)); y += 32
for rw in rows:
    x = 16
    for im in rw: sheetc.alpha_composite(im, (x, y)); x += im.width + 16
    y += max(i.height for i in rw) + 16
sheetc.resize((SW * 3, SH * 3), Image.NEAREST).save(f'{OUT}/contact_sheet.png')
print('doors', DOORS)
