"""Sprites for the extra villagers (Mira, Bram, Wren), in the same style and
layout as demo/art/make_art.py: 64x96 sheets of 16x24 frames, rows down/left/right/up,
columns stand/stepA/stand/stepB. Run: python3 make_villagers.py <out_dir>"""
from PIL import Image
import os, sys
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
H = lambda s: tuple(int(s[i:i+2], 16) for i in (1, 3, 5)) + (255,)

DOWN=['....hhhhhh....','...hHHHHHHh...','..hHHHHHHHHh..','..hHssssssHh..','..hsseSSessh..','..hssssssssh..','...sssSSsss...','....ssssss....',
      '...cccccccc...','..cCccwwccCc..','..sCccccccCs..','..s.cccccc.s..','....cccccc....','....pppppp....']
UP=  ['....hhhhhh....','...hHHHHHHh...','..hHHHHHHHHh..','..hHHHHHHHHh..','..hHHHHHHHHh..','..hhHHHHHHhh..','...hhhhhhhh...','....ssssss....',
      '...cccccccc...','..cCccccccCc..','..sCccccccCs..','..s.cccccc.s..','....cccccc....','....pppppp....']
SIDE=['.....hhhhhh...','....hHHHHHHh..','...hHHHHHHHHh.','...hHHHsssHh..','...hHssseSsh..','...hhssssssS..','....hsssSss...','.....ssss.....',
      '.....cccccc...','....cCcccccc..','....cCccccc...','....sCcccc....','.....ccccc....','.....ppppp....']

def draw(rows, pal, w=16, h=16):
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0)); p = im.load()
    oy = h - len(rows)
    for y, row in enumerate(rows):
        ox = (w - len(row)) // 2
        for x, ch in enumerate(row):
            if ch not in '. ': p[ox+x, oy+y] = pal[ch]
    return im

def legs(p, PP, frame, side):
    if not side:
        for i, a in enumerate((5, 9)):
            lift = 2 if (frame == 1 and i == 0) or (frame == 3 and i == 1) else 0
            bot = 21 - lift
            for y in range(14, bot+1):
                for x in (a, a+1): p[x, y] = PP['p'] if y < 19 else PP['P']
            for x in (a, a+1): p[x, bot+1] = PP['b']; p[x, bot+2] = PP['b']
    else:
        d = [0, 2, 0, -2][frame]
        for i, a in ((1, 7), (0, 6)):
            dd = d if i == 0 else -d
            for y in range(14, 22):
                t = (y-14)/7.0; x = a + round(dd*t)
                for xx in (x, x+1): p[xx, y] = PP['p'] if i == 0 else PP['P']
            fx = a + dd
            for x in (fx, fx+1, fx+2): p[x, 22] = PP['b']; p[x, 23] = PP['b']

def edit(body, i, col, ch):
    row = list(body[i]); row[col] = ch; body[i] = ''.join(row)

def sheet(name, PP, body_fn, frame_fn=None):
    out = Image.new('RGBA', (64, 96))
    for r, (body, side) in enumerate([(DOWN, 0), (SIDE, 1), (SIDE, 1), (UP, 0)]):
        body = body_fn(list(body), r, side)
        for f in range(4):
            fr = Image.new('RGBA', (16, 24)); fr.paste(draw(body, PP, 16, 14), (1, 0)); p = fr.load()
            legs(p, PP, f, side)
            if frame_fn: frame_fn(p, PP, r, side, f)
            if r == 1: fr = fr.transpose(Image.FLIP_LEFT_RIGHT)
            out.paste(fr, (16*f, 24*r))
    out.save(f'{OUT}/{name}_walk.png')

# --- Mira the baker: auburn hair in a bun, rose dress, white apron and headscarf band
MIRA = dict(h=H('#8a3b24'), H=H('#b0532f'), s=H('#f0c39a'), S=H('#d39f78'), e=H('#2a2030'),
            c=H('#d9798a'), C=H('#b65a6c'), w=H('#f7f1e6'), W=H('#ddd3c2'), a=H('#f7f1e6'),
            p=H('#d9798a'), P=H('#b65a6c'), b=H('#5a3a24'), n=H('#f7f1e6'))
