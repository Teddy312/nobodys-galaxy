"""Lays the pictures out on labelled sheets for a phone screen.

  python3 tools/world_art/sheets.py PICTURES OUT
"""
import sys
from PIL import Image, ImageDraw, ImageFont

src, out = sys.argv[1], sys.argv[2]
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
TILE, BAR, HEAD = 540, 56, 110


def sheet(file, title, items, cols=2, wide=None):
    rows = (len(items) + cols - 1) // cols
    width = cols * TILE
    top = Image.open(f"{src}/{wide[0]}.png") if wide else None
    tall = 0 if top is None else top.height * width // top.width + BAR
    page = Image.new("RGB", (width, HEAD + tall + rows * (TILE + BAR)), (7, 9, 22))
    draw = ImageDraw.Draw(page)
    draw.text((width // 2, HEAD // 2), title, font=ImageFont.truetype(BOLD, 44), fill=(255, 210, 140), anchor="mm")
    label = ImageFont.truetype(BOLD, 30 if cols < 3 else 28)
    if top is not None:
        page.paste(top.resize((width, tall - BAR), Image.LANCZOS), (0, HEAD))
        draw.text((width // 2, HEAD + tall - BAR // 2), wide[1], font=label, fill=(230, 235, 255), anchor="mm")
    for i, (name, text) in enumerate(items):
        in_row = min(cols, len(items) - i // cols * cols)
        x = i % cols * TILE + (cols - in_row) * TILE // 2
        y = HEAD + tall + i // cols * (TILE + BAR)
        page.paste(Image.open(f"{src}/{name}.png").resize((TILE, TILE), Image.LANCZOS), (x, y))
        draw.text((x + TILE // 2, y + TILE + BAR // 2 - 4), text, font=label, fill=(230, 235, 255), anchor="mm")
    page.save(f"{out}/{file}.png", optimize=True)


sheet("1-planets", "PLANETS", [("barren", "Barren rock"), ("desert", "Desert"), ("ocean", "Ocean"),
    ("earthlike", "Earth-like"), ("ice", "Ice"), ("lava", "Lava"), ("toxic", "Toxic clouds")])
sheet("2-giants-and-moons", "GIANTS AND MOONS", [("gas", "Gas giant"), ("icegiant", "Ice giant"),
    ("ringed", "Ringed giant"), ("moon-ice", "Ice moon"), ("moon-volcanic", "Volcanic moon"), ("moon-cratered", "Cratered moon")])
sheet("3-belt-and-far-out", "BELT AND FAR-OUT WORLDS", [("shattered", "Shattered world"), ("nightglow", "Night-glow world"),
    ("eye", "Eye world (one face to its sun)")], wide=("belt", "Asteroid belt"))
sheet("4-sol-planets", "SOL: PLANETS", [("sol-mercury", "Mercury"), ("sol-venus", "Venus"), ("sol-earth", "Earth"),
    ("sol-mars", "Mars"), ("sol-jupiter", "Jupiter"), ("sol-saturn", "Saturn"), ("sol-uranus", "Uranus"), ("sol-neptune", "Neptune")])
sheet("5-sol-moons", "SOL: MOONS", [("sol-" + n.lower(), n) for n in ["Luna", "Phobos", "Deimos", "Io", "Europa",
    "Ganymede", "Callisto", "Titan", "Enceladus", "Rhea", "Titania", "Oberon", "Triton"]], cols=3)

# The one choice about the finish: the same three worlds, smooth on the left, pixel on the right.
sheet("6-smooth-or-pixel", "SMOOTH (left) OR PIXEL (right)", [("barren", "Barren, smooth"), ("barren-pixel", "Barren, pixel"),
    ("earthlike", "Earth-like, smooth"), ("earthlike-pixel", "Earth-like, pixel"), ("gas", "Gas giant, smooth"), ("gas-pixel", "Gas giant, pixel")])
