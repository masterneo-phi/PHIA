#!/usr/bin/env python3
"""PHIA brand assets: app icon + title logo, drawn procedurally.

Motif: an isometric cube island (grass top, rock sides, a small
house and tree, a treasure chest) -- the PHIA 3D diorama in one
mark. No existing artwork is used or modified.
Outputs assets/icon_*.png and assets/title_logo.png.
"""
from PIL import Image, ImageDraw, ImageFont
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets")
os.makedirs(OUT, exist_ok=True)
SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
SANS_R = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def cube_island(d, cx, cy, s):
    """Isometric cube island centred at (cx, cy), half-width s."""
    top = [(cx, cy - s * 0.52), (cx + s, cy - s * 0.02),
           (cx, cy + s * 0.48), (cx - s, cy - s * 0.02)]
    left = [top[3], top[2], (cx, cy + s * 1.28), (cx - s, cy + s * 0.78)]
    right = [top[2], top[1], (cx + s, cy + s * 0.78), (cx, cy + s * 1.28)]
    d.polygon(left, fill=(107, 84, 62))
    d.polygon(right, fill=(84, 64, 46))
    # rock strata
    for f in (0.35, 0.62):
        d.line([(cx - s, cy - s * 0.02 + s * 0.8 * f),
                (cx, cy + s * 0.48 + s * 0.8 * f)], fill=(84, 64, 46), width=max(2, int(s * 0.03)))
        d.line([(cx, cy + s * 0.48 + s * 0.8 * f),
                (cx + s, cy - s * 0.02 + s * 0.8 * f)], fill=(64, 48, 34), width=max(2, int(s * 0.03)))
    d.polygon(top, fill=(94, 158, 74))
    # grass shading + path
    d.polygon([top[0], top[1], (cx, cy - s * 0.02)], fill=(110, 176, 86))
    d.polygon([(cx - s * 0.16, cy + s * 0.30), (cx + s * 0.16, cy + s * 0.30),
               (cx + s * 0.34, cy + s * 0.02), (cx - s * 0.34, cy + s * 0.02)],
              fill=(196, 178, 140))
    # house
    hx, hy, hw, hh = cx - s * 0.52, cy - s * 0.16, s * 0.52, s * 0.42
    d.rectangle([hx, hy - hh, hx + hw, hy], fill=(238, 226, 198))
    d.polygon([(hx - s * 0.07, hy - hh), (hx + hw / 2, hy - hh - s * 0.34),
               (hx + hw + s * 0.07, hy - hh)], fill=(146, 74, 52))
    d.rectangle([hx + hw * 0.38, hy - hh * 0.55, hx + hw * 0.62, hy],
                fill=(92, 58, 36))
    d.rectangle([hx + hw * 0.10, hy - hh * 0.78, hx + hw * 0.30, hy - hh * 0.52],
                fill=(255, 214, 120))
    # tree
    tx, ty = cx + s * 0.55, cy - s * 0.10
    d.rectangle([tx - s * 0.035, ty - s * 0.30, tx + s * 0.035, ty],
                fill=(92, 58, 36))
    for dx, dy, r in [(0, -0.52, 0.30), (-0.20, -0.36, 0.22), (0.20, -0.36, 0.22)]:
        d.ellipse([tx + dx * s - r * s, ty + dy * s - r * s,
                   tx + dx * s + r * s, ty + dy * s + r * s],
                  fill=(62, 128, 58))
    # treasure chest (dark walnut + brass, the circle chest)
    bx, by, bw, bh = cx + s * 0.02, cy + s * 0.36, s * 0.52, s * 0.24
    d.rectangle([bx, by - bh, bx + bw, by], fill=(74, 46, 26))
    d.pieslice([bx, by - bh - bw * 0.42, bx + bw, by - bh + bw * 0.42],
               180, 360, fill=(92, 58, 32))
    d.rectangle([bx + bw * 0.42, by - bh - bw * 0.20, bx + bw * 0.58, by],
                fill=(198, 154, 74))
    d.ellipse([bx + bw * 0.44, by - bh * 0.52, bx + bw * 0.56, by - bh * 0.28],
              fill=(232, 196, 104))


def icon(size):
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = size * 0.04
    d.rounded_rectangle([m, m, size - m, size - m], radius=size * 0.20,
                        fill=(16, 26, 48, 255))
    # sky glow (single soft ellipse, composited at low alpha)
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    r = size * 0.44
    gd.ellipse([size / 2 - r, size * 0.42 - r * 0.78,
                size / 2 + r, size * 0.42 + r * 0.78],
               fill=(90, 140, 220, 70))
    im.alpha_composite(glow)
    d = ImageDraw.Draw(im)
    cube_island(d, size / 2, size * 0.40, size * 0.34)
    return im


def title_logo():
    w, h = 1200, 400
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cube_island(d, 190, 150, 130)
    font = ImageFont.truetype(SERIF, 190)
    d.text((360, 62), "PHIA", font=font, fill=(245, 240, 224, 255),
           stroke_width=3, stroke_fill=(20, 30, 56, 255))
    sub = ImageFont.truetype(SANS, 54)
    d.text((368, 272), "PHI  Advance", font=sub, fill=(198, 214, 240, 255))
    jp = ImageFont.truetype(SANS_R, 40)
    d.text((368, 332), "3D display client   v0.1.0", font=jp, fill=(150, 168, 200, 255))
    return im


if __name__ == "__main__":
    for size in (1024, 512, 256, 128, 64, 32):
        icon(size).save(os.path.join(OUT, "icon_%d.png" % size))
    icon(512).save(os.path.join(OUT, "icon.png"))
    title_logo().save(os.path.join(OUT, "title_logo.png"))
    print("brand assets written to", OUT)
