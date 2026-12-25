"""Generate Valdorn's vibrant hue-shifted medieval villager sprite atlas (48x128 RGBA).

Layout: 3 columns x 8 rows of 16x16 frames.
Rows (by job):
  0: IDLE         (cream linen settler)
  1: BUILDER      (golden-ochre tunic + tiny hammer)
  2: WOODCUTTER   (forest-green tunic + wood axe)
  3: MINER        (slate-blue tunic + pickaxe)
  4: GATHERER     (berry-crimson tunic + woven basket/pouch)
  5: FARMER       (straw hat + wheat-gold tunic)
  6: BAKER        (cream apron tunic + white toque + bread peel)
  7: WOODSPLITTER (burnt-amber tunic + fur winter cap + splitting maul)
Columns (by animation frame):
  0: Idle stance
  1: Walk A (left foot forward)
  2: Walk B (right foot forward)
"""

from pathlib import Path
from PIL import Image, ImageDraw

TILE = 16
COLS = 3
ROWS = 8

OUTLINE = (34, 28, 42, 255)
SHADOW = (28, 32, 48, 92)

SKIN_L = (248, 212, 178, 255)
SKIN_M = (228, 182, 144, 255)
HAIR_D = (88, 52, 32, 255)
HAIR_M = (132, 78, 42, 255)
BOOTS = (74, 48, 34, 255)
BELT = (92, 58, 34, 255)
WOOD = (156, 98, 52, 255)
STEEL = (196, 206, 218, 255)
STEEL_D = (120, 132, 150, 255)
STRAW_L = (246, 216, 102, 255)
STRAW_D = (196, 152, 58, 255)
BERRY = (224, 58, 64, 255)

JOBS = [
    # (name, tunic_light, tunic_mid, tunic_dark, hat_color, tool)
    ("idle",       (236, 224, 198, 255), (206, 190, 160, 255), (164, 148, 122, 255), None, None),
    ("builder",    (244, 196, 78, 255),  (210, 154, 48, 255),  (164, 112, 32, 255),  (176, 122, 42, 255), "hammer"),
    ("woodcutter", (112, 178, 86, 255),  (68, 132, 62, 255),   (44, 92, 46, 255),    (138, 66, 48, 255),  "axe"),
    ("miner",      (116, 164, 214, 255), (68, 112, 164, 255),  (44, 76, 120, 255),   (112, 122, 142, 255), "pickaxe"),
    ("gatherer",   (232, 92, 92, 255),   (186, 54, 58, 255),   (136, 34, 42, 255),   (104, 158, 74, 255), "pouch"),
    ("farmer",       (228, 196, 98, 255),  (186, 152, 62, 255),  (142, 110, 40, 255),  "straw",  None),
    ("baker",        (252, 248, 236, 255), (232, 224, 206, 255), (192, 180, 158, 255), "toque",  "peel"),
    ("woodsplitter", (232, 132, 72, 255),  (186, 88, 42, 255),   (132, 56, 28, 255),   "furcap", "maul"),
]


def add_outline(img: Image.Image) -> Image.Image:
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


