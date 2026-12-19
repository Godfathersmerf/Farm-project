"""Placeholder pixel art for the forest and the test cave: the pickaxe, mining finds, ore rocks,
ladders, the cave mouth and the cave monsters. Same dark outline palette as make_wood.py.
Run: python3 art/make_cave.py"""
from PIL import Image, ImageDraw
import os, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
H = lambda s, a=255: tuple(int(s[i:i + 2], 16) for i in (1, 3, 5)) + (a,)
K = H('#2a2030')  # outline


def img(w=16, h=16):
    return Image.new('RGBA', (w, h), (0, 0, 0, 0))


def rows(im, ox, oy, rws, pal):
    p = im.load()
    for y, row in enumerate(rws):
        for x, ch in enumerate(row):
            if ch not in '. ':
                p[ox + x, oy + y] = pal[ch]


def blob(d, box, fill, hi=None):
    x0, y0, x1, y1 = box
    d.ellipse(box, fill=fill, outline=K)
    if hi:
        d.ellipse((x0 + 3, y0 + 2, x0 + 6, y0 + 4), fill=hi)


def rock(base, dark, fleck=None, seed=0):
    im = img(); d = ImageDraw.Draw(im)
    d.polygon([(2, 14), (1, 9), (4, 4), (9, 2), (13, 5), (15, 10), (13, 14)], fill=base, outline=K)
    d.line([(4, 6), (8, 4)], fill=H('#dcd6cc'))
    d.line([(3, 12), (12, 12)], fill=dark)
    if fleck:
        for (x, y) in [(5, 8), (9, 6), (11, 10), (7, 11), (6, 5)][: 3 + seed]:
            d.rectangle((x, y, x + 1, y + 1), fill=fleck)
    return im


ART = {}

# --- tools and items ---
pick = img(); rows(pick, 0, 1, [
    '..kkkkkkkk......',
    '.kmmhhhhmmk.....',
    'kmMk.kk.kMmk....',
    'kMk..kwk..kMk...',
    'kk...kWwk..kk...',
    '......kWwk......',
    '.......kWwk.....',
    '........kWwk....',
    '.........kWwk...',
    '..........kWwk..',
    '...........kwk..',
    '............k...',
], {'k': K, 'm': H('#9aa3ad'), 'M': H('#6b7480'), 'h': H('#dfe6ee'), 'w': H('#c9965c'), 'W': H('#8a5c34')})
ART['ui/pick'] = pick

ART['cave/stone'] = rock(H('#9a948a'), H('#6e6860'))
ART['cave/copper'] = rock(H('#8a7f74'), H('#5e554c'), H('#e08a3c'), 1)
ART['cave/iron'] = rock(H('#7f8590'), H('#555a64'), H('#d8dde6'), 2)
gem = img(); d = ImageDraw.Draw(gem)
d.polygon([(8, 2), (13, 6), (8, 14), (3, 6)], fill=H('#a05ad8'), outline=K)
d.polygon([(8, 2), (10, 6), (8, 12), (6, 6)], fill=H('#c98af0'))
d.point((7, 4), fill=H('#ffffff'))
ART['cave/amethyst'] = gem
fos = img(); d = ImageDraw.Draw(fos)
d.ellipse((2, 3, 14, 14), fill=H('#d8c8a4'), outline=K)
for r in (5, 3, 1):
    d.arc((8 - r, 8 - r, 8 + r, 8 + r), 0, 300, fill=H('#8a7450'))
ART['cave/fossil'] = fos
coin = img(); d = ImageDraw.Draw(coin)
d.ellipse((3, 3, 13, 13), fill=H('#e8b84a'), outline=K)
d.ellipse((5, 5, 11, 11), outline=H('#b07e22'))
d.point((6, 5), fill=H('#fff2c0'))
ART['cave/old_coin'] = coin
scrap = img(); d = ImageDraw.Draw(scrap)
d.polygon([(2, 12), (5, 5), (11, 3), (14, 8), (10, 13)], fill=H('#8b6a52'), outline=K)
d.line([(5, 9), (11, 6)], fill=H('#c0855a'))
d.point((9, 10), fill=H('#5a8a8a'))
ART['cave/scrap'] = scrap
jelly = img(); d = ImageDraw.Draw(jelly)
d.ellipse((3, 5, 13, 14), fill=H('#7fd46a'), outline=K)
d.ellipse((5, 7, 8, 9), fill=H('#d8ffc8'))
ART['cave/jelly'] = jelly

