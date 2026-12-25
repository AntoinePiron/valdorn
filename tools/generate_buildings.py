"""Generate Valdorn's vibrant hue-shifted medieval building atlas (160x96 RGBA).

Region layout:
- (0,   0, 32, 32): Keep (2x2)
- (32,  0, 32, 32): Cottage (2x2)
- (64,  0, 32, 32): Woodcutter (2x2)
- (96,  0, 32, 32): Quarry (2x2)
- (0,  32, 32, 32): Wheat Farm — Growing (2x2)
- (32, 32, 32, 16): Storage Barn (2x1)
- (64, 32, 16, 16): Gatherer Hut (1x1)
- (80, 32, 16, 16): Stone Path (1x1)
- (96, 32, 32, 32): Construction Site 2x2
- (32, 48, 32, 16): Construction Site 2x1
- (64, 48, 16, 16): Construction Site 1x1
- (0,  64, 32, 32): Bakery (2x2)
- (32, 64, 32, 16): Woodshed (2x1)
- (64, 64, 32, 32): Wheat Farm — Fallow / Tilled Soil (2x2)
- (96, 64, 32, 32): Wheat Farm — Planted / Sprouts (2x2)
- (128,64, 32, 32): Wheat Farm — Ripe Golden Wheat (2x2)
"""

from pathlib import Path
from PIL import Image, ImageDraw

# Hue-shifted medieval palette matching tools/generate_tileset.py
OUTLINE = (34, 28, 42, 255)
SHADOW = (28, 32, 48, 90)

# Stone / limestone (cool slate shadows, warm highlights)
ST_D = (74, 82, 98, 255)
ST_M = (128, 134, 146, 255)
ST_L = (182, 184, 186, 255)
ST_H = (224, 222, 212, 255)

# Timber / oak / cedar
WD_D = (96, 54, 30, 255)
WD_M = (146, 86, 46, 255)
WD_L = (190, 126, 68, 255)
WD_H = (222, 164, 96, 255)

# Cream plaster
PL_D = (194, 180, 152, 255)
PL_M = (232, 220, 192, 255)
PL_L = (250, 242, 222, 255)

# Thatch gold roof
TH_D = (158, 108, 38, 255)
TH_M = (210, 156, 56, 255)
TH_L = (242, 198, 86, 255)

# Terracotta / cedar red roof
TR_D = (124, 46, 40, 255)
TR_M = (176, 68, 52, 255)
TR_L = (218, 98, 72, 255)

# Slate blue roof / accents
BL_D = (42, 74, 114, 255)
BL_M = (66, 110, 158, 255)
BL_L = (110, 158, 206, 255)

# Crimson banner / berries
RD_D = (148, 28, 42, 255)
RD_M = (212, 50, 56, 255)
RD_L = (248, 110, 90, 255)

# Gold / warm window glow
GD_M = (244, 196, 68, 255)
GD_L = (255, 238, 150, 255)
DOOR = (56, 36, 30, 255)

# Soil & wheat
SO_D = (88, 56, 36, 255)
SO_M = (122, 80, 48, 255)
SO_L = (154, 108, 66, 255)
WH_D = (116, 168, 58, 255)
WH_M = (196, 196, 68, 255)
WH_L = (242, 224, 104, 255)

# Mossy green
MS_D = (44, 92, 50, 255)
MS_M = (76, 140, 62, 255)
MS_L = (126, 188, 82, 255)

# Cleared dirt for construction sites
DT_D = (146, 106, 64, 255)
DT_M = (182, 140, 88, 255)
DT_L = (212, 174, 114, 255)


