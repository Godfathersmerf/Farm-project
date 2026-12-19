"""Chibi character sheets for the player and every villager.

Each sheet is 96x120: a 4x5 grid of 24x24 frames.
Rows: down, left, right, up, roll. Columns: stand, step A, stand, step B
(the roll row is 4 frames of a tumble, drawn facing right; the game flips it for left).
Big heads, shaded hair and clothes, coloured outlines, a soft shadow at the feet.

Run: python3 make_characters.py <art_dir>   (writes player/player_walk.png and npcs/<id>_walk.png)
"""
from PIL import Image
import math, os, sys

FW, FH = 24, 24


def H(s, a=255):
    return tuple(int(s[i:i + 2], 16) for i in (1, 3, 5)) + (a,)


def mix(c, d, t):
    return tuple(round(c[i] + (d[i] - c[i]) * t) for i in range(3)) + (255,)


def dark(c, t=0.28):
    return mix(c, (40, 24, 40, 255), t)


def light(c, t=0.25):
    return mix(c, (255, 250, 235, 255), t)


SHADOW = (30, 30, 20, 70)


class Canvas:
    """A frame being drawn. Each pixel remembers its colour and whether it is the
    character (outlined) or effects (shadow, not outlined)."""

    def __init__(self):
        self.px = {}

    def put(self, x, y, c):
        if 0 <= x < FW and 0 <= y < FH:
            self.px[(x, y)] = c

    def rect(self, x0, y0, x1, y1, c, shade=None):
        """Filled rect, inclusive. shade=(dark, light) shades the right column / top row."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                col = c
                if shade:
                    if x == x1 and x1 > x0:
                        col = shade[0]
                    elif y == y0 and y1 > y0 + 1 and x < x1 - 1:
                        col = shade[1]
                self.put(x, y, col)

    def ellipse(self, cx, cy, rx, ry, c, lit=True, keep=None):
        """Ellipse lit from the top-left. keep(x, y, nx, ny) can skip pixels."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                if nx * nx + ny * ny > 1.0:
                    continue
                if keep and not keep(x, y, nx, ny):
                    continue
                col = c
                if lit:
                    k = nx * 0.55 + ny * 0.85
                    if k > 0.5:
                        col = dark(c)
                    elif k < -0.62:
                        col = light(c, 0.3)
                self.put(x, y, col)

    def image(self, shadow=True, outline=True):
        im = Image.new('RGBA', (FW, FH), (0, 0, 0, 0))
        p = im.load()
        if shadow:
            for y in range(FH):
                for x in range(FW):
                    nx, ny = (x + 0.5 - 12) / 6.5, (y + 0.5 - 22.5) / 1.6
                    if nx * nx + ny * ny <= 1.0:
                        p[x, y] = SHADOW
        body = dict(self.px)
        if outline:
            for (x, y), c in list(body.items()):
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    q = (x + dx, y + dy)
                    if q not in body and 0 <= q[0] < FW and 0 <= q[1] < FH:
                        o = mix(c, (34, 20, 34, 255), 0.72)
                        cur = self.px.get(q)
                        if cur is None or sum(cur[:3]) > sum(o[:3]):
                            self.px[q] = o
        for (x, y), c in self.px.items():
            p[x, y] = c
        return im


# ---------------- body parts ----------------

def draw_legs(cv, P, view, step, bob):
    """Short legs and shoes. step: 0 stand, 1 / -1 stepping."""
    pants, shoe = P['pants'], P['shoe']
    pd = dark(pants)
    if view in ('down', 'up'):
        for i, x in enumerate((9, 13)):
            lift = 1 if (step == 1 and i == 0) or (step == -1 and i == 1) else 0
            top, bot = 17 + bob, 20 - lift
            cv.rect(x, top, x + 1, bot, pants if i == 0 else pd)
            cv.rect(x, bot + 1, x + 1, bot + 1, shoe)
            if view == 'down':
                cv.put(x + (0 if i == 0 else 1), bot + 1, light(shoe, 0.3))
    else:  # side, facing right
        for i, base in ((0, 10), (1, 12)):  # i 0 = far leg, 1 = near leg
            off = (-step if i == 0 else step) * 1
            top = 17 + bob
            col = pd if i == 0 else pants
            for y in range(top, 21):
                t = (y - top) / max(1, 20 - top)
                x = base + round(off * 1.5 * t)
                cv.rect(x, y, x + 1, y, col)
            fx = base + round(off * 1.5)
            cv.rect(fx, 21, fx + 2, 21, shoe if i == 1 else dark(shoe, 0.2))


