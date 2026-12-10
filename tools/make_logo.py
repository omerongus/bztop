"""Draws the BZTOP logo for the README (docs/media/logo.png).

BZTOP = a nod to Battlezone, to ZZ Top, and to the game being seen from the
top. The "O" is a radar scope looking straight down at a hovertank, drawn by
the graphics skill in blue. Phosphor-green stencil letters with scanlines, an
amber hazard strip and a field-console tagline, like the game's menus.

    python tools/make_logo.py [-o docs/media/logo.png]

Needs numpy, scipy, pillow and shapely 2.1+ (the graphics skill).
"""
import argparse
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / '.claude/skills/graphics/scripts'))
from sfgfx.pixel import ART, Pixelizer, frame  # noqa: E402
from sfgfx.units import UNITS  # noqa: E402

TITLE_FONT = ROOT / 'assets/fonts/IBMPlexSansCondensed-Bold.ttf'
MONO_FONT = ROOT / 'assets/fonts/IBMPlexMono-Medium.ttf'
W, H = 1600, 560
BG = (7, 11, 9)
PANEL = (12, 18, 15)
BEZEL = (46, 58, 50)
GREEN = (98, 240, 140)
GREEN_DIM = (40, 120, 70)
AMBER = (240, 176, 48)
AMBER_DARK = (40, 30, 8)


