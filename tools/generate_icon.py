"""Generate the 64x64 pixel-art crest icon for Valdorn (16x16 grid upscaled 4x)."""

from pathlib import Path
from PIL import Image

# Warm medieval pixel-art palette
PALETTE = {
    ".": (0, 0, 0, 0),          # transparent
    "k": (28, 24, 29, 255),     # dark outline / slate
    "s": (138, 134, 128, 255),  # stone gray
    "l": (176, 171, 162, 255),  # light stone highlight
    "d": (86, 82, 82, 255),     # shaded stone
    "w": (122, 78, 45, 255),    # warm timber brown
    "t": (161, 108, 63, 255),   # timber highlight
    "g": (214, 176, 92, 255),   # parchment gold
    "r": (158, 52, 48, 255),    # muted crimson banner
    "c": (196, 74, 66, 255),    # crimson highlight
    "f": (67, 112, 62, 255),    # forest green
    "h": (98, 148, 76, 255),    # moss / grass highlight
    "b": (42, 34, 32, 255),     # deep doorway shadow
}

# 16x16 medieval keep emblem on a soft forest mound with crimson pennant
GRID = [
    ".......krrk.....",
    ".......kcck.....",
    ".......krrk.....",
    ".......k..k.....",
    "..kk..kk..kk..kk",
    "..klkklkllklkklk",
    "..klsldslssdsldk",
    "..klsldkbbkdlsdk",
    "...klsldssdsldk.",
    "...klsldkssdsdk.",
    "...klsskggkssdk.",
    "...kldsktwksddk.",
    "..kklssktwksddkk",
    ".khhklskbbksldhk",
    ".kffksssssssskfk",
    "..kkkkkkkkkkkk..",
]


def main() -> None:
    assert len(GRID) == 16 and all(len(row) == 16 for row in GRID), "Grid must be 16x16"

    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    pixels = img.load()
    for y, row in enumerate(GRID):
        for x, ch in enumerate(row):
            pixels[x, y] = PALETTE[ch]

    upscaled = img.resize((64, 64), Image.Resampling.NEAREST)
    out_path = Path(__file__).resolve().parent.parent / "assets" / "sprites" / "icon.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    upscaled.save(out_path)
    print(f"Generated {out_path} ({upscaled.size[0]}x{upscaled.size[1]})")


if __name__ == "__main__":
    main()
