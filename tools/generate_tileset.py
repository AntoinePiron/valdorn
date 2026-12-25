"""Generate Valdorn's seasonal 16x16 medieval pixel-art terrain tilesets (64x48, 4x3 grid).

Outputs:
- assets/tilesets/terrain_tileset.png (Spring — default)
- assets/tilesets/terrain_summer.png
- assets/tilesets/terrain_autumn.png
- assets/tilesets/terrain_winter.png
"""

from pathlib import Path
from PIL import Image

TILE = 16
COLS = 4
ROWS = 3

# Vibrant hue-shifted medieval pixel-art Spring palette (baseline)
# Sunlit highlights shift toward warm yellow; shadows shift toward cool teal/indigo-brown.
SPRING_PALETTE = {
    ".": (0, 0, 0, 0),          # transparent
    "k": (34, 28, 42, 255),     # deep plum-slate outline (softer than charcoal black)
    # Grass & spring meadow greens
    "g0": (76, 138, 68, 255),   # cool meadow shadow
    "g1": (106, 174, 78, 255),  # vibrant spring grass
    "g2": (134, 198, 86, 255),  # sunlit grass
    "g3": (168, 220, 102, 255), # golden-green blade highlight
    # Fertile central clearing greens
    "f0": (96, 158, 72, 255),
    "f1": (124, 188, 84, 255),
    "f2": (152, 212, 96, 255),
    # Flowers & pebbles
    "fl": (248, 206, 76, 255),  # goldenrod blossom
    "cr": (255, 248, 224, 255), # warm ivory blossom
    "bl": (110, 182, 242, 255), # sky-blue wildflower
    "pe": (176, 174, 168, 255), # bright river pebble
    # Water (lively cerulean-azure)
    "w0": (42, 110, 168, 255),  # deep cerulean
    "w1": (58, 142, 198, 255),  # clear azure water
    "w2": (98, 186, 228, 255),  # sunlit ripple
    "w3": (186, 238, 252, 255), # sparkling crest glint
    # Riverbank / golden sand
    "e0": (168, 126, 76, 255),  # damp warm sand
    "e1": (204, 162, 102, 255), # golden loam
    "e2": (228, 194, 130, 255), # sunlit sand
    "e3": (244, 218, 158, 255), # warm sand highlight
    # Trees (teal-shifted shadows, golden sunlit tips)
    "p0": (32, 76, 62, 255),    # pine deep teal shadow
    "p1": (48, 112, 74, 255),   # pine rich mid
    "p2": (74, 148, 82, 255),   # pine warm highlight
    "p3": (122, 188, 96, 255),  # pine sunlit tip
    "o0": (46, 94, 52, 255),    # oak deep cool shadow
    "o1": (74, 138, 60, 255),   # oak vibrant mid
    "o2": (116, 178, 72, 255),  # oak warm highlight
    "o3": (164, 214, 92, 255),  # oak sunlit tip
    "t0": (108, 60, 32, 255),   # rich chestnut shadow
    "t1": (152, 90, 46, 255),   # warm timber bark
    "t2": (194, 128, 68, 255),  # sunlit bark highlight
    # Stone deposit (cool blue-slate shadows, warm stone highlights)
    "s0": (74, 82, 98, 255),    # cool crevice slate
    "s1": (112, 122, 138, 255), # shaded stone
    "s2": (164, 170, 178, 255), # mid limestone
    "s3": (208, 210, 206, 255), # sunlit stone
    "s4": (238, 236, 226, 255), # crisp warm edge highlight
    # Berries (vivid ruby-scarlet)
    "r0": (158, 30, 44, 255),   # deep ruby shade
    "r1": (220, 52, 58, 255),   # vivid crimson berry
    "r2": (255, 120, 96, 255),  # glossy berry highlight
    # Ground shadow (cool translucent indigo)
    "sh": (28, 32, 48, 85),
}

