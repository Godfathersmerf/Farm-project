"""Season art for the farm demo, in the style of demo/art/make_art.py (same 16x16 grid,
same leaf and packet palettes):
  crops/<crop>_stages.png (64x16, 4 frames: seeds, sprout, growing, ripe) and crops/<crop>_item.png
    for the new crops: strawberry, melon, corn, eggplant, kale
  ui/seeds_<crop>.png       seed packets for them
  crops/withered.png        a dead plant, left on a tile when its season ends
  tiles/grass_seasons.png   192x16: 3 grass variants for each season (spring, summer, fall, winter)
Run: python3 make_seasons.py <art_dir>   (writes into crops/, ui/, tiles/ there)"""
from PIL import Image
import os, sys, random

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
for d in ['tiles', 'crops', 'ui']:
    os.makedirs(f'{OUT}/{d}', exist_ok=True)
H = lambda s: tuple(int(s[i:i+2], 16) for i in (1, 3, 5)) + (255,)


def draw(rows, pal, w=16, h=16):
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0)); p = im.load()
    oy = h - len(rows)
    for y, row in enumerate(rows):
        ox = (w - len(row)) // 2
        for x, ch in enumerate(row):
            if ch not in '. ':
                p[ox + x, oy + y] = pal[ch]
    return im


LEAF = {'g': H('#4f9a3a'), 'G': H('#7cc95a'), 'k': H('#2f5f26'), 's': H('#6b4a2e')}
SEED = ['......', '..s...', '....s.', '.s....', '......']
SPROUT = ['..G.G..', '..GgG..', '...g...', '...k...']

# name: (growing rows, ripe rows, colours, item icon rows)
CROPS = {
    'strawberry': (
        ['..G.G.G..', '.GgGgGgG.', 'GgGgkgGgG', '.GgGkGgG.', '...kkk...'],
        ['.G.GwG.G.', 'GgGgygGgG', 'GrRgGgRrG', 'GRRrkgRRr', '.rr.k.rr.', '...kkk...'],
        {'R': H('#e2384a'), 'r': H('#a8233a'), 'w': H('#f5f0e6'), 'y': H('#f7cf3b')},
        ['....GkG....', '..GGgGgGG..', '.rRRRRRRr..', '.rRyRRyRr..', '..rRRRRr...', '..rRyRRr...', '...rRRr....', '....rr.....', '']),
    'melon': (
        ['...G.G...', '..GgGgG..', '.GgGkGgG.', 'GgG.k.GgG', '...kkk...'],
        ['.G.....G..', 'GgG.k.GgG.', '.nNNNNNn..', 'nNmNNmNNn.', 'nNNmNNmNn.', 'nNmNNmNNn.', '.nNNNNNn..', '..nnnnn...'],
        {'N': H('#8fd16a'), 'n': H('#4f8f3a'), 'm': H('#d6f0a0')},
        ['.....k.....', '...nNNNn...', '..nNmNNmn..', '.nNNmNNmNn.', '.nNmNNmNNn.', '.nNNmNNmNn.', '..nNmNNmn..', '...nnnnn...', '']),
    'corn': (
        ['....G....', '...GgG...', '..Gg.gG..', '...GgG...', '..Gg.gG..', '....g....', '....k....', '...kkk...'],
        ['....t....', '...GtG...', '..GgYyG..', '..GYyYG..', '.GgYyYgG.', '..GYyYG..', '.Gg.g.gG.', '..Gg.gG..', '....g....', '....k....', '...kkk...'],
        {'Y': H('#f7cf3b'), 'y': H('#d9a520'), 't': H('#c9965c')},
        ['......G....', '....tGgG...', '...GYyYG...', '...GyYyG...', '..GYyYyG...', '..GyYyYG...', '..GYyYG....', '.GG.GG.....', '']),
    'eggplant': (
        ['..G.G.G..', '.GgGgGgG.', '..GgkgG..', '.Gg.k.gG.', '....k....', '...kkk...'],
        ['..GgGgG..', '.GgGkGgG.', 'GgG.k.GgG', '.vVk.kVv.', '.vVVkVVv.', '.vVV.VVv.', '..vv.vv..', '...kkk...'],
        {'V': H('#7b4aa8'), 'v': H('#4f2c74')},
        ['......kG...', '.....GkG...', '....vVVv...', '...vVVVVv..', '..vVhVVVv..', '..vVVVVVv..', '..vVVVVv...', '...vvvv....', ''],
    ),
    'kale': (
        ['...G.G...', '..GbGbG..', '.GbgkgbG.', '..GgkgG..', '...kkk...'],
        ['..b.G.b..', '.bBGbGBb.', 'bBgBbBgBb', 'bBbBgBbBb', '.bBgkgBb.', '..bBkBb..', '...kkk...'],
        {'B': H('#5f9e7a'), 'b': H('#2f6a4e')},
        ['...b.G.b...', '..bBGbGBb..', '.bBgBbBgBb.', '.bBbBgBbBb.', '..bBgBgBb..', '...bBkBb...', '....kkk....', '']),
}
UI = {'k': H('#2a2030'), 'p': H('#e8d2a8'), 'P': H('#b89a6a')}
BAG = ['...kkkkkkkk...', '..kpPpPpPpPk..', '..kkkkkkkkkk..', '..kppppppppk..', '..kppppppppk..', '..kppppppppk..', '..kppppppppk..',
       '..kppppppppk..', '..kppppppppk..', '..kppppppppk..', '..kppppppppk..', '..kPPPPPPPPk..', '...kkkkkkkk...']