def tank(heading_deg, scale):
    """The Light Tank seen from above, in blue: hull and turret stacked on their shared centre."""
    _, hull_fn, top_fn, _ = UNITS['light']
    layers = []
    for fn in (hull_fn, top_fn):
        if fn is None:
            continue
        rgba, _ = frame(Pixelizer(fn(), ART).at(heading_deg), 'blue')
        layers.append(Image.fromarray(rgba, 'RGBA'))
    size = max(img.width for img in layers)
    out = Image.new('RGBA', (size, size))
    for img in layers:
        out.alpha_composite(img, ((size - img.width) // 2, (size - img.height) // 2))
    out = out.crop(out.getbbox())
    return out.resize((out.width * scale, out.height * scale), Image.NEAREST)


def stencil_text(text, font, fill):
    """Text with a stencil bridge cut across it and a scanline every fourth row."""
    box = font.getbbox(text)
    img = Image.new('RGBA', (box[2] - box[0] + 8, box[3] + 8))
    d = ImageDraw.Draw(img)
    d.text((4 - box[0], 4), text, font=font, fill=fill)
    a = np.array(img)
    top, bottom = box[1] + 4, box[3] + 4
    cut = int(top + (bottom - top) * 0.56)
    a[cut:cut + max(4, (bottom - top) // 26), :, 3] = 0             # the stencil bridge
    a[top::4, :, :3] = (a[top::4, :, :3] * 0.72).astype(np.uint8)   # scanlines
    return Image.fromarray(a, 'RGBA')


def glow(img, radius, strength):
    """A soft phosphor bloom under `img`."""
    halo = img.filter(ImageFilter.GaussianBlur(radius))
    a = np.array(halo).astype(float)
    a[..., 3] *= strength
    out = Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')
    out.alpha_composite(img)
    return out


def scope(d, scale_tank):
    """The radar scope that stands in for the O: rings, crosshair, a sweep and the tank."""
    img = Image.new('RGBA', (d, d))
    draw = ImageDraw.Draw(img)
    c = d / 2
    r = d / 2 - 6
    sweep = Image.new('L', (d, d))
    sd = ImageDraw.Draw(sweep)
    for k in range(60):  # the sweep fades out behind its leading edge
        a0 = -50 - k * 1.2
        sd.pieslice((c - r, c - r, c + r, c + r), a0 - 1.2, a0, fill=int(110 * (1 - k / 60)))
    tint = Image.new('RGBA', (d, d), GREEN + (0,))
    tint.putalpha(sweep)
    img.alpha_composite(tint)
    for k, w in ((1.0, 14), (0.66, 3), (0.33, 3)):
        rr = r * k - (w // 2 if k == 1.0 else 0)
        draw.ellipse((c - rr, c - rr, c + rr, c + rr), outline=GREEN if k == 1.0 else GREEN_DIM, width=w)
    draw.line((c - r + 14, c, c + r - 14, c), fill=GREEN_DIM, width=2)
    draw.line((c, c - r + 14, c, c + r - 14), fill=GREEN_DIM, width=2)
    for k in range(0, 360, 30):  # bezel ticks
        a = math.radians(k)
        draw.line((c + math.cos(a) * (r - 26), c + math.sin(a) * (r - 26), c + math.cos(a) * (r - 14), c + math.sin(a) * (r - 14)), fill=GREEN, width=3)
    t = tank(-40, scale_tank)
    img.alpha_composite(t, (int(c - t.width / 2), int(c - t.height / 2)))
    for x, y in ((0.62, 0.30), (0.30, 0.70)):  # two contacts on the scope
        draw.ellipse((d * x - 6, d * y - 6, d * x + 6, d * y + 6), fill=AMBER)
    return img


def hazard(w, h):
    img = Image.new('RGBA', (w, h), AMBER_DARK + (255,))
    d = ImageDraw.Draw(img)
    for x in range(-h, w + h, 34):
        d.polygon([(x, h), (x + 17, h), (x + 17 + h, 0), (x + h, 0)], fill=AMBER)
    return img


def brackets(draw, box, color, length=34, width=5):
    x0, y0, x1, y1 = box
    for (x, y, dx, dy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        draw.line((x, y, x + dx * length, y), fill=color, width=width)
        draw.line((x, y, x, y + dy * length), fill=color, width=width)


def logo():
    img = Image.new('RGBA', (W, H), BG + (255,))
    draw = ImageDraw.Draw(img)
    draw.rectangle((24, 24, W - 25, H - 25), fill=PANEL, outline=BEZEL, width=3)
    brackets(draw, (24, 24, W - 25, H - 25), GREEN, 46, 6)
    for x, y in ((44, 44), (W - 45, 44), (44, H - 45), (W - 45, H - 45)):  # rivets
        draw.ellipse((x - 5, y - 5, x + 5, y + 5), fill=BEZEL)

    font = ImageFont.truetype(str(TITLE_FONT), 300)
    left, right = stencil_text('BZT', font, GREEN), stencil_text('P', font, GREEN)
    cap = font.getbbox('B')
    cap_h = cap[3] - cap[1]
    d = int(cap_h * 1.08)
    o = scope(d, 4)
    gap = 10
    total = left.width + gap + d + gap + right.width
    x = (W - total) // 2
    baseline_top = 70
    word = Image.new('RGBA', (W, H))
    word.alpha_composite(left, (x, baseline_top))
    word.alpha_composite(o, (x + left.width + gap, baseline_top + cap[1] + 4 - (d - cap_h) // 2))
    word.alpha_composite(right, (x + left.width + gap + d + gap, baseline_top))
    img.alpha_composite(glow(word, 14, 0.55))

    strip_y = baseline_top + cap[3] + 30
    strip = hazard(total, 22)
    img.alpha_composite(strip, (x, strip_y))

    mono = ImageFont.truetype(str(MONO_FONT), 34)
    tag = 'HOVERTANK COMMAND  ·  SEEN FROM THE TOP  ·  SCRAP IS WAR'
    tw = draw.textlength(tag, font=mono)
    draw.text(((W - tw) / 2, strip_y + 44), tag, font=mono, fill=AMBER)
    return img.convert('RGB')


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument('-o', '--out', type=Path, default=ROOT / 'docs/media/logo.png')
    args = ap.parse_args()
    args.out.parent.mkdir(parents=True, exist_ok=True)
    logo().save(args.out, optimize=True)
    print(args.out)


if __name__ == '__main__':
    main()
