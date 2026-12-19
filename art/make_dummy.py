"""Straw training dummy for the combat practice target, in the style of make_town.py:
16 px wide, 3/4 top-down, warm palette, dark outline. 2 frames: idle, and leaning (just hit).
Run: python3 make_dummy.py <out_dir>"""
from PIL import Image
import os, sys
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
H = lambda s: tuple(int(s[i:i+2], 16) for i in (1, 3, 5)) + (255,)
CLEAR = (0, 0, 0, 0)
OL = H('#3a2a22')
WOOD, WOOD_D = H('#9a6a3f'), H('#6e4a2c')
SACK, SACK_D, SACK_L = H('#d9b97a'), H('#b8955a'), H('#ecd7a2')
STRAW, STRAW_D = H('#f0cf5a'), H('#c9a23b')
RED, WHITE = H('#c8463c'), H('#f4ead2')
ROPE = H('#8a6a4a')


def frame(lean):
    im = Image.new('RGBA', (16, 28), CLEAR)
    p = im.load()
    def px(x, y, c):
        if 0 <= x < 16 and 0 <= y < 28: p[x, y] = c
    def rect(x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): px(x, y, c)
    # post into the ground
    rect(6, 17, 9, 26, WOOD); rect(9, 17, 9, 26, WOOD_D)
    rect(5, 26, 10, 27, H('#5d7a3a'))  # little grass tuft at the base
    o = lean  # body shifts with the lean
    oh = 2 * lean  # the head swings further
    # crossbar arms with straw tufts
    rect(1 + o, 10, 14 + o, 13, WOOD); rect(1 + o, 13, 14 + o, 13, WOOD_D)
    for x, y in ((0, 10), (0, 12), (15, 10), (15, 12)):
        px(x + o, y, STRAW)
    px(0 + o, 11, STRAW_D); px(15 + o, 11, STRAW_D)
    # sack body
    rect(4 + o, 9, 11 + o, 19, SACK); rect(4 + o, 17, 11 + o, 19, SACK_D)
    rect(5 + o, 10, 5 + o, 16, SACK_L)
    rect(4 + o, 14, 11 + o, 14, ROPE)  # belt
    # target on the chest
    rect(7 + o, 15, 8 + o, 16, RED)
    # head
    rect(5 + oh, 2, 10 + oh, 8, SACK); rect(5 + oh, 7, 10 + oh, 8, SACK_D)
    rect(6 + oh, 3, 6 + oh, 5, SACK_L)
    px(6 + oh, 5, OL); px(9 + oh, 5, OL)          # stitched eyes
    rect(7 + oh, 7, 8 + oh, 7, RED)               # patch mouth
    for x in (5, 7, 9, 10): px(x + oh, 1, STRAW)  # straw hair
    px(6 + oh, 0, STRAW_D); px(10 + oh, 0, STRAW)
    # outline everything that touches transparency
    edge = []
    for y in range(28):
        for x in range(16):
            if p[x, y][3] == 0: continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < 16 and 0 <= ny < 28) or p[nx, ny][3] == 0:
                    if p[x, y] not in (STRAW, STRAW_D, H('#5d7a3a')):
                        edge.append((x, y))
                    break
    for x, y in edge: p[x, y] = OL
    return im


sheet = Image.new('RGBA', (32, 28), CLEAR)
sheet.paste(frame(0), (0, 0))
sheet.paste(frame(1), (16, 0))
sheet.save(os.path.join(OUT, 'dummy.png'))
