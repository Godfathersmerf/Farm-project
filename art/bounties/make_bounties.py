"""Small pixel art for the bounties system: a crow (2 frames, 16x16 each) and a pinned note icon.
Run from the project root: python3 art/bounties/make_bounties.py"""
from PIL import Image

K = (30, 28, 38, 255)      # black feathers
D = (58, 54, 72, 255)      # feather highlight
B = (232, 176, 60, 255)    # beak
E = (250, 250, 240, 255)   # eye
_ = None

UP = [  # wings up
    "................",
    "................",
    "..K..........K..",
    "..KK........KK..",
    "...KK......KK...",
    "...KDK.KK.KDK...",
    "....KDKKKKKDK...",
    ".....KKKEKKK....",
    "......KKKKBB....",
    "......KKKK......",
    ".......KK.......",
    "......K..K......",
    "................",
    "................",
    "................",
    "................",
]
DOWN = [  # wings down
    "................",
    "................",
    "................",
    "................",
    "................",
    ".......KK.......",
    "......KKEK......",
    "...KKKKKKKBB....",
    "..KDDKKKKKKDK...",
    ".KDK..KKKK.KDK..",
    ".KK...KKKK...KK.",
    ".K.....KK.....K.",
    "......K..K......",
    "................",
    "................",
    "................",
]
COL = {"K": K, "D": D, "B": B, "E": E}

img = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
for f, rows in enumerate([UP, DOWN]):
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in COL:
                img.putpixel((f * 16 + x, y), COL[ch])
img.save("art/bounties/crow.png")
print("art/bounties/crow.png")