# --- map pieces ---
ART['cave/rock'] = rock(H('#8c857a'), H('#5e574e'))
ART['cave/ore_rock'] = rock(H('#7d7268'), H('#544a42'), H('#e08a3c'), 2)
down = img(); d = ImageDraw.Draw(down)
d.ellipse((1, 2, 14, 15), fill=H('#14101a'), outline=H('#4a4038'))
for x in (5, 10):
    d.line([(x, 3), (x, 13)], fill=H('#a8743f'))
for y in (5, 8, 11):
    d.line([(5, y), (10, y)], fill=H('#c08a52'))
ART['cave/ladder_down'] = down
up = img(); d = ImageDraw.Draw(up)
d.rectangle((3, 0, 12, 15), fill=H('#3a3238'))
for x in (4, 11):
    d.line([(x, 0), (x, 15)], fill=H('#a8743f'))
for y in (2, 6, 10, 14):
    d.line([(4, y), (11, y)], fill=H('#c08a52'))
d.rectangle((2, 0, 13, 1), fill=H('#e8f0ff', 120))
ART['cave/ladder_up'] = up
mouth = img(48, 32); d = ImageDraw.Draw(mouth)
d.polygon([(0, 32), (2, 14), (10, 4), (24, 0), (38, 4), (46, 14), (48, 32)], fill=H('#7d766c'), outline=K)
d.polygon([(6, 32), (8, 20), (15, 10), (24, 7), (33, 10), (40, 20), (42, 32)], fill=H('#5e574e'))
d.polygon([(14, 32), (15, 22), (19, 15), (24, 13), (29, 15), (33, 22), (34, 32)], fill=H('#0e0a12'))
for (x, y) in [(5, 18), (40, 12), (12, 8), (36, 24), (30, 4)]:
    d.rectangle((x, y, x + 2, y + 1), fill=H('#a8a094'))
d.line([(14, 32), (34, 32)], fill=H('#0e0a12'))
ART['cave/mouth'] = mouth

# --- monsters: 2 frames side by side, 16x16 each ---
def slime(c1, c2):
    sh = img(32, 16); d = ImageDraw.Draw(sh)
    blob(d, (1, 5, 14, 15), c1, c2)
    blob(d, (17, 7, 31, 15), c1, c2)
    for ox, y in ((0, 9), (16, 10)):
        d.rectangle((ox + 5, y, ox + 6, y + 1), fill=K)
        d.rectangle((ox + 9, y, ox + 10, y + 1), fill=K)
    return sh
ART['cave/slime'] = slime(H('#6cc35a'), H('#c8f5b8'))
ART['cave/blue_slime'] = slime(H('#5a8ad8'), H('#c0d8ff'))
bat = img(32, 16); d = ImageDraw.Draw(bat)
for ox, up_ in ((0, True), (16, False)):
    wy = 3 if up_ else 10
    d.polygon([(ox + 8, 8), (ox + 1, wy), (ox + 3, 9)], fill=H('#4a3a5a'), outline=K)
    d.polygon([(ox + 8, 8), (ox + 15, wy), (ox + 13, 9)], fill=H('#4a3a5a'), outline=K)
    d.ellipse((ox + 5, 5, ox + 11, 12), fill=H('#5e4a70'), outline=K)
    d.point((ox + 7, 8), fill=H('#ff5a5a')); d.point((ox + 9, 8), fill=H('#ff5a5a'))
ART['cave/bat'] = bat
crab = img(32, 16)
for ox, legs in ((0, 0), (16, 1)):
    r = rock(H('#8c857a'), H('#5e574e'))
    crab.paste(r, (ox, -2), r)
    d = ImageDraw.Draw(crab)
    for x in (3, 6, 10, 13):
        d.line([(ox + x, 12), (ox + x + (1 if legs else -1), 15)], fill=H('#c0603a'))
    d.point((ox + 6, 7), fill=K); d.point((ox + 10, 7), fill=K)
ART['cave/crab'] = crab

for name, im in ART.items():
    path = f'{OUT}/{name}.png'
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path)
print('wrote', ', '.join(ART))