def draw_villager(
    tunic_l: tuple[int, int, int, int],
    tunic_m: tuple[int, int, int, int],
    tunic_d: tuple[int, int, int, int],
    hat_color: object,
    tool: str | None,
    frame: int,
) -> Image.Image:
    img = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Subtle bounce on walk frames
    bob = -1 if frame in (1, 2) else 0

    # Legs / boots
    if frame == 0:
        d.rectangle((6, 12, 7, 13), fill=BOOTS)
        d.rectangle((8, 12, 9, 13), fill=BOOTS)
    elif frame == 1:
        d.rectangle((5, 11, 6, 13), fill=BOOTS)
        d.rectangle((9, 12, 10, 13), fill=BOOTS)
    else:
        d.rectangle((5, 12, 6, 13), fill=BOOTS)
        d.rectangle((9, 11, 10, 13), fill=BOOTS)

    # Torso tunic
    d.rectangle((5, 7 + bob, 10, 11 + bob), fill=tunic_m)
    d.rectangle((5, 7 + bob, 7, 10 + bob), fill=tunic_l)
    d.rectangle((9, 7 + bob, 10, 11 + bob), fill=tunic_d)
    d.line((5, 10 + bob, 10, 10 + bob), fill=BELT)
    d.point((7, 10 + bob), fill=STRAW_L)

    # Arms + hands swinging on walk frames
    left_arm_y = 8 + bob + (-1 if frame == 2 else 0)
    right_arm_y = 8 + bob + (-1 if frame == 1 else 0)
    d.rectangle((4, left_arm_y, 4, left_arm_y + 2), fill=tunic_l)
    d.point((4, left_arm_y + 2), fill=SKIN_M)
    d.rectangle((11, right_arm_y, 11, right_arm_y + 2), fill=tunic_d)
    d.point((11, right_arm_y + 2), fill=SKIN_M)

    # Head
    d.rectangle((6, 3 + bob, 9, 6 + bob), fill=SKIN_M)
    d.rectangle((6, 3 + bob, 8, 5 + bob), fill=SKIN_L)
    # Eyes (facing slightly forward/right)
    d.point((7, 5 + bob), fill=OUTLINE)
    d.point((9, 5 + bob), fill=OUTLINE)

    # Hair or hat
    if hat_color == "straw":
        d.rectangle((4, 3 + bob, 11, 3 + bob), fill=STRAW_D)
        d.rectangle((5, 2 + bob, 10, 2 + bob), fill=STRAW_L)
        d.rectangle((6, 1 + bob, 9, 1 + bob), fill=STRAW_D)
    elif hat_color == "toque":
        d.rectangle((5, 3 + bob, 10, 3 + bob), fill=(214, 208, 196, 255))
        d.rectangle((4, 2 + bob, 11, 2 + bob), fill=(252, 250, 244, 255))
        d.rectangle((5, 1 + bob, 10, 1 + bob), fill=(248, 244, 236, 255))
    elif hat_color == "furcap":
        d.rectangle((5, 2 + bob, 10, 3 + bob), fill=(116, 62, 42, 255))
        d.rectangle((6, 1 + bob, 9, 1 + bob), fill=(154, 86, 52, 255))
        d.line((5, 3 + bob, 10, 3 + bob), fill=(228, 214, 192, 255))
    elif hat_color is not None:
        d.rectangle((5, 2 + bob, 10, 3 + bob), fill=hat_color)
        d.rectangle((6, 1 + bob, 9, 2 + bob), fill=hat_color)
        d.line((5, 3 + bob, 10, 3 + bob), fill=tunic_d)
    else:
        d.rectangle((6, 2 + bob, 9, 3 + bob), fill=HAIR_M)
        d.point((9, 3 + bob), fill=HAIR_D)
        d.point((6, 4 + bob), fill=HAIR_D)

    # Job tool accent on right side
    if tool == "hammer":
        d.line((12, 6 + bob, 12, 10 + bob), fill=WOOD)
        d.rectangle((11, 5 + bob, 13, 6 + bob), fill=STEEL)
        d.point((13, 6 + bob), fill=STEEL_D)
    elif tool == "axe":
        d.line((12, 5 + bob, 12, 10 + bob), fill=WOOD)
        d.rectangle((13, 5 + bob, 14, 7 + bob), fill=STEEL)
        d.point((13, 7 + bob), fill=STEEL_D)
    elif tool == "pickaxe":
        d.line((12, 6 + bob, 12, 10 + bob), fill=WOOD)
        d.line((11, 5 + bob, 14, 5 + bob), fill=STEEL)
        d.point((14, 6 + bob), fill=STEEL_D)
    elif tool == "pouch":
        d.rectangle((11, 9 + bob, 13, 11 + bob), fill=WOOD)
        d.point((12, 9 + bob), fill=BERRY)
    elif tool == "peel":
        d.line((12, 6 + bob, 12, 11 + bob), fill=WOOD)
        d.rectangle((11, 4 + bob, 13, 6 + bob), fill=STRAW_L)
        d.point((12, 5 + bob), fill=(192, 122, 52, 255))
    elif tool == "maul":
        d.line((12, 5 + bob, 12, 11 + bob), fill=WOOD)
        d.rectangle((11, 4 + bob, 14, 6 + bob), fill=STEEL)
        d.rectangle((13, 5 + bob, 14, 6 + bob), fill=STEEL_D)

    outlined = add_outline(img)
    base = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    bd = ImageDraw.Draw(base)
    bd.ellipse((4, 12, 11, 15), fill=SHADOW)
    return Image.alpha_composite(base, outlined)


def main() -> None:
    atlas = Image.new("RGBA", (COLS * TILE, ROWS * TILE), (0, 0, 0, 0))
    for row_idx, (_, tl, tm, td, hat, tool) in enumerate(JOBS):
        for col_idx in range(COLS):
            sprite = draw_villager(tl, tm, td, hat, tool, col_idx)
            atlas.paste(sprite, (col_idx * TILE, row_idx * TILE))

    out_path = Path(__file__).resolve().parent.parent / "assets" / "sprites" / "villagers_atlas.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(out_path)
    print(f"Generated {out_path} ({atlas.size[0]}x{atlas.size[1]})")


if __name__ == "__main__":
    main()