SUMMER_PALETTE = {
    **SPRING_PALETTE,
    # Sun-drenched deeper lush meadows with warm golden tips
    "g0": (62, 126, 56, 255),
    "g1": (94, 166, 62, 255),
    "g2": (128, 194, 72, 255),
    "g3": (182, 224, 92, 255),
    "f0": (84, 152, 58, 255),
    "f1": (118, 184, 68, 255),
    "f2": (158, 212, 82, 255),
    "fl": (255, 212, 56, 255),
    "cr": (255, 242, 198, 255),
    "bl": (92, 192, 250, 255),
    "w0": (34, 108, 172, 255),
    "w1": (48, 148, 208, 255),
    "w2": (96, 198, 238, 255),
    "w3": (212, 248, 255, 255),
    "e0": (176, 134, 72, 255),
    "e1": (216, 176, 106, 255),
    "e2": (238, 208, 136, 255),
    "e3": (252, 232, 168, 255),
    "p0": (26, 70, 56, 255),
    "p1": (42, 108, 66, 255),
    "p2": (68, 146, 72, 255),
    "p3": (124, 190, 82, 255),
    "o0": (38, 88, 44, 255),
    "o1": (68, 138, 48, 255),
    "o2": (118, 184, 60, 255),
    "o3": (182, 222, 84, 255),
    "r0": (168, 22, 38, 255),
    "r1": (236, 46, 52, 255),
    "r2": (255, 134, 96, 255),
}

AUTUMN_PALETTE = {
    **SPRING_PALETTE,
    # Warm golden-ochre meadow grass
    "g0": (126, 114, 52, 255),
    "g1": (164, 142, 62, 255),
    "g2": (196, 166, 74, 255),
    "g3": (224, 194, 94, 255),
    "f0": (140, 128, 56, 255),
    "f1": (176, 152, 68, 255),
    "f2": (208, 178, 82, 255),
    # Fallen copper/amber leaves replace spring flowers
    "fl": (228, 108, 44, 255),
    "cr": (244, 168, 68, 255),
    "bl": (186, 74, 52, 255),
    # Crisp slate-blue autumn water
    "w0": (40, 88, 134, 255),
    "w1": (58, 116, 164, 255),
    "w2": (98, 154, 198, 255),
    "w3": (184, 218, 238, 255),
    # Russet-sand riverbanks
    "e0": (148, 100, 62, 255),
    "e1": (182, 128, 78, 255),
    "e2": (208, 156, 98, 255),
    "e3": (232, 184, 124, 255),
    # Evergreen pines stay deep cool teal for contrast against copper oaks
    "p0": (30, 66, 60, 255),
    "p1": (44, 96, 72, 255),
    "p2": (68, 126, 80, 255),
    "p3": (108, 156, 92, 255),
    # Copper, amber, and crimson oak foliage
    "o0": (126, 46, 36, 255),
    "o1": (184, 78, 42, 255),
    "o2": (224, 128, 48, 255),
    "o3": (246, 188, 72, 255),
    "r0": (136, 24, 38, 255),
    "r1": (206, 48, 46, 255),
    "r2": (248, 126, 72, 255),
}

WINTER_PALETTE = {
    **SPRING_PALETTE,
    # Crisp blue-white snow with cool lavender-slate shadows
    "g0": (176, 194, 216, 255),
    "g1": (208, 222, 236, 255),
    "g2": (228, 238, 248, 255),
    "g3": (248, 252, 255, 255),
    "f0": (186, 204, 224, 255),
    "f1": (216, 228, 242, 255),
    "f2": (236, 244, 252, 255),
    # Frosty snow glints & winter pebbles
    "fl": (186, 212, 236, 255),
    "cr": (252, 254, 255, 255),
    "bl": (146, 178, 212, 255),
    "pe": (144, 154, 170, 255),
    # Icy pale-cerulean water
    "w0": (54, 96, 138, 255),
    "w1": (86, 138, 178, 255),
    "w2": (142, 188, 218, 255),
    "w3": (226, 244, 255, 255),
    # Frosted sandy riverbank
    "e0": (152, 154, 166, 255),
    "e1": (182, 186, 198, 255),
    "e2": (208, 214, 226, 255),
    "e3": (236, 242, 248, 255),
    # Snow-frosted pines (cool spruce darks + crisp snow tips)
    "p0": (38, 66, 78, 255),
    "p1": (58, 96, 108, 255),
    "p2": (158, 188, 208, 255),
    "p3": (236, 246, 254, 255),
    # Snow-capped oaks & frosted bushes
    "o0": (86, 98, 118, 255),
    "o1": (122, 140, 162, 255),
    "o2": (196, 214, 232, 255),
    "o3": (244, 250, 255, 255),
    # Snow-dusted stone deposits
    "s0": (72, 84, 104, 255),
    "s1": (118, 130, 148, 255),
    "s2": (176, 186, 202, 255),
    "s3": (222, 230, 242, 255),
    "s4": (248, 252, 255, 255),
    # Muted holly/winter berries popping on snow
    "r0": (132, 28, 48, 255),
    "r1": (198, 46, 62, 255),
    "r2": (244, 130, 132, 255),
    "sh": (36, 46, 74, 80),
}

