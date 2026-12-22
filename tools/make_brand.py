#!/usr/bin/env python3
"""PHIA brand assets: ornate crystal-crest emblem (NeoPHI-grade).

Source artwork: assets/brand_src/*.webp (generated 2026-12-22,
gold PHIA lettering + crystal crest; no diorama/miniature town).
Derives title_logo.png, icon sizes + icon.ico, and wallpapers.
"""
from PIL import Image, ImageFilter, ImageEnhance
import colorsys
import glob, os

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "assets")

def red_shift(im):
    # PHIA identity color is red (NeoPHI uses the blue crystal).
    # Rotate only blue/cyan hues to red; gold lettering/trim is preserved.
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b = px[x, y]
            h, sat, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            if 0.43 <= h <= 0.75 and sat > 0.08:
                h = (h - 0.60) % 1.0
                sat = min(1.0, sat * 1.12)
                rr, gg, bb = colorsys.hsv_to_rgb(h, sat, v)
                px[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255))
    return im

def main():
    src_path = sorted(glob.glob(os.path.join(OUT, "brand_src", "*.webp")))[0]
    src = red_shift(Image.open(src_path).convert("RGB"))
    src.save(os.path.join(OUT, "title_logo.png"))
    icon = src.crop((488, 0, 1048, 560)).resize((1024, 1024), Image.LANCZOS)
    for s in (1024, 512, 256, 128, 64, 32):
        icon.resize((s, s), Image.LANCZOS).save(os.path.join(OUT, "icon_%d.png" % s))
    icon.resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "icon.png"))
    icon.save(os.path.join(OUT, "icon.ico"),
              sizes=[(256,256),(128,128),(64,64),(48,48),(32,32),(16,16)])
    for w, h, name in [(1920,1080,"wallpaper_1920x1080.png"),
                       (2560,1440,"wallpaper_2560x1440.png"),
                       (1080,1920,"wallpaper_1080x1920.png")]:
        bg = Image.new("RGB", (w, h), (26, 8, 10))
        if w / h > 1:
            back = src.resize((w, int(w * src.height / src.width)), Image.LANCZOS)
        else:
            back = src.resize((int(h * src.width / src.height), h), Image.LANCZOS)
        back = ImageEnhance.Brightness(back.filter(ImageFilter.GaussianBlur(40))).enhance(0.55)
        bg.paste(back, ((w - back.width)//2, (h - back.height)//2))
        lw = int(w * 0.92) if w / h > 1 else w
        logo = src.resize((lw, int(lw * src.height / src.width)), Image.LANCZOS)
        bg.paste(logo, ((w - logo.width)//2, (h - logo.height)//2))
        bg.save(os.path.join(OUT, "wallpaper", name))
    print("brand assets written to", OUT)

if __name__ == "__main__":
    main()