def draw_body(cv, P, view, step, bob):
    shirt = P['shirt']
    sd, sl = dark(shirt), light(shirt, 0.2)
    y0 = 13 + bob
    skirt = P.get('skirt')
    if view in ('down', 'up'):
        # torso: rounded little barrel
        cv.rect(8, y0, 15, y0 + 4, shirt, (sd, sl))
        cv.rect(9, y0 + 5, 14, y0 + 5, sd)
        if skirt:
            cv.rect(7, y0 + 4, 16, y0 + 6, skirt, (dark(skirt), light(skirt, 0.2)))
            cv.rect(7, y0 + 6, 16, y0 + 6, dark(skirt))
        # arms swing opposite to the legs
        for side, x in ((-1, 6), (1, 16)):
            sw = 0
            if step:
                sw = (1 if (step == 1) == (side == -1) else -1)
            ay = y0 + 1 + (0 if sw >= 0 else -1)
            cv.rect(x, ay, x + 1, ay + 2, shirt if side < 0 else sd)
            cv.rect(x, ay + 3, x + 1, ay + 3, P['skin'] if view == 'down' or True else shirt)
        if view == 'down':
            cv.put(11, y0, P.get('collar', light(shirt, 0.45)))
            cv.put(12, y0, P.get('collar', light(shirt, 0.45)))
    else:
        cv.rect(9, y0, 14, y0 + 4, shirt, (sd, sl))
        cv.rect(10, y0 + 5, 14, y0 + 5, sd)
        if skirt:
            cv.rect(8, y0 + 4, 15, y0 + 6, skirt, (dark(skirt), light(skirt, 0.2)))
            cv.rect(8, y0 + 6, 15, y0 + 6, dark(skirt))
        # near arm swings forward/back
        sw = step
        ax = 11 + sw
        cv.rect(ax, y0 + 1, ax + 1, y0 + 3, sl)
        cv.rect(ax, y0 + 4, ax + 1, y0 + 4, P['skin'])


def head_keep_front(hair_line):
    return lambda x, y, nx, ny: True