SEASON_OUTPUTS = [
    ("terrain_tileset.png", SPRING_PALETTE),
    ("terrain_summer.png", SUMMER_PALETTE),
    ("terrain_autumn.png", AUTUMN_PALETTE),
    ("terrain_winter.png", WINTER_PALETTE),
]


def make_tile(rows_of_tokens: list[list[str]], palette: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    assert len(rows_of_tokens) == TILE, f"Expected {TILE} rows, got {len(rows_of_tokens)}"
    img = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows_of_tokens):
        assert len(row) == TILE, f"Row {y}: expected {TILE} cols, got {len(row)}"
        for x, tok in enumerate(row):
            px[x, y] = palette[tok]
    return img


def from_map(lines: list[str], legend: dict[str, str], palette: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    return make_tile([[legend[ch] for ch in line] for line in lines], palette)


def build_grass_base(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {"a": "g0", "b": "g1", "c": "g2", "d": "g3"}
    return from_map([
        "bbabbbcbbaabbbcb",
        "bcbbbbbcbbbbbbbb",
        "bbbbabbbbcbabbbb",
        "abbcbbbbbbbbbbab",
        "bbbbbbabbbbcbbbb",
        "bbcbbbcbbbbbbbbb",
        "bbbbbbbbabbbbbcb",
        "bbabbbbbbbcbbbbb",
        "bbbbcbabbbbbabbb",
        "cbbbbbcbdbbbbbcb",
        "bbbbaabbbbbbcbab",
        "bbbcbbbbbbabbbbb",
        "abbbbbbcbbbbbbcb",
        "bbcbbabbbbbcbabb",
        "bbbbbbbbbabbcbcb",
        "bbabcbdbbbbbbbbb",
    ], leg, pal)


def build_grass_tufts(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {"a": "g0", "b": "g1", "c": "g2", "d": "g3"}
    return from_map([
        "bbbbcbabbbbcbbbb",
        "bbcdbbbbbbabbcbb",
        "bbbabbbdbbbbbbdb",
        "abbbbbcbbbbbcbbb",
        "bbcbbbbbbcbabbbb",
        "bbbbbabdcbbbbbcb",
        "bbcbabbcbbbbabbb",
        "bbbbbbbbbcdbbbbb",
        "bbdbbbabbbbbbbab",
        "bbcbcbabbbbcbbbb",
        "bbbbbbbbcbbbabbb",
        "abbbcdbbbbbbbcbb",
        "bbbbcbabbbdbbbbb",
        "bbabbbbbbbcbabcb",
        "bbbbcbabbbbbbbbb",
        "bbcbabbbbcbbabbb",
    ], leg, pal)


def build_grass_flowers(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {"a": "g0", "b": "g1", "c": "g2", "d": "g3", "f": "fl", "w": "cr", "u": "bl"}
    return from_map([
        "bbabbbcbbaabbbcb",
        "bcbbbbbcbbbbbbbb",
        "bbbwabbbbcbabbbb",
        "abbcbbbbbbffbbab",
        "bbbbbbabbbbcbbbb",
        "bbcbbffbbwbbbubb",
        "bbbbbbbabbbbbbcb",
        "bbabbbubbbcbbbbb",
        "bbbbcbabbbffabbb",
        "cbbbbbcbdbbbbbcb",
        "bbbbaabbbwbbcbab",
        "bbbcbbbbbbabbbbb",
        "abbfbbbcbbbbbbcb",
        "bbcbbaabbbbcbabb",
        "bbbbbbbbbabwcbcb",
        "bbabcbdbbbbbbbbb",
    ], leg, pal)


def build_grass_clover(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {"a": "g0", "b": "g1", "c": "g2", "d": "g3", "p": "pe", "s": "s1"}
    return from_map([
        "bbabbbcbbaabbbcb",
        "bcbbbbbcbbcdbbbb",
        "bbbbabbbbcbabbbb",
        "abbcbbpsbbbbbbab",
        "bbcbdbabbbbcbbbb",
        "bbcbbbcbbbbbabbb",
        "bbbbbbbbabbbpscb",
        "bbabbbbcbbcbbbbb",
        "bbbbcbabbbbbabbb",
        "cbpsbbcbdbbbbbcb",
        "bbbbaabbbbbbcbab",
        "bbbcbbcdbbabbbbb",
        "abbbbbbcbbbbbbcb",
        "bbcbbabbbpscbabb",
        "bbbbbbbbbabbcbcb",
        "bbabcbdbbbbbbbbb",
    ], leg, pal)


def build_water_a(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {"0": "w0", "1": "w1", "2": "w2", "3": "w3"}
    return from_map([
        "1110011111110111",
        "1222311101111111",
        "1111110111222111",
        "0111111111111101",
        "1111122111111111",
        "1101111111011221",
        "1111111101111110",
        "1221111111111111",
        "1111101112232111",
        "0111111111111111",
        "1112221110111101",
        "1111111111111111",
        "1011111011122111",
        "1111221111111110",
        "1111111101111221",
        "1101111111111111",
    ], leg, pal)


def build_water_b(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {"0": "w0", "1": "w1", "2": "w2", "3": "w3"}
    return from_map([
        "1101111112211111",
        "1111101111111101",
        "1221111111122111",
        "1111110111111111",
        "0111111112232110",
        "1112221111111111",
        "1111111011111111",
        "1101111111012211",
        "1111122111111111",
        "1223111111111011",
        "1111110111221111",
        "0111111111111110",
        "1111221101111221",
        "1101111111111111",
        "1111111222111011",
        "1110111111111111",
    ], leg, pal)


def build_shore(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {"0": "e0", "1": "e1", "2": "e2", "3": "e3", "g": "g1", "m": "g0"}
    return from_map([
        "1211211101211211",
        "2231121111123112",
        "1110112112111011",
        "1211111211011211",
        "0122111121111120",
        "1111201111231111",
        "1231111211112011",
        "1112111101211112",
        "2110122111112111",
        "1121111120111210",
        "0111231111121111",
        "1211110121110122",
        "1120111112311111",
        "1111212111120121",
        "1211101211111110",
        "m112111101211g11",
    ], leg, pal)


def build_fertile_grass(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {"0": "f0", "1": "f1", "2": "f2", "3": "g3"}
    return from_map([
        "1101112110011121",
        "1211111211111111",
        "1111011112101111",
        "0112111111111101",
        "1111110111121111",
        "1121112111111111",
        "1111111101111121",
        "1101111111211111",
        "1111210111110111",
        "2111112131111121",
        "1111001111112101",
        "1112111111011111",
        "0111111211111121",
        "1121101111121011",
        "1111111110112121",
        "1101213111111111",
    ], leg, pal)


def build_pine_tree(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {
        ".": ".",
        "k": "k",
        "0": "p0",
        "1": "p1",
        "2": "p2",
        "3": "p3",
        "a": "t0",
        "b": "t1",
        "c": "t2",
        "s": "sh",
    }
    return from_map([
        ".......kk.......",
        "......k32k......",
        ".....k3211k.....",
        ".....k2100k.....",
        "....k322100k....",
        "...k32110000k...",
        "....k110000k....",
        "...k32211000k...",
        "..k3211000000k..",
        ".k211000000000k.",
        "..kk10000000kk..",
        "...k21100000k...",
        "....kkkcbaak....",
        "....sskcbaas....",
        "....ssskksss....",
        ".....ssssss.....",
    ], leg, pal)


def build_oak_tree(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {
        ".": ".",
        "k": "k",
        "0": "o0",
        "1": "o1",
        "2": "o2",
        "3": "o3",
        "a": "t0",
        "b": "t1",
        "c": "t2",
        "s": "sh",
    }
    return from_map([
        ".....kkkkkk.....",
        "...kk332211kk...",
        "..k3322211000k..",
        ".k322211100000k.",
        ".k222111000000k.",
        "k32211100001000k",
        "k22111000000000k",
        "k21110000000000k",
        ".k110000000000k.",
        ".k000000000000k.",
        "..kk00kcbak0kk..",
        "....kkkcbaak....",
        ".....skcbaas....",
        "....ssskcbks....",
        "....sssskkss....",
        ".....ssssss.....",
    ], leg, pal)


def build_stone_deposit(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {
        ".": ".",
        "k": "k",
        "0": "s0",
        "1": "s1",
        "2": "s2",
        "3": "s3",
        "4": "s4",
        "g": "g1",
        "s": "sh",
    }
    return from_map([
        "................",
        "................",
        "......kkkkk.....",
        ".....k43322k....",
        "....k4322210k...",
        "...k33221100k...",
        "..kk322k1000kk..",
        ".k4332k1100221k.",
        ".k322221101210k.",
        "k33221100001000k",
        "k22110000000001k",
        "kg100000k00000gk",
        ".ks0000kk0000sk.",
        "..kssskksssssk..",
        "...ssssssssss...",
        "................",
    ], leg, pal)


def build_berry_bush(pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    leg = {
        ".": ".",
        "k": "k",
        "0": "o0",
        "1": "o1",
        "2": "o2",
        "3": "o3",
        "d": "r0",
        "r": "r1",
        "h": "r2",
        "s": "sh",
    }
    return from_map([
        "................",
        "................",
        "................",
        ".....kkkkkk.....",
        "...kk322110kk...",
        "..k322hr11000k..",
        ".k32110d01hr00k.",
        ".k21hr00000d00k.",
        "k2110d01hr00000k",
        "k1100000d001hr0k",
        "k001hr000000d00k",
        ".k000d001hr000k.",
        ".ks000000d000sk.",
        "..kkssssssskkk..",
        "...ssssssssss...",
        "................",
    ], leg, pal)


def build_atlas(palette: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    atlas = Image.new("RGBA", (COLS * TILE, ROWS * TILE), (0, 0, 0, 0))
    tiles = [
        # Row 0: Ground grass variants
        (0, 0, build_grass_base(palette)),
        (1, 0, build_grass_tufts(palette)),
        (2, 0, build_grass_flowers(palette)),
        (3, 0, build_grass_clover(palette)),
        # Row 1: Water, shore, fertile grass
        (0, 1, build_water_a(palette)),
        (1, 1, build_water_b(palette)),
        (2, 1, build_shore(palette)),
        (3, 1, build_fertile_grass(palette)),
        # Row 2: Transparent terrain features
        (0, 2, build_pine_tree(palette)),
        (1, 2, build_oak_tree(palette)),
        (2, 2, build_stone_deposit(palette)),
        (3, 2, build_berry_bush(palette)),
    ]
    for col, row, tile_img in tiles:
        atlas.paste(tile_img, (col * TILE, row * TILE))
    return atlas


def main() -> None:
    out_dir = Path(__file__).resolve().parent.parent / "assets" / "tilesets"
    out_dir.mkdir(parents=True, exist_ok=True)
    for filename, palette in SEASON_OUTPUTS:
        atlas = build_atlas(palette)
        out_path = out_dir / filename
        atlas.save(out_path)
        print(f"Generated {out_path} ({atlas.size[0]}x{atlas.size[1]})")


if __name__ == "__main__":
    main()
