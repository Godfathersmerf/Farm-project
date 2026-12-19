"""Fishing art for the farm demo, same style as make_town.py: hard 16x16 pixels,
warm palette, dark outlines. Makes art/fish/<id>.png (one icon per fish) and
art/ui/rod.png (the fishing rod for the hotbar).
Run: python3 make_fish.py <out_art_dir>   (for example: python3 make_fish.py .)"""
from PIL import Image
import os, sys
OUT = sys.argv[1]
os.makedirs(f'{OUT}/fish', exist_ok=True)
os.makedirs(f'{OUT}/ui', exist_ok=True)
H = lambda s: tuple(int(s[i:i+2], 16) for i in (1, 3, 5)) + (255,)
CLEAR = (0, 0, 0, 0)
OL = H('#3a2a22')


def sh(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


class Cv:
    def __init__(s, w=16, h=16):
        s.im = Image.new('RGBA', (w, h), CLEAR); s.p = s.im.load(); s.w, s.h = w, h
    def px(s, x, y, c):
        if 0 <= x < s.w and 0 <= y < s.h: s.p[x, y] = c
    def ell(s, cx, cy, rx, ry, c):
        for y in range(s.h):
            for x in range(s.w):
                if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1: s.px(x, y, c)
    def outline(s, c=OL):
        edge = []
        for y in range(s.h):
            for x in range(s.w):
                if s.p[x, y][3] == 0: continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if not (0 <= nx < s.w and 0 <= ny < s.h) or s.p[nx, ny][3] == 0:
                        edge.append((x, y)); break
        for q in edge: s.p[q] = c
    def save(s, name): s.im.save(f'{OUT}/{name}')


def fish(name, body, belly, fin, length=11, height=3.2, stripes=None, spots=None, whiskers=False, eel=False):
    """A fish facing left, with a tail on the right."""
    c = Cv()
    cx, cy = 7.5, 8.5
    if eel:
        for x in range(1, 15):
            y = 8 + (1 if (x // 3) % 2 else 0)
            for dy in range(-2, 3): c.px(x, y + dy, body)
            c.px(x, y + 1, belly)
        for y in range(5, 13): c.px(15, y, fin) if 6 <= y <= 11 else None
    else:
        rx = length / 2
        c.ell(cx, cy, rx, height, body)
        c.ell(cx, cy + 1.2, rx - 1, height - 1.6, belly)
        tx = int(cx + rx)  # tail
        for i in range(4):
            for y in range(int(cy) - 1 - i, int(cy) + 2 + i):
                c.px(tx - 1 + i, y, fin)
        for x in range(int(cx) - 2, int(cx) + 2):  # top fin
            c.px(x, int(cy - height) - (1 if x < int(cx) else 0), fin)
    if stripes:
        for x in stripes:
            for y in range(4, 13):
                if c.p[x, y][3] and c.p[x, y] != belly: c.px(x, y, sh(body, .7))
    if spots:
        for (x, y, col) in spots: c.px(x, y, col)
    c.outline()
    ex = 2 if eel else int(cx - length / 2) + 2
    ey = 7 if eel else int(cy) - 1
    c.px(ex, ey, H('#ffffff')); c.px(ex, ey + 1, OL)  # eye
    if whiskers:
        c.px(ex - 2, ey + 2, OL); c.px(ex - 3, ey + 3, OL); c.px(ex - 1, ey + 3, OL)
    c.save(f'fish/{name}.png')


fish('sunfish', H('#e0a23a'), H('#f6d36b'), H('#4a8a6a'), length=9, height=4, stripes=[6, 9],
     spots=[(4, 7, H('#2f5fa8'))])
fish('carp', H('#a88a4a'), H('#d8c38a'), H('#8a6a34'), length=12, height=3.4,
     spots=[(6, 7, H('#8a6a34')), (9, 7, H('#8a6a34')), (7, 9, H('#c2a466'))])
fish('catfish', H('#6a6e75'), H('#b7a58c'), H('#4a4e55'), length=12, height=3, whiskers=True)
fish('koi', H('#ffffff'), H('#f6ecd2'), H('#f08a2c'), length=11, height=3.4,
     spots=[(5, 6, H('#f08a2c')), (6, 6, H('#f08a2c')), (8, 8, H('#e2483a')), (9, 8, H('#e2483a')),
            (10, 7, H('#f2d64b')), (6, 9, H('#f08a2c'))])
fish('chub', H('#a9aeb5'), H('#e8ecef'), H('#7a8088'), length=10, height=3)
fish('trout', H('#7a9a5a'), H('#f0c8b0'), H('#5a7a3a'), length=12, height=3,
     spots=[(5, 6, OL), (8, 7, OL), (10, 6, OL), (6, 9, H('#e86f9a')), (9, 9, H('#e86f9a'))])
fish('perch', H('#c8b84a'), H('#f2e8a8'), H('#e2683a'), length=10, height=3.6, stripes=[5, 8, 11])
fish('eel', H('#4a5a3a'), H('#9aa86a'), H('#4a5a3a'), eel=True)
fish('pike', H('#5a8a4a'), H('#d8e0a8'), H('#3a6a3a'), length=14, height=2.6,
     spots=[(4, 7, H('#c8e07a')), (7, 7, H('#c8e07a')), (10, 7, H('#c8e07a')), (6, 9, H('#c8e07a'))])
fish('icefish', H('#9fc4d8'), H('#eef6fa'), H('#5f8fa8'), length=10, height=2.8,
     spots=[(5, 7, H('#ffffff')), (8, 7, H('#ffffff'))])  # Frost Smelt: winter, through the ice

# rod: a diagonal bamboo pole, a reel, and a red-and-white bobber on the line
r = Cv()
WOODC, WOODD = H('#c9965c'), H('#8a5c34')
for i in range(12):
    r.px(2 + i, 14 - i, WOODC); r.px(3 + i, 14 - i, WOODD)
for (x, y) in ((4, 11), (5, 11), (4, 12), (5, 12)): r.px(x, y, H('#6a6e75'))
r.outline()
for y in range(3, 11): r.px(14, y, H('#e8ecef'))  # line
for (x, y, col) in ((13, 11, H('#e2483a')), (14, 11, H('#e2483a')), (15, 11, H('#e2483a')),
                    (13, 12, H('#ffffff')), (14, 12, H('#ffffff')), (15, 12, H('#ffffff')), (14, 13, OL)):
    r.px(x, y, col)
r.save('ui/rod.png')
print('fish art written to', OUT)
