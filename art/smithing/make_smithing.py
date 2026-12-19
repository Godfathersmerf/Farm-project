"""Smithing art: the old town forge (3 frames: cold, lit, lit flicker) and the farm sprinkler.
Same style as art/make_town.py: hard pixels, 3/4 top-down view, warm palette, dark outline.
Run: python3 art/smithing/make_smithing.py art/smithing"""
from PIL import Image
import os, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
os.makedirs(OUT, exist_ok=True)
H = lambda s: tuple(int(s[i:i+2], 16) for i in (1, 3, 5)) + (255,)
CLEAR = (0, 0, 0, 0)
OL = H('#3a2a22')
STONE = [H('#a9aeb5'), H('#8a8f96'), H('#c8ccd1'), H('#6a6e75')]
BRICK, BRICK_D, MORTAR = H('#a8503a'), H('#7a3a2a'), H('#c46a4a')
WOOD, WOOD_D, WOOD_L = H('#8a5c34'), H('#6b4428'), H('#c9965c')
IRON, IRON_D, IRON_L = H('#5a5e66'), H('#3e4148', ), H('#9aa0a8')
COAL = H('#2a2420')
FIRE = [H('#f2d64b'), H('#f08a2c'), H('#e2483a'), H('#fff2a8')]
COPPER, COPPER_L = H('#c87a3a'), H('#e8a868')
WATER = H('#7fb8d9')


class Cv:
    def __init__(s, w, h):
        s.im = Image.new('RGBA', (w, h), CLEAR); s.p = s.im.load(); s.w, s.h = w, h
    def px(s, x, y, c):
        if 0 <= x < s.w and 0 <= y < s.h: s.p[x, y] = c
    def rect(s, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): s.px(x, y, c)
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


def forge(lit, flick):
    """48x48: a brick hearth with a chimney on the left, an anvil on a stump at the right."""
    c = Cv(48, 48)
    # chimney
    c.rect(4, 2, 13, 26, BRICK)
    for y in range(3, 26, 3):
        c.rect(4, y, 13, y, MORTAR)
        off = 0 if (y // 3) % 2 else 4
        for x in range(4 + off, 14, 8): c.px(x, y + 1, BRICK_D); c.px(x, y + 2, BRICK_D)
    c.rect(3, 1, 14, 3, STONE[3])
    # hearth body
    c.rect(2, 22, 29, 44, BRICK)
    for y in range(24, 44, 4):
        c.rect(2, y, 29, y, MORTAR)
    for y in range(24, 44, 4):
        off = 0 if (y // 4) % 2 else 5
        for x in range(2 + off, 30, 10): c.rect(x, y + 1, x, y + 3, BRICK_D)
    c.rect(1, 20, 30, 23, STONE[0]); c.rect(1, 20, 30, 20, STONE[2]); c.rect(1, 23, 30, 23, STONE[1])
    # firebox mouth
    c.rect(8, 30, 23, 41, COAL)
    c.rect(8, 30, 23, 30, STONE[3]); c.rect(7, 30, 7, 41, STONE[3]); c.rect(24, 30, 24, 41, STONE[3])
    if lit:
        c.rect(9, 37, 22, 41, FIRE[2])
        tips = [10, 13, 16, 19, 21] if flick else [9, 12, 15, 18, 21]
        for i, x in enumerate(tips):
            h = 4 + ((i + flick) % 3) * 2
            c.rect(x, 41 - h, x + 1, 40, FIRE[1])
            c.rect(x, 41 - h + 2, x, 40, FIRE[0])
        c.rect(11, 39, 20, 40, FIRE[0]); c.rect(14, 39, 16, 39, FIRE[3])
        # smoke puffs above the chimney
        for (x, y) in ((8, 0), (10, 1)) if flick else ((7, 1), (11, 0)):
            c.px(x, y, (220, 220, 225, 200)); c.px(x + 1, y, (200, 200, 205, 180))
    else:
        for x in range(9, 23, 3): c.px(x, 40, IRON_D); c.px(x + 1, 41, (70, 60, 55, 255))
    # stump and anvil
    c.rect(33, 34, 44, 44, WOOD); c.rect(33, 34, 44, 35, WOOD_L); c.rect(36, 36, 36, 44, WOOD_D); c.rect(41, 37, 41, 44, WOOD_D)
    c.rect(31, 27, 46, 30, IRON); c.rect(31, 27, 46, 27, IRON_L); c.rect(29, 28, 31, 29, IRON)  # horn
    c.rect(35, 31, 42, 33, IRON_D)
    if lit:  # a glowing bar on the anvil
        c.rect(34, 26, 41, 26, FIRE[1]); c.rect(36, 26, 38, 26, FIRE[0])
    c.outline()
    return c.im


def sprinkler():
    c = Cv(16, 16)
    c.rect(5, 9, 10, 14, COPPER); c.rect(5, 9, 10, 9, COPPER_L)
    c.rect(7, 4, 8, 8, IRON); c.rect(7, 4, 7, 8, IRON_L)
    c.rect(4, 3, 11, 4, COPPER); c.rect(4, 3, 11, 3, COPPER_L)
    c.outline()
    c.px(2, 2, WATER); c.px(13, 2, WATER); c.px(1, 5, WATER); c.px(14, 5, WATER)
    return c.im


sheet = Image.new('RGBA', (48 * 3, 48), CLEAR)
for i, (lit, fl) in enumerate(((False, 0), (True, 0), (True, 1))):
    sheet.paste(forge(lit, fl), (48 * i, 0))
sheet.save(f'{OUT}/forge.png')
sprinkler().save(f'{OUT}/sprinkler.png')
print('wrote forge.png, sprinkler.png to', OUT)
