#!/usr/bin/env python3
"""WCAG contrast table + grayscale / deuteranopia / protanopia simulations for Lantern Depths."""
import json
import os
import sys
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "a11y_sims")
FRAMES = ["03_run_first_vault", "06_run_act2", "08_reward", "10_result_victory", "12_bench", "16_daily"]

PAIRS = [
    ("ivory text on backdrop", "f2ead8", "071018", 4.5),
    ("muted text on panel", "9ab0bc", "0b1a26", 4.5),
    ("gold accent on backdrop", "ffc857", "071018", 4.5),
    ("coral danger on backdrop", "ff6b6b", "071018", 4.0),
    ("teal accent on backdrop", "4fd1c5", "071018", 4.5),
    ("violet accent on backdrop", "c084fc", "071018", 4.5),
    ("dark text on gold button", "17120a", "ffc857", 4.5),
    ("dark text on teal button", "062226", "4fd1c5", 4.5),
    ("ivory text on panel", "f2ead8", "0b1a26", 4.5),
    ("tile number 1 on revealed tile", "4fd1c5", "0b1823", 3.0),
    ("tile number 2 on revealed tile", "6ea8fe", "0b1823", 3.0),
    ("tile number 3 on revealed tile", "c084fc", "0b1823", 3.0),
    ("tile number 4 on revealed tile", "ff8a4c", "0b1823", 3.0),
    ("tile number 5 on revealed tile", "ffc857", "0b1823", 3.0),
    ("covered tile mark on cover", "8fc7d8", "1c3d50", 2.6),
]

MATRICES = {
    "grayscale": ((0.2126, 0.7152, 0.0722), (0.2126, 0.7152, 0.0722), (0.2126, 0.7152, 0.0722)),
    "deuteranopia": ((0.367322, 0.860646, -0.227968), (0.280085, 0.672501, 0.047413), (-0.011820, 0.042940, 0.968881)),
    "protanopia": ((0.152286, 1.052583, -0.204868), (0.114503, 0.786281, 0.099216), (-0.003882, -0.048116, 1.051998)),
}


def srgb_to_lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def lum(hexv):
    r, g, b = (int(hexv[i:i + 2], 16) for i in (0, 2, 4))
    return 0.2126 * srgb_to_lin(r) + 0.7152 * srgb_to_lin(g) + 0.0722 * srgb_to_lin(b)


def contrast(a, b):
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def simulate(img, mode):
    mat = MATRICES[mode]
    px = img.load()
    w, h = img.size
    out = Image.new("RGB", (w, h))
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y][:3]
            lr, lg, lb = srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b)
            nr = mat[0][0] * lr + mat[0][1] * lg + mat[0][2] * lb
            ng = mat[1][0] * lr + mat[1][1] * lg + mat[1][2] * lb
            nb = mat[2][0] * lr + mat[2][1] * lg + mat[2][2] * lb
            def enc(v):
                v = max(0.0, min(1.0, v))
                v = 12.92 * v if v <= 0.0031308 else 1.055 * (v ** (1 / 2.4)) - 0.055
                return int(max(0, min(255, round(v * 255))))
            op[x, y] = (enc(nr), enc(ng), enc(nb))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    report = {"contrast": [], "simulations": [], "frames": FRAMES}
    errors = []
    for label, fg, bg, minimum in PAIRS:
        ratio = contrast(fg, bg)
        report["contrast"].append({"pair": label, "fg": "#" + fg, "bg": "#" + bg, "ratio": round(ratio, 2), "min": minimum})
        if ratio < minimum:
            errors.append(f"contrast {label}: {ratio:.2f} < {minimum}")
    tw, th = 180, 320
    sheet = Image.new("RGB", (tw * len(FRAMES), th * len(MATRICES) + 28 * len(MATRICES)), (7, 16, 24))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype(os.path.join(ROOT, "assets", "fonts", "Lato-Bold.ttf"), 16)
    except Exception:
        font = ImageFont.load_default()
    row = 0
    for mode in MATRICES:
        for i, name in enumerate(FRAMES):
            src = os.path.join(ROOT, "shots", name + ".png")
            if not os.path.isfile(src):
                errors.append(f"missing frame {name}")
                continue
            img = Image.open(src).convert("RGB").resize((tw, th), Image.LANCZOS)
            sim = simulate(img, mode)
            out_name = f"{mode}_{name}.png"
            sim.save(os.path.join(OUT, out_name), optimize=True)
            gray = sim.convert("L")
            hist = gray.histogram()
            total = sum(hist)
            mean = sum(k * v for k, v in enumerate(hist)) / max(1, total)
            std = (sum(((k - mean) ** 2) * v for k, v in enumerate(hist)) / max(1, total)) ** 0.5
            report["simulations"].append({"mode": mode, "frame": name, "file": "docs/a11y_sims/" + out_name, "mean_luma": round(mean, 1), "std_luma": round(std, 1)})
            if std < 14.0:
                errors.append(f"simulation {mode}/{name} is nearly flat (std={std:.1f})")
            y0 = row * (th + 28)
            sheet.paste(sim, (i * tw, y0 + 28))
            draw.text((i * tw + 8, y0 + 4), f"{mode} · {name}", font=font, fill=(242, 234, 216))
        row += 1
    sheet.save(os.path.join(ROOT, "docs", "accessibility_simulations.png"), optimize=True)
    text_ratios = [c["ratio"] for c in report["contrast"] if c["min"] >= 4.5]
    report["min_text_contrast"] = min(text_ratios)
    report["passed"] = not errors
    with open(os.path.join(ROOT, "docs", "contrast_report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)
    if errors:
        print("CONTRAST FAIL")
        for e in errors:
            print(" -", e)
        sys.exit(1)
    print(f"CONTRAST PASS: {len(PAIRS)} pairs (min text {min(text_ratios):.2f}:1), {len(report['simulations'])} simulations across 6 frames")


if __name__ == "__main__":
    main()