def crops():
    for name, (mid, ripe, extra, icon) in CROPS.items():
        pal = dict(LEAF, h=H('#ffffff'), **extra)
        frames = [draw(SEED, pal), draw(SPROUT, pal), draw(mid, pal), draw(ripe, pal)]
        sheet = Image.new('RGBA', (64, 16))
        for i, f in enumerate(frames):
            sheet.paste(f, (16 * i, 0))
        sheet.save(f'{OUT}/crops/{name}_stages.png')
        item = draw(icon, pal)
        item.save(f'{OUT}/crops/{name}_item.png')
        bag = draw(BAG, UI)
        bag.alpha_composite(item.resize((8, 8), Image.NEAREST), (4, 6))
        bag.save(f'{OUT}/ui/seeds_{name}.png')
    # a withered plant: brown droopy stalk, for crops whose season ended
    dead = {'d': H('#8a6a3a'), 'D': H('#5e4526'), 'y': H('#b39a5a')}
    draw(['.d.....d.', '..d...D..', 'y.dD.Dd.y', '.yDdDdDy.', '..DdDdD..', '...DdD...', '....D....', '...DDD...'], dead).save(f'{OUT}/crops/withered.png')


# Grass for each season. Spring uses the exact colours of make_art.py's grass.
GRASS = {
    'spring': ('#5a9e4b', '#4c8a40', '#6db35a', '#3f7536', None),
    'summer': ('#6aa844', '#5a9238', '#86bf52', '#4a7a2e', '#f2d64b'),
    'fall':   ('#a4983f', '#8c7f34', '#c0ab52', '#6f6228', '#d8672a'),
    'winter': ('#e8eef4', '#d2dce8', '#f7fafc', '#b8c6d6', '#7a9a7a'),
}


def grass():
    strip = Image.new('RGBA', (16 * 12, 16))
    for si, (season, (base, a, b, tuft, dot)) in enumerate(GRASS.items()):
        for i in range(3):
            r = random.Random(i)  # same speckle layout as make_art.py's grass_{i}
            im = Image.new('RGBA', (16, 16), H(base)); p = im.load()
            for _ in range(30):
                p[r.randrange(16), r.randrange(16)] = r.choice([H(a), H(b)])
            r = random.Random(100 + i)
            for _ in range(4):
                x, y = r.randrange(1, 15), r.randrange(2, 16); p[x, y] = H(tuft); p[x, y - 1] = H(b)
            if dot:  # summer flowers, fallen leaves, grass poking through the snow
                r = random.Random(200 + i)
                for _ in range(2 + i):
                    p[r.randrange(1, 15), r.randrange(1, 15)] = H(dot)
            strip.paste(im, (16 * (si * 3 + i), 0))
    strip.save(f'{OUT}/tiles/grass_seasons.png')


crops()
grass()
print('wrote season art to', OUT)
