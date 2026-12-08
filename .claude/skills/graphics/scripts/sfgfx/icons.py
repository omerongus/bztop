"""HUD icons. Orders are 16x16 one-colour glyphs, so the HUD can tint them. Unit icons come from the part lists."""
import numpy as np
from PIL import Image, ImageDraw

from .pixel import Pixelizer, colour, edges, scan_frame

GLYPHS = {}


def glyph(fn):
    GLYPHS[fn.__name__.strip('_')] = fn
    return fn


def chevron(d, x, y=7.5, q=4, w=2):
    for i in range(w):
        d.line([x + i, y - q, x + q + i, y, x + i, y + q], fill=1)


@glyph
def move(d):
    d.rectangle([1, 7, 10, 8], fill=1)
    d.polygon([(9, 3), (14, 7), (14, 8), (9, 12)], fill=1)


@glyph
def attack(d):
    d.ellipse([3, 3, 12, 12], outline=1)
    for a in ((7, 0, 8, 4), (7, 11, 8, 15), (0, 7, 4, 8), (11, 7, 15, 8), (7, 7, 8, 8)):
        d.rectangle(a, fill=1)


@glyph
def follow(d):
    d.rectangle([10, 5, 14, 10], outline=1)
    d.rectangle([12, 7, 12, 8], fill=1)
    chevron(d, 1, 7, 3)
    chevron(d, 5, 7, 3)


@glyph
def hold(d):
    for x in (0, 1):
        d.line([2 + x, 2, 2 + x, 13], fill=1)
        d.line([12 + x, 2, 12 + x, 13], fill=1)
    for a in ((2, 2, 5, 3), (10, 2, 13, 3), (2, 12, 5, 13), (10, 12, 13, 13), (6, 6, 9, 9)):
        d.rectangle(a, fill=1)


@glyph
def return_(d):
    d.rectangle([5, 4, 11, 5], fill=1)
    d.rectangle([11, 5, 12, 11], fill=1)
    d.rectangle([4, 11, 11, 12], fill=1)
    d.polygon([(6, 0), (6, 9), (1, 5), (1, 4)], fill=1)


@glyph
def sweep(d):
    d.arc([1, 3, 14, 16], 180, 360, fill=1)
    d.arc([2, 4, 13, 15], 180, 360, fill=1)
    d.polygon([(10, 9), (15, 9), (13, 13), (12, 13)], fill=1)
    d.rectangle([1, 9, 2, 12], fill=1)


@glyph
def rush(d):
    for x in (1, 5, 9):
        chevron(d, x, 7, 4)


@glyph
def deploy(d):
    d.rectangle([5, 5, 10, 10], outline=1)
    for p in ([(7, 0), (8, 0), (10, 3), (5, 3)], [(7, 15), (8, 15), (10, 12), (5, 12)], [(0, 7), (0, 8), (3, 10), (3, 5)], [(15, 7), (15, 8), (12, 10), (12, 5)]):
        d.polygon(p, fill=1)


@glyph
def pack(d):
    d.rectangle([5, 5, 10, 10], fill=1)
    for p in ([(5, 0), (10, 0), (8, 3), (7, 3)], [(5, 15), (10, 15), (8, 12), (7, 12)], [(0, 5), (0, 10), (3, 8), (3, 7)], [(15, 5), (15, 10), (12, 8), (12, 7)]):
        d.polygon(p, fill=1)


@glyph
def repair(d):
    d.line([3, 12, 10, 5], fill=1, width=3)
    d.ellipse([8, 1, 14, 7], fill=1)
    d.polygon([(11, 0), (15, 0), (15, 4), (12, 4), (11, 3)], fill=0)
    d.ellipse([1, 10, 5, 14], fill=1)
    d.point([3, 12], fill=0)


@glyph
def build(d):
    d.rectangle([2, 12, 13, 13], fill=1)
    d.rectangle([3, 2, 4, 12], fill=1)
    d.rectangle([3, 2, 13, 3], fill=1)
    d.line([4, 7, 8, 3], fill=1)
    d.rectangle([12, 3, 12, 7], fill=1)
    d.rectangle([10, 8, 14, 10], fill=1)


@glyph
def exit_(d):
    d.rectangle([1, 3, 7, 12], outline=1)
    d.rectangle([7, 6, 7, 9], fill=0)
    d.rectangle([4, 7, 11, 8], fill=1)
    d.polygon([(11, 4), (15, 7), (15, 8), (11, 11)], fill=1)


@glyph
def board(d):
    d.rectangle([8, 3, 14, 12], outline=1)
    d.rectangle([8, 6, 8, 9], fill=0)
    d.rectangle([0, 7, 7, 8], fill=1)
    d.polygon([(7, 4), (11, 7), (11, 8), (7, 11)], fill=1)


@glyph
def scrap(d):
    d.polygon([(2, 9), (6, 2), (10, 5), (8, 11)], fill=1)
    d.polygon([(9, 12), (11, 7), (14, 10), (13, 13)], fill=1)
    d.rectangle([2, 12, 6, 13], fill=1)


@glyph
def mine(d):
    d.ellipse([4, 4, 11, 11], fill=1)
    d.rectangle([7, 7, 8, 8], fill=0)
    for x, y in ((2, 2), (12, 2), (2, 12), (12, 12)):
        d.rectangle([x, y, x + 1, y + 1], fill=1)


def mask(key):
    im = Image.new('1', (16, 16))
    GLYPHS[key](ImageDraw.Draw(im))
    return np.array(im)


def unit(hull, top, outline, w=40, h=30, style='scan', side='friend', team='blue', heading=0):
    """Whole unit fitted to w x h art px. style: scan (one phosphor colour) or colour."""
    x0, y0, x1, y1 = outline.bounds
    k = min((w - 3) / (x1 - x0), (h - 3) / (y1 - y0))
    out = np.zeros((h, w, 4), 'uint8')
    for fn in (hull, top):
        if fn is None:
            continue
        p = Pixelizer(fn(), k).at(heading)
        if style == 'scan':
            a = scan_frame(p, side)
        else:
            rgb, _ = colour(p, team)
            a = np.zeros((p.n, p.n, 4), 'uint8')
            a[p.solid, :3], a[p.solid, 3] = (rgb[p.solid] * 255).astype('uint8'), 255
            hard, soft = edges(p.solid)
            a[hard | soft] = (5, 6, 11, 255)
        ox, oy = int(round(w / 2 - (x0 + x1) / 2 * k - p.n / 2)), int(round(h / 2 - (y0 + y1) / 2 * k - p.n / 2))
        X0, Y0, X1, Y1 = max(ox, 0), max(oy, 0), min(ox + p.n, w), min(oy + p.n, h)
        src = a[Y0 - oy:Y1 - oy, X0 - ox:X1 - ox]
        m = src[..., 3] > 0
        out[Y0:Y1, X0:X1][m] = src[m]
    return out