def new_canvas(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def add_outline(img: Image.Image) -> Image.Image:
    """Add crisp 4-neighbor dark plum-slate outline around opaque pixels."""
    w, h = img.size
    out = img.copy()
    src = img.load()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 180:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 180:
                    dst[x, y] = OUTLINE
                    break
    return out


def composite_shadow(img: Image.Image, shadow_box: tuple[int, int, int, int]) -> Image.Image:
    base = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(base)
    d.rounded_rectangle(shadow_box, radius=2, fill=SHADOW)
    return Image.alpha_composite(base, img)


def draw_keep() -> Image.Image:
    img, d = new_canvas(32, 32)
    # Main stone keep body
    d.rectangle((5, 11, 26, 28), fill=ST_M)
    d.rectangle((5, 11, 14, 28), fill=ST_L)
    d.rectangle((22, 11, 26, 28), fill=ST_D)

    # Subtle stone masonry lines
    for y in (15, 19, 23, 27):
        d.line((6, y, 25, y), fill=ST_D)
    for x in (9, 15, 21):
        d.line((x, 12, x, 15), fill=ST_D)
        d.line((x + 2, 16, x + 2, 19), fill=ST_D)
        d.line((x, 20, x, 23), fill=ST_D)

    # Corner turrets with blue slate peaked roofs
    for tx in (3, 23):
        d.rectangle((tx, 8, tx + 5, 28), fill=ST_M)
        d.rectangle((tx, 8, tx + 2, 28), fill=ST_L)
        d.rectangle((tx + 4, 8, tx + 5, 28), fill=ST_D)
        # Turret battlements
        d.rectangle((tx, 6, tx + 5, 8), fill=ST_H)
        d.polygon([(tx - 1, 7), (tx + 2, 2), (tx + 6, 7)], fill=BL_M)
        d.polygon([(tx - 1, 7), (tx + 2, 2), (tx + 2, 7)], fill=BL_L)
        d.point((tx + 2, 1), fill=GD_M)

    # Central battlement wall crown
    for bx in (9, 13, 17, 20):
        d.rectangle((bx, 8, bx + 2, 10), fill=ST_H)
    d.rectangle((8, 10, 23, 11), fill=ST_D)

    # Banner pole + crimson pennant flying right
    d.line((15, 1, 15, 9), fill=WD_D)
    d.rectangle((16, 2, 21, 5), fill=RD_M)
    d.rectangle((16, 2, 20, 3), fill=RD_L)
    d.line((16, 5, 21, 5), fill=RD_D)
    d.point((18, 3), fill=GD_M)

    # Warm arched timber door
    d.rectangle((13, 21, 18, 28), fill=DOOR)
    d.rectangle((14, 20, 17, 28), fill=WD_M)
    d.line((16, 20, 16, 28), fill=WD_D)
    d.rectangle((13, 20, 18, 20), fill=ST_H)
    d.point((15, 24), fill=GD_M)

    # Lit slit windows
    for wx in (9, 21):
        d.rectangle((wx, 14, wx + 1, 17), fill=DOOR)
        d.point((wx, 15), fill=GD_M)
    d.rectangle((15, 14, 16, 16), fill=GD_M)
    d.point((15, 14), fill=GD_L)

    # Base trim
    d.rectangle((3, 27, 28, 28), fill=ST_D)
    return composite_shadow(add_outline(img), (3, 26, 29, 31))


def draw_cottage() -> Image.Image:
    img, d = new_canvas(32, 32)
    # Stone chimney
    d.rectangle((20, 4, 23, 12), fill=ST_M)
    d.rectangle((20, 4, 21, 12), fill=ST_L)
    d.rectangle((20, 4, 23, 5), fill=ST_H)

    # Half-timbered cream plaster walls
    d.rectangle((6, 16, 25, 27), fill=PL_M)
    d.rectangle((6, 16, 15, 27), fill=PL_L)
    d.rectangle((20, 16, 25, 27), fill=PL_D)
    # Timber framing beams
    for x in (6, 12, 19, 25):
        d.line((x, 16, x, 27), fill=WD_M)
    d.line((6, 27, 25, 27), fill=ST_D)
    d.line((6, 16, 25, 16), fill=WD_D)
    d.line((6, 21, 25, 21), fill=WD_M)

    # Door & glowing window
    d.rectangle((14, 21, 17, 27), fill=WD_D)
    d.rectangle((15, 22, 16, 27), fill=WD_L)
    d.point((16, 24), fill=GD_M)
    d.rectangle((8, 18, 10, 20), fill=WD_D)
    d.point((9, 19), fill=GD_L)
    d.rectangle((21, 18, 23, 20), fill=WD_D)
    d.point((22, 19), fill=GD_M)

    # Warm golden thatched gable roof
    d.polygon([(3, 17), (15, 6), (17, 6), (28, 17)], fill=TH_M)
    d.polygon([(3, 17), (15, 6), (16, 17)], fill=TH_L)
    d.polygon([(18, 17), (17, 6), (28, 17)], fill=TH_D)
    # Thatch striations
    for y in (9, 12, 15):
        span = (y - 5) + 1
        d.line((max(4, 15 - span), y, min(27, 16 + span), y), fill=TH_D)
    d.line((15, 6, 17, 6), fill=WD_D)
    d.line((3, 17, 28, 17), fill=WD_D)

    return composite_shadow(add_outline(img), (4, 25, 28, 30))


def draw_woodcutter() -> Image.Image:
    img, d = new_canvas(32, 32)
    # Timber cabin body on left-center
    d.rectangle((4, 16, 20, 26), fill=WD_M)
    d.rectangle((4, 16, 11, 26), fill=WD_L)
    d.rectangle((17, 16, 20, 26), fill=WD_D)
    # Log wall stripes
    for y in (18, 20, 22, 24):
        d.line((4, y, 20, y), fill=WD_D)
    d.rectangle((9, 21, 13, 26), fill=DOOR)
    d.rectangle((10, 22, 12, 26), fill=WD_D)

    # Cedar red pitched roof
    d.polygon([(2, 16), (12, 7), (22, 16)], fill=TR_M)
    d.polygon([(2, 16), (12, 7), (12, 16)], fill=TR_L)
    d.polygon([(13, 16), (12, 7), (22, 16)], fill=TR_D)
    d.line((2, 16, 22, 16), fill=WD_D)

    # Stacked cut logs on right side
    for lx, ly in ((22, 23), (25, 23), (23, 20), (26, 20), (24, 17)):
        d.rectangle((lx, ly, lx + 2, ly + 2), fill=WD_D)
        d.point((lx + 1, ly + 1), fill=WD_H)
    # Chopping stump & tiny axe glint in front
    d.rectangle((21, 26, 24, 28), fill=WD_D)
    d.rectangle((21, 25, 24, 26), fill=WD_H)
    d.line((24, 22, 25, 25), fill=WD_L)
    d.rectangle((23, 22, 24, 23), fill=ST_H)

    return composite_shadow(add_outline(img), (3, 25, 29, 30))


def draw_quarry() -> Image.Image:
    img, d = new_canvas(32, 32)
    # Stone pit base
    d.polygon([(4, 22), (10, 14), (24, 14), (28, 22), (24, 28), (6, 28)], fill=ST_D)
    d.polygon([(6, 21), (11, 16), (22, 16), (26, 21), (22, 26), (8, 26)], fill=ST_M)

    # Cut limestone blocks stacked neatly
    for bx, by in ((6, 22), (10, 22), (8, 19)):
        d.rectangle((bx, by, bx + 4, by + 3), fill=ST_L)
        d.line((bx, by, bx + 4, by), fill=ST_H)
        d.line((bx, by + 3, bx + 4, by + 3), fill=ST_D)

    # Timber hoist crane
    d.line((18, 24, 18, 6), fill=WD_M, width=2)
    d.line((23, 24, 21, 6), fill=WD_D, width=2)
    d.line((11, 7, 25, 7), fill=WD_L, width=2)
    d.line((11, 9, 11, 16), fill=PL_D)
    # Hanging stone block
    d.rectangle((9, 16, 13, 19), fill=ST_L)
    d.line((9, 16, 13, 16), fill=ST_H)

    # Rubble highlights
    for rx, ry in ((15, 24), (20, 25), (24, 23), (17, 22)):
        d.rectangle((rx, ry, rx + 2, ry + 1), fill=ST_H)

    return composite_shadow(add_outline(img), (3, 25, 29, 30))


def draw_farm_base() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img, d = new_canvas(32, 32)
    # Tilled soil bed
    d.rectangle((2, 2, 29, 29), fill=SO_M)
    for y in range(4, 28, 4):
        d.line((3, y, 28, y), fill=SO_D, width=2)
        d.line((3, y + 2, 28, y + 2), fill=SO_L)
    return img, d


def finish_farm_fence(img: Image.Image, d: ImageDraw.ImageDraw) -> Image.Image:
    # Wooden split-rail fence border
    for fx in (1, 10, 20, 29):
        d.rectangle((fx, 1, fx + 1, 4), fill=WD_M)
        d.rectangle((fx, 27, fx + 1, 30), fill=WD_M)
    d.line((2, 2, 29, 2), fill=WD_L)
    d.line((2, 29, 29, 29), fill=WD_L)
    d.line((1, 2, 1, 29), fill=WD_M)
    d.line((30, 2, 30, 29), fill=WD_D)
    return add_outline(img)


def draw_farm() -> Image.Image:
    img, d = draw_farm_base()
    # Golden-green growing wheat crop rows
    for y in range(5, 27, 4):
        for x in range(5, 27, 3):
            d.line((x, y, x, y - 2), fill=WH_D)
            d.point((x, y - 2), fill=WH_M)
            if (x + y) % 2 == 0:
                d.point((x + 1, y - 2), fill=WH_L)
    return finish_farm_fence(img, d)


def draw_farm_fallow() -> Image.Image:
    img, d = draw_farm_base()
    for y in range(5, 27, 4):
        for x in range(5, 27, 6):
            d.point((x, y), fill=SO_D)
            d.point((x + 2, y + 1), fill=DT_D)
    return finish_farm_fence(img, d)


def draw_farm_planted() -> Image.Image:
    img, d = draw_farm_base()
    # Tiny fresh spring seedlings poking from soil rows
    for y in range(5, 27, 4):
        for x in range(5, 27, 4):
            d.point((x, y), fill=MS_M)
            d.point((x, y - 1), fill=MS_L)
            if (x + y) % 8 == 0:
                d.point((x + 1, y - 1), fill=WH_D)
    return finish_farm_fence(img, d)


def draw_farm_ripe() -> Image.Image:
    img, d = draw_farm_base()
    # Dense sunlit golden wheat stalks ready for harvest
    for y in range(5, 27, 4):
        for x in range(4, 28, 2):
            d.line((x, y, x, y - 3), fill=TH_D if x % 4 == 0 else TH_M)
            d.point((x, y - 3), fill=TH_L)
            d.point((x, y - 2), fill=WH_L if (x + y) % 3 == 0 else WH_M)
    return finish_farm_fence(img, d)


def draw_bakery() -> Image.Image:
    img, d = new_canvas(32, 32)
    # Tall brick oven chimney on left
    d.rectangle((6, 3, 10, 14), fill=TR_M)
    d.rectangle((6, 3, 8, 14), fill=TR_L)
    d.rectangle((6, 3, 10, 4), fill=ST_H)
    d.rectangle((7, 2, 9, 2), fill=ST_M)

    # Stone foundation + cream plaster bakery walls
    d.rectangle((4, 16, 26, 27), fill=PL_M)
    d.rectangle((4, 16, 15, 27), fill=PL_L)
    d.rectangle((21, 16, 26, 27), fill=PL_D)
    d.rectangle((4, 24, 26, 27), fill=ST_M)
    d.line((4, 24, 26, 24), fill=ST_H)
    # Timber framing
    for x in (4, 12, 20, 26):
        d.line((x, 16, x, 24), fill=WD_M)
    d.line((4, 16, 26, 16), fill=WD_D)

    # Domed outdoor bread oven attached on right side
    d.pieslice((19, 17, 29, 27), 180, 360, fill=TR_M)
    d.rectangle((20, 22, 28, 27), fill=ST_M)
    d.rectangle((22, 22, 26, 25), fill=DOOR)
    d.rectangle((23, 23, 25, 25), fill=(248, 146, 48, 255))
    d.point((24, 23), fill=GD_L)

    # Arched door & glowing bakery window
    d.rectangle((13, 21, 17, 27), fill=DOOR)
    d.rectangle((14, 22, 16, 27), fill=WD_M)
    d.rectangle((6, 18, 10, 21), fill=WD_D)
    d.rectangle((7, 19, 9, 20), fill=GD_M)
    d.point((7, 19), fill=GD_L)
    # Little golden bread loaves displayed on shelf
    d.line((6, 22, 11, 22), fill=WD_D)
    d.rectangle((6, 21, 8, 21), fill=TH_L)
    d.rectangle((9, 21, 10, 21), fill=TH_M)

    # Warm terracotta pitched roof
    d.polygon([(2, 17), (14, 7), (16, 7), (28, 17)], fill=TR_M)
    d.polygon([(2, 17), (14, 7), (15, 17)], fill=TR_L)
    d.polygon([(17, 17), (16, 7), (28, 17)], fill=TR_D)
    for y in (10, 13, 16):
        span = (y - 6) + 2
        d.line((max(3, 14 - span), y, min(27, 16 + span), y), fill=TR_D)
    d.line((14, 7, 16, 7), fill=WD_D)
    d.line((2, 17, 28, 17), fill=WD_D)
    return composite_shadow(add_outline(img), (3, 25, 30, 30))


def draw_woodshed() -> Image.Image:
    img, d = new_canvas(32, 16)
    # Open-front timber posts
    for px in (3, 27):
        d.rectangle((px, 6, px + 1, 13), fill=WD_D)
        d.line((px, 6, px, 13), fill=WD_L)
    # Slanted timber back wall & dark interior
    d.rectangle((4, 6, 26, 13), fill=DOOR)
    d.rectangle((5, 7, 26, 13), fill=WD_D)

    # Stacked split firewood rows inside the shed
    for row_y in (9, 11):
        for lx in range(6, 21, 3):
            d.rectangle((lx, row_y, lx + 2, row_y + 1), fill=WD_M)
            d.point((lx, row_y), fill=WD_H)
            d.point((lx + 2, row_y + 1), fill=WD_D)
    # Chopping block + ember-orange wedge accent on right
    d.rectangle((22, 10, 26, 13), fill=WD_M)
    d.rectangle((22, 9, 26, 10), fill=WD_H)
    d.point((24, 8), fill=ST_H)
    d.line((24, 6, 25, 8), fill=WD_L)

    # Pitched cedar-gold lean-to roof
    d.rectangle((2, 2, 29, 6), fill=TH_D)
    d.rectangle((2, 2, 29, 4), fill=TH_M)
    d.line((2, 2, 29, 2), fill=TH_L)
    d.line((2, 6, 29, 6), fill=WD_D)
    return composite_shadow(add_outline(img), (2, 12, 30, 15))


def draw_storage() -> Image.Image:
    img, d = new_canvas(32, 16)
    # Stone lower walls + timber upper
    d.rectangle((3, 7, 28, 13), fill=ST_M)
    d.rectangle((3, 7, 15, 13), fill=ST_L)
    d.rectangle((23, 7, 28, 13), fill=ST_D)
    # Wide double barn door
    d.rectangle((12, 8, 19, 13), fill=DOOR)
    d.rectangle((13, 9, 18, 13), fill=WD_M)
    d.line((15, 9, 15, 13), fill=WD_D)
    # Supply barrels/crates on right
    d.rectangle((22, 10, 24, 13), fill=WD_H)
    d.line((22, 11, 24, 11), fill=WD_D)
    d.rectangle((25, 11, 27, 13), fill=WD_L)
    # Terracotta barn roof
    d.rectangle((2, 2, 29, 7), fill=TR_M)
    d.rectangle((2, 2, 29, 4), fill=TR_L)
    d.line((2, 7, 29, 7), fill=TR_D)
    d.line((2, 2, 29, 2), fill=WD_D)
    return composite_shadow(add_outline(img), (2, 12, 30, 15))


def draw_gatherer() -> Image.Image:
    img, d = new_canvas(16, 16)
    # Small timber wall
    d.rectangle((3, 8, 12, 13), fill=WD_M)
    d.rectangle((3, 8, 7, 13), fill=WD_L)
    d.rectangle((6, 9, 9, 13), fill=DOOR)
    # Mossy shingled roof
    d.polygon([(1, 8), (7, 2), (8, 2), (14, 8)], fill=MS_M)
    d.polygon([(1, 8), (7, 2), (8, 8)], fill=MS_L)
    d.polygon([(9, 8), (8, 2), (14, 8)], fill=MS_D)
    # Crimson berry basket outside
    d.rectangle((10, 11, 13, 13), fill=WD_H)
    d.point((11, 11), fill=RD_M)
    d.point((12, 11), fill=RD_L)
    d.point((11, 10), fill=RD_D)
    return composite_shadow(add_outline(img), (2, 12, 14, 15))


def draw_stone_path() -> Image.Image:
    img, d = new_canvas(16, 16)
    # Warm earthy mortar base
    d.rectangle((0, 0, 15, 15), fill=DT_D)
    stones = [
        (1, 1, 6, 5, ST_L),
        (8, 1, 14, 4, ST_M),
        (1, 7, 4, 11, ST_M),
        (6, 6, 11, 10, ST_L),
        (12, 6, 14, 11, ST_H),
        (1, 12, 7, 14, ST_H),
        (9, 12, 14, 14, ST_M),
    ]
    for x0, y0, x1, y1, color in stones:
        d.rectangle((x0, y0, x1, y1), fill=color)
        d.line((x0, y0, x1, y0), fill=ST_H)
        d.line((x0, y1, x1, y1), fill=ST_D)
    return img


def draw_construction_site(w: int, h: int) -> Image.Image:
    img, d = new_canvas(w, h)
    # Cleared earth foundation
    d.rectangle((2, 2, w - 3, h - 3), fill=DT_M)
    d.rectangle((3, 3, w - 4, h - 4), fill=DT_L)
    # Subtle stippled dirt patches
    for y in range(4, h - 4, 4):
        for x in range(4, w - 4, 5):
            d.point((x, y), fill=DT_D)
    # Corner timber stakes & rope
    for cx, cy in ((2, 2), (w - 4, 2), (2, h - 4), (w - 4, h - 4)):
        d.rectangle((cx, cy, cx + 1, cy + 1), fill=WD_D)
        d.point((cx, cy), fill=WD_H)
    d.rectangle((2, 2, w - 3, h - 3), outline=WD_M)
    # Stacked lumber beams in center
    d.rectangle((5, h // 2 - 2, w - 6, h // 2), fill=WD_L)
    d.line((5, h // 2, w - 6, h // 2), fill=WD_D)
    if h >= 24:
        d.rectangle((6, h // 2 + 2, w - 8, h // 2 + 4), fill=WD_M)
        d.line((6, h // 2 + 2, w - 8, h // 2 + 2), fill=WD_H)
    return add_outline(img)


def main() -> None:
    atlas = Image.new("RGBA", (160, 96), (0, 0, 0, 0))
    entries = [
        (0, 0, draw_keep()),
        (32, 0, draw_cottage()),
        (64, 0, draw_woodcutter()),
        (96, 0, draw_quarry()),
        (0, 32, draw_farm()),
        (32, 32, draw_storage()),
        (64, 32, draw_gatherer()),
        (80, 32, draw_stone_path()),
        (96, 32, draw_construction_site(32, 32)),
        (32, 48, draw_construction_site(32, 16)),
        (64, 48, draw_construction_site(16, 16)),
        (0, 64, draw_bakery()),
        (32, 64, draw_woodshed()),
        (64, 64, draw_farm_fallow()),
        (96, 64, draw_farm_planted()),
        (128, 64, draw_farm_ripe()),
    ]
    for x, y, sprite in entries:
        atlas.paste(sprite, (x, y))

    out_path = Path(__file__).resolve().parent.parent / "assets" / "sprites" / "buildings_atlas.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(out_path)
    print(f"Generated {out_path} ({atlas.size[0]}x{atlas.size[1]})")


if __name__ == "__main__":
    main()
