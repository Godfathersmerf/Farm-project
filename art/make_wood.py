"""Placeholder pixel art for wood chopping: the axe icon, the wood item, and a tree stump.
Same palette and row-string style as ../../art/make_art.py.  Run: python3 art/make_wood.py"""
from PIL import Image
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
H = lambda s: tuple(int(s[i:i+2], 16) for i in (1, 3, 5)) + (255,)
PAL = {'k': H('#2a2030'), 'w': H('#c9965c'), 'W': H('#8a5c34'), 'm': H('#9aa3ad'), 'M': H('#6b7480'),
       'h': H('#dfe6ee'), 'x': H('#5a3a24'), 'r': H('#e8c99a'), 'R': H('#d2a86e'), 'g': H('#4f9a3a'), 'G': H('#7cc95a')}


def draw(rows):
    im = Image.new('RGBA', (16, 16), (0, 0, 0, 0)); p = im.load()
    oy = 16 - len(rows)
    for y, row in enumerate(rows):
        ox = (16 - len(row)) // 2
        for x, ch in enumerate(row):
            if ch not in '. ': p[ox + x, oy + y] = PAL[ch]
    return im


ART = {
    'ui/axe': ['...kkk..........', '..khhmk.........', '.khhmmMk........', 'khhmmmMk........', 'khmmmMMkk.......',
               'khmmMMkWWk......', '.kmMMk.kwWk.....', '..kkk...kwWk....', '.........kwWk...', '..........kwWk..',
               '...........kwWk.', '............kkk.'],
    'ui/wood': ['................', '..kkkkkkkkk.....', '.kRrrxkRrrxk....', '.krRxkkrRxkk....', '.kkkkkkkkkWk....',
                '.kWwWwkRrrxkk...', '.kwWwWkrRxkWk...', '.kkkkkkkkkkk....'],
    'props/stump': ['................', '................', '.....kkkkkk.....', '....kRrrrrRk....', '...kRrxxxrrRk...',
                    '...kRrxrrxrRk...', '...kWRrrrrRWk...', '...kwWWWWWWwk...', '..GkwWwWWwWwkG..', '.gGkWwWWwWWWkgG.',
                    '..kkkkkkkkkkkk..'],
}
for name, rows in ART.items():
    os.makedirs(os.path.dirname(f'{OUT}/{name}.png'), exist_ok=True)
    draw(rows).save(f'{OUT}/{name}.png')
print('wrote', ', '.join(ART))