def draw_head(cv, P, view, bob):
    """Big round head: skin face, hair shaped by P['hair_style']."""
    cy = 7.5 + bob
    skin, hair = P['skin'], P['hair']
    style = P['style']
    cx = 12.0
    # back hair that hangs behind the shoulders (long styles)
    if style in ('long', 'bob') and view != 'up':
        drop = 15 if style == 'long' else 12
        if view == 'down':
            cv.rect(5, int(cy), 18, int(cy) + drop - 8 + bob, dark(hair, 0.15))
        else:
            cv.rect(6, int(cy), 12, int(cy) + drop - 8 + bob, dark(hair, 0.15))
    # skull
    cv.ellipse(cx, cy, 7.0, 6.5, skin)
    if view == 'up':
        cv.ellipse(cx, cy, 7.0, 6.5, hair)
        if style == 'long':
            cv.rect(5, int(cy) + 2, 18, int(cy) + 9 + bob, hair, (dark(hair), light(hair, 0.15)))
        elif style == 'bob':
            cv.rect(5, int(cy) + 2, 18, int(cy) + 5, hair, (dark(hair), light(hair, 0.15)))
        # little nape stripe of skin for short hair
        if style in ('short', 'grey', 'cap'):
            cv.rect(10, int(cy) + 5, 13, int(cy) + 5, dark(skin, 0.15))
    elif view == 'down':
        # hair cap over the top and down the sides
        def cap(x, y, nx, ny):
            return ny < -0.05 or abs(nx) > 0.78
        cv.ellipse(cx, cy, 7.0, 6.5, hair, keep=cap)
        # fringe
        for x in range(6, 18):
            if (x // 2) % 2 == 0:
                cv.put(x, int(cy), hair)
        # eyes with a shine
        ey = int(cy) + 2
        for ex in (9, 14):
            cv.rect(ex, ey - 1, ex, ey, P.get('eye', H('#2a2030')))
            cv.put(ex, ey - 1, (255, 255, 255, 255))
            cv.put(ex + (1 if ex == 9 else -1), ey, P.get('eye', H('#2a2030')))
        # blush + mouth
        cv.put(8, ey + 2, H('#e88a8a'))
        cv.put(15, ey + 2, H('#e88a8a'))
        cv.put(11, ey + 3, dark(skin, 0.5))
        cv.put(12, ey + 3, dark(skin, 0.5))
    else:  # side, facing right
        def cap(x, y, nx, ny):
            return ny < -0.2 or nx < -0.15 or (ny < 0.0 and nx > 0.75)
        cv.ellipse(cx, cy, 7.0, 6.5, hair, keep=cap)
        for x in (13, 15):
            cv.put(x, int(cy), hair)
        ey = int(cy) + 2
        cv.rect(16, ey - 1, 16, ey, P.get('eye', H('#2a2030')))
        cv.put(16, ey - 1, (255, 255, 255, 255))
        cv.put(17, ey, P.get('eye', H('#2a2030')))
        cv.put(15, ey + 2, H('#e88a8a'))
        cv.put(17, ey + 3, dark(skin, 0.5))
        # ear
        cv.put(11, ey, dark(skin, 0.15))
        cv.put(11, ey + 1, dark(skin, 0.15))


# ---------------- per-character extras ----------------

def extra_mira(cv, P, view, step, bob):
    cy = int(7.5 + bob)
    bun = P['hair']
    if view == 'side':
        cv.ellipse(6.5, cy - 3, 2.5, 2.5, bun)
    else:
        cv.ellipse(12, cy - 6, 2.6, 2.2, bun)
    # headscarf band
    if view == 'down':
        cv.rect(6, cy - 3, 17, cy - 3, H('#f7f1e6'))
    elif view == 'side':
        cv.rect(8, cy - 3, 17, cy - 3, H('#f7f1e6'))
    else:
        cv.rect(6, cy - 3, 17, cy - 3, H('#ddd3c2'))
    # apron
    a = H('#f7f1e6')
    if view == 'down':
        cv.rect(10, 14 + bob, 13, 19 + bob, a, (H('#ddd3c2'), a))
    elif view == 'side':
        cv.rect(14, 14 + bob, 15, 19 + bob, a)
    else:
        cv.rect(11, 14 + bob, 12, 14 + bob, a)  # apron bow


def extra_bram(cv, P, view, step, bob):
    cy = int(7.5 + bob)
    beard = P['hair']
    if view == 'down':
        cv.rect(8, cy + 4, 15, cy + 5, beard, (dark(beard), light(beard)))
        cv.rect(9, cy + 6, 14, cy + 6, dark(beard, 0.15))
        cv.rect(10, cy + 3, 13, cy + 3, beard)  # moustache
        cv.put(11, cy + 4, dark(P['skin'], 0.5)); cv.put(12, cy + 4, dark(P['skin'], 0.5))
    elif view == 'side':
        cv.rect(13, cy + 3, 18, cy + 5, beard, (dark(beard), light(beard)))
        cv.rect(14, cy + 6, 17, cy + 6, dark(beard, 0.15))
    # overall straps / bib
    o = P['pants']
    y0 = 13 + bob
    if view == 'down':
        cv.rect(10, y0 + 1, 13, y0 + 4, o, (dark(o), light(o, 0.15)))
        cv.put(9, y0, o); cv.put(14, y0, o)
        cv.put(10, y0 + 2, H('#e8c35a')); cv.put(13, y0 + 2, H('#e8c35a'))
    elif view == 'side':
        cv.rect(12, y0 + 1, 14, y0 + 4, o)
    else:
        cv.rect(9, y0, 9, y0 + 4, o); cv.rect(14, y0, 14, y0 + 4, o)
        cv.rect(10, y0 + 3, 13, y0 + 4, o)


def extra_wren(cv, P, view, step, bob):
    cy = int(7.5 + bob)
    r, rd = H('#d8434e'), H('#a8323b')
    # red cap with a brim
    if view == 'down':
        cv.ellipse(12, cy - 2, 7.2, 4.5, r, keep=lambda x, y, nx, ny: ny < 0.25)
        cv.rect(6, cy - 1, 17, cy - 1, rd)
    elif view == 'side':
        cv.ellipse(12, cy - 2, 7.2, 4.5, r, keep=lambda x, y, nx, ny: ny < 0.25)
        cv.rect(14, cy - 1, 20, cy - 1, rd)
    else:
        cv.ellipse(12, cy - 2, 7.2, 4.5, r, keep=lambda x, y, nx, ny: ny < 0.35)
    # satchel strap + bag
    t, td = H('#8a5c34'), H('#6b4428')
    y0 = 13 + bob
    if view == 'down':
        for i in range(5):
            cv.put(9 + i, y0 + i, t)
        cv.rect(14, y0 + 3, 17, y0 + 6, t, (td, H('#a87444')))
        cv.put(15, y0 + 4, H('#e8c35a'))
    elif view == 'side':
        cv.rect(8, y0 + 3, 10, y0 + 6, t, (td, H('#a87444')))
    else:
        for i in range(5):
            cv.put(14 - i, y0 + i, t)


def extra_juniper(cv, P, view, step, bob):
    cy = int(7.5 + bob)
    # yellow hair clip and a little necklace
    if view == 'down':
        cv.rect(15, cy - 2, 16, cy - 2, H('#f2c84b'))
        cv.put(11, 14 + bob, H('#f2c84b')); cv.put(12, 14 + bob, H('#f2c84b'))
    elif view == 'side':
        cv.rect(10, cy - 2, 11, cy - 2, H('#f2c84b'))


def extra_player(cv, P, view, step, bob):
    cy = int(7.5 + bob)
    # leafy green hair ribbon, the farmer's little touch
    g, gd = H('#6fbf5a'), H('#4a8f3c')
    if view == 'down':
        cv.rect(15, cy - 4, 17, cy - 3, g); cv.put(16, cy - 3, gd)
    elif view == 'side':
        cv.rect(7, cy - 3, 9, cy - 2, g); cv.put(8, cy - 2, gd)
    else:
        cv.rect(7, cy - 4, 9, cy - 3, g); cv.put(8, cy - 3, gd)


# ---------------- frames ----------------

def walk_frame(P, view, col, extra):
    step = {0: 0, 1: 1, 2: 0, 3: -1}[col]
    bob = 0 if step == 0 else -1
    cv = Canvas()
    side = 'side' if view in ('left', 'right') else view
    if side == 'up':
        draw_legs(cv, P, side, step, bob)
        draw_body(cv, P, side, step, bob)
        draw_head(cv, P, side, bob)
    else:
        draw_legs(cv, P, side, step, bob)
        draw_body(cv, P, side, step, bob)
        draw_head(cv, P, side, bob)
    if extra:
        extra(cv, P, side, step, bob)
    im = cv.image()
    if view == 'left':
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return im


def roll_ball(P):
    """The character curled into a ball, seen from the side (hair on top, back curved)."""
    cv = Canvas()
    hair, shirt, pants, skin = P['hair'], P['shirt'], P['pants'], P['skin']
    cx, cy = 12.0, 12.0
    cv.ellipse(cx, cy, 7.0, 7.0, shirt)
    # hair over the upper-right quarter (head tucked forward)
    cv.ellipse(cx, cy, 7.0, 7.0, hair, keep=lambda x, y, nx, ny: nx > -0.1 and ny < 0.1)
    # legs tucked across the lower-left
    cv.ellipse(cx, cy, 7.0, 7.0, pants, keep=lambda x, y, nx, ny: nx < 0.0 and ny > 0.15)
    cv.rect(9, 17, 11, 18, P['shoe'])
    # hand gripping the knees
    cv.rect(12, 14, 13, 15, skin)
    # a speed crease
    cv.put(8, 9, light(shirt, 0.4)); cv.put(9, 8, light(shirt, 0.4))
    return cv


def roll_frames(P):
    ball = roll_ball(P).image(shadow=False)
    out = []
    for i in range(4):
        b = ball.rotate(-90 * i)  # clockwise = rolling to the right
        fr = Image.new('RGBA', (FW, FH), (0, 0, 0, 0))
        p = fr.load()
        for y in range(FH):  # shadow
            for x in range(FW):
                nx, ny = (x + 0.5 - 12) / 6.5, (y + 0.5 - 22.5) / 1.6
                if nx * nx + ny * ny <= 1.0:
                    p[x, y] = SHADOW
        lift = (0, -2, -1, 0)[i]
        fr.alpha_composite(b, (0, 3 + lift))
        # dust puffs trail behind (left)
        d = fr.load()
        puff = (235, 225, 200, 200)
        for (x, y) in [(2, 21), (3, 20), (4, 21), (1, 19), (5, 19)][: 2 + i]:
            if d[x, y][3] < 200:
                d[x, y] = puff
        out.append(fr)
    return out


def sheet(P, extra):
    out = Image.new('RGBA', (FW * 4, FH * 5), (0, 0, 0, 0))
    for r, view in enumerate(('down', 'left', 'right', 'up')):
        for c in range(4):
            out.alpha_composite(walk_frame(P, view, c, extra), (FW * c, FH * r))
    for c, fr in enumerate(roll_frames(P)):
        out.alpha_composite(fr, (FW * c, FH * 4))
    return out


CHARS = {
    # Nessa, the player: chestnut bob, coral shirt, jeans, green ribbon
    'player': (dict(skin=H('#f3c9a2'), hair=H('#7a4a2e'), style='bob', shirt=H('#e8705a'),
                    pants=H('#3e5f9a'), shoe=H('#5a3a24')), extra_player),
    # Juniper, the seed seller: long dark hair, green dress
    'juniper': (dict(skin=H('#b5825c'), hair=H('#2e2a44'), style='long', shirt=H('#6aa870'),
                     skirt=H('#5a9460'), pants=H('#5a9460'), shoe=H('#4a3424')), extra_juniper),
    # Mira the baker: auburn bun, rose dress, apron
    'mira': (dict(skin=H('#f0c39a'), hair=H('#b0532f'), style='short', shirt=H('#d9798a'),
                  skirt=H('#cf6d80'), pants=H('#f0c39a'), shoe=H('#5a3a24')), extra_mira),
    # Bram the old boatwright: grey hair and beard, mustard shirt, blue overalls
    'bram': (dict(skin=H('#d9a47a'), hair=H('#c4c9cf'), style='grey', shirt=H('#d9a83a'),
                  pants=H('#3d5a8a'), shoe=H('#3a2a1e')), extra_bram),
    # Wren the mail carrier: ginger hair, red cap, teal jacket, satchel
    'wren': (dict(skin=H('#f4cfa8'), hair=H('#d0702a'), style='cap', shirt=H('#3f9a92'),
                  pants=H('#6b4a3a'), shoe=H('#2a2030')), extra_wren),
}


if __name__ == '__main__':
    art = sys.argv[1]
    sheets = []
    for name, (P, extra) in CHARS.items():
        s = sheet(P, extra)
        path = os.path.join(art, 'player' if name == 'player' else 'npcs', f'{name}_walk.png')
        s.save(path)
        sheets.append(s)
    pv = Image.new('RGBA', (len(sheets) * (FW * 4 + 8), FH * 5), (98, 160, 80, 255))
    for i, s in enumerate(sheets):
        pv.alpha_composite(s, (i * (FW * 4 + 8), 0))
    if len(sys.argv) > 2:
        pv.resize((pv.width * 4, pv.height * 4), Image.NEAREST).save(sys.argv[2])
