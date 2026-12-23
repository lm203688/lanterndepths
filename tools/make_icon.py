#!/usr/bin/env python3
"""Render the Lantern Depths 1024x1024 app icon with Pillow."""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter

S = 2048
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "icon.png")


def lerp(a, b, k):
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


def main():
    img = Image.new("RGB", (S, S), (7, 16, 24))
    d = ImageDraw.Draw(img)
    # vertical sea gradient
    for y in range(S):
        k = y / (S - 1)
        c = lerp((16, 44, 60), (5, 12, 19), k ** 0.9)
        d.line([(0, y), (S, y)], fill=c)
    # warm halo layers
    halo = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    for r, a in [(760, 18), (620, 26), (500, 36), (390, 48), (300, 56)]:
        hd.ellipse([S/2 - r, S/2 - 60 - r, S/2 + r, S/2 - 60 + r], fill=(255, 200, 87, a))
    halo = halo.filter(ImageFilter.GaussianBlur(70))
    img = Image.alpha_composite(img.convert("RGBA"), halo).convert("RGB")
    d = ImageDraw.Draw(img)
    cx, cy = S / 2, S / 2 - 40
    gold = (255, 200, 87)
    teal = (79, 209, 197)
    # outer ring + ticks
    for r, w, c in [(660, 14, (255, 200, 87)), (600, 10, (224, 168, 62)), (540, 8, (79, 209, 197))]:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=c, width=w)
    for k in range(24):
        a = k / 24 * math.tau
        r1, r2 = 610, 640 if k % 2 == 0 else 626
        x1, y1 = cx + math.cos(a) * r1, cy + math.sin(a) * r1
        x2, y2 = cx + math.cos(a) * r2, cy + math.sin(a) * r2
        d.line([(x1, y1), (x2, y2)], fill=gold, width=8)
    # water arcs at the bottom
    for w in range(4):
        pts = []
        y0 = 1530 + w * 56
        for x in range(180, 1870, 24):
            pts.append((x, y0 + math.sin(x / 170.0 + w * 1.2) * 22))
        d.line(pts, fill=lerp((79, 209, 197), (10, 30, 44), w / 4), width=12 - w * 2)
    # lantern handle
    d.arc([cx - 210, cy - 590, cx + 210, cy - 170], 180, 360, fill=gold, width=42)
    d.ellipse([cx - 56, cy - 612, cx + 56, cy - 500], outline=gold, width=34)
    # lantern body: trapezoid silhouette
    body = [(cx - 330, cy - 210), (cx + 330, cy - 210), (cx + 400, cy + 420), (cx + 300, cy + 520),
            (cx - 300, cy + 520), (cx - 400, cy + 420)]
    d.polygon(body, fill=(8, 22, 32))
    d.line(body + [body[0]], fill=gold, width=40, joint="curve")
    # inner glass panel
    inner = [(cx - 250, cy - 120), (cx + 250, cy - 120), (cx + 296, cy + 380), (cx - 296, cy + 380)]
    d.polygon(inner, fill=(16, 42, 56))
    d.line(inner + [inner[0]], fill=(224, 168, 62), width=18, joint="curve")
    # glass glow
    glass = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glass)
    gd.ellipse([cx - 250, cy - 60, cx + 250, cy + 400], fill=(255, 190, 80, 120))
    glass = glass.filter(ImageFilter.GaussianBlur(55))
    base = img.convert("RGBA")
    img = Image.alpha_composite(base, glass).convert("RGB")
    d = ImageDraw.Draw(img)
    # flame outer / mid / inner
    def flame(pts, fill):
        d.polygon(pts, fill=fill)
    fx, fy = cx, cy + 340
    flame([(fx, fy - 520), (fx + 150, fy - 250), (fx + 168, fy - 90), (fx + 110, fy + 10), (fx, fy + 34),
           (fx - 110, fy + 10), (fx - 168, fy - 90), (fx - 150, fy - 250)], (255, 200, 87))
    flame([(fx + 8, fy - 390), (fx + 88, fy - 190), (fx + 102, fy - 80), (fx + 56, fy - 6), (fx, fy + 12),
           (fx - 56, fy - 6), (fx - 102, fy - 80), (fx - 88, fy - 190)], (255, 226, 138))
    flame([(fx, fy - 250), (fx + 52, fy - 110), (fx + 42, fy - 32), (fx, fy), (fx - 42, fy - 32),
           (fx - 52, fy - 110)], (255, 248, 220))
    # base bars
    d.line([(cx - 390, cy - 210), (cx + 390, cy - 210)], fill=gold, width=42)
    d.line([(cx - 368, cy + 420), (cx + 368, cy + 420)], fill=gold, width=34)
    d.line([(cx - 260, cy + 600), (cx + 260, cy + 600)], fill=(224, 168, 62), width=34)
    d.line([(cx - 170, cy + 690), (cx + 170, cy + 690)], fill=(160, 115, 45), width=28)
    # small glowing motes
    rng = random.Random(7)
    for _ in range(46):
        mx = rng.randint(160, S - 160)
        my = rng.randint(160, S - 220)
        if abs(mx - cx) < 430 and abs(my - cy) < 600:
            continue
        r = rng.choice([5, 7, 9, 12])
        a = rng.randint(70, 170)
        layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse([mx - r * 2, my - r * 2, mx + r * 2, my + r * 2], fill=(255, 210, 120, a))
        img = Image.alpha_composite(img.convert("RGBA"), layer.filter(ImageFilter.GaussianBlur(6))).convert("RGB")
    d = ImageDraw.Draw(img)
    # subtle vignette
    vig = Image.new("L", (S, S), 0)
    vd = ImageDraw.Draw(vig)
    vd.ellipse([-S * 0.15, -S * 0.15, S * 1.15, S * 1.15], fill=255)
    vig = vig.filter(ImageFilter.GaussianBlur(180))
    black = Image.new("RGB", (S, S), (2, 6, 10))
    img = Image.composite(img, black, vig)
    img = img.resize((1024, 1024), Image.LANCZOS)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT, optimize=True)
    print("wrote", os.path.abspath(OUT), img.size)


if __name__ == "__main__":
    main()