def mira_body(body, r, side):
    body[0] = body[0].replace('hhhhhh', 'nhhhhn') if not side else body[0]
    if not side:
        body[0] = '.....hhhh.....'  # bun on top
        body.insert(0, '......hh......'); body.pop(7)  # keep 14 rows: drop a neck row
        if r == 0:
            for i in range(8, 12):  # apron down the front
                row = list(body[i]); [row.__setitem__(x, 'a') for x in range(5, 9)]; body[i] = ''.join(row)
    else:
        body[0] = '......hhhh....'; body.insert(0, '.......hh.....'); body.pop(7)
        for i in range(8, 12): edit(body, i, 9, 'a'); edit(body, i, 10, 'a')
    return body
def mira_frame(p, PP, r, side, f):
    for y in range(14, 19):  # long skirt
        for x in (range(4, 12) if not side else range(5, 11)):
            p[x, y] = PP['c'] if y < 18 else PP['C']
    if r == 0:
        for y in range(14, 17):
            for x in range(6, 10): p[x, y] = PP['a']
    for y in range(19, 22):
        for x in range(16):
            if p[x, y] in (PP['p'], PP['P']): p[x, y] = PP['s']

# --- Bram the old boatwright: grey hair + beard, blue overalls, mustard shirt
BRAM = dict(h=H('#9aa0a8'), H=H('#c4c9cf'), s=H('#d9a47a'), S=H('#b8825c'), e=H('#2a2030'),
            c=H('#d9a83a'), C=H('#b0852a'), w=H('#3d5a8a'), p=H('#3d5a8a'), P=H('#2e4670'),
            b=H('#3a2a1e'), o=H('#3d5a8a'), O=H('#2e4670'), B=H('#c4c9cf'))
def bram_body(body, r, side):
    if r == 0:
        body[5] = '..hsBssssBsh..'; body[6] = '...sBBBBBBs...'; body[7] = '....BBBBBB....'
        body[8] = '...cOooooOc...'; body[9] = '..cCoooooOCc..'; body[10] = '..sCooooooCs..'
        body[11] = '..s.oooooo.s..'; body[12] = '....oooooo....'
    elif side:
        body[5] = '...hhsssBBS...'; body[6] = '....hssBBBs...'; body[7] = '.....sBBB.....'
        body[9] = '....cCoooooo..'; body[10] = '....cCooooo...'; body[11] = '....sCoooo....'; body[12] = '.....ooooo....'
    else:
        body[9] = '..cCOooooOCc..'; body[10] = '..sCooooooCs..'; body[11] = '..s.oooooo.s..'; body[12] = '....oooooo....'
    return body

# --- Wren the mail carrier: short ginger hair, red cap, teal jacket, satchel strap
WREN = dict(h=H('#d0702a'), H=H('#e8904a'), s=H('#f4cfa8'), S=H('#dba882'), e=H('#2a2030'),
            c=H('#3f9a92'), C=H('#2d7570'), w=H('#f7f1e6'), p=H('#6b4a3a'), P=H('#54382c'),
            b=H('#2a2030'), r=H('#d8434e'), R=H('#a8323b'), t=H('#8a5c34'), f=H('#5a7a5a'))
def wren_body(body, r, side):
    if not side:
        body[0] = '....rrrrrr....'; body[1] = '...rRRRRRRr...'
        if r == 0:
            body[2] = '..rrrrrrrrrr..'
            body[8] = '...cctcccccc..'; body[9] = '..cCcctcwcCc..'; body[10] = '..sCcccctcCs..'
        else:
            body[2] = '..hRRRRRRRRh..'
    else:
        body[0] = '.....rrrrrr...'; body[1] = '....rRRRRRRr..'; body[2] = '...hrrrrrrrrrr'
        body[9] = '....cCtccccc..'; body[10] = '....cCcttcc...'
    return body
def wren_frame(p, PP, r, side, f):
    if r == 0 or (side and r == 2):  # satchel on the hip
        for y in range(12, 15):
            for x in ((10, 11, 12) if r == 0 else (9, 10, 11)): p[x, y] = PP['t']

sheet('mira', MIRA, mira_body, mira_frame)
sheet('bram', BRAM, bram_body)
sheet('wren', WREN, wren_body, wren_frame)

# preview at 6x, with Juniper alongside if given
names = ['mira', 'bram', 'wren']
ims = [Image.open(f'{OUT}/{n}_walk.png') for n in names]
if len(sys.argv) > 2: ims.insert(0, Image.open(sys.argv[2]))
pv = Image.new('RGBA', (64*len(ims) + 8*(len(ims)-1), 96), (90, 158, 75, 255))
for i, im in enumerate(ims): pv.alpha_composite(im, (72*i, 0))
pv.resize((pv.width*5, pv.height*5), Image.NEAREST).save(f'{OUT}/../villagers_preview.png')
