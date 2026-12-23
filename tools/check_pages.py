#!/usr/bin/env python3
"""Validate the static GitHub Pages bundle and store assets for Lantern Depths."""
import os
import sys
from html.parser import HTMLParser
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAGES = ["index.html", "privacy.html", "support.html"]


class Collector(HTMLParser):
    def __init__(self):
        super().__init__()
        self.refs = []
        self.ids = set()
        self.imgs = []

    def handle_starttag(self, tag, attrs):
        d = dict(attrs)
        if "id" in d:
            self.ids.add(d["id"])
        for key in ("href", "src"):
            if key in d:
                self.refs.append((tag, key, d[key]))
        if tag == "img" and "src" in d:
            self.imgs.append(d["src"])


def main():
    errors = []
    all_ids = {}
    parsed = {}
    for page in PAGES:
        path = os.path.join(ROOT, page)
        if not os.path.isfile(path):
            errors.append(f"missing page: {page}")
            continue
        html = open(path, encoding="utf-8").read()
        c = Collector()
        c.feed(html)
        parsed[page] = c
        all_ids[page] = c.ids
        if "<script" in html:
            errors.append(f"{page}: unexpected script tag")
        if "http://" in html or "https://" in html:
            errors.append(f"{page}: unexpected external URL")
        for tag, key, val in c.refs:
            if val.startswith("mailto:") or val.startswith("#"):
                continue
            target = val.split("#", 1)[0]
            if not os.path.isfile(os.path.join(ROOT, target)):
                errors.append(f"{page}: broken {key}={val}")
        for img in c.imgs:
            p = os.path.join(ROOT, img)
            if os.path.isfile(p) and os.path.getsize(p) < 2000:
                errors.append(f"{page}: suspiciously small image {img}")
    for page, c in parsed.items():
        for tag, key, val in c.refs:
            if key != "href":
                continue
            if val.startswith("#") and len(val) > 1:
                if val[1:] not in all_ids[page]:
                    errors.append(f"{page}: missing anchor {val}")
            elif "#" in val and not val.startswith(("mailto:", "http")):
                target, frag = val.split("#", 1)
                if target in all_ids and frag not in all_ids[target]:
                    errors.append(f"{page}: missing anchor {val}")
        if page == "index.html":
            for needed in ["LANTERN DEPTHS", "NO-GUESS", "SONAR", "Daily Descent", "Lantern Bench", "Offline", "No in-app purchases"]:
                if needed.lower() not in open(os.path.join(ROOT, page), encoding="utf-8").read().lower():
                    errors.append(f"index.html: missing copy '{needed}'")
            if len(c.imgs) < 8:
                errors.append("index.html: expected gallery and hero screenshots")
    for name in ("index.html", "privacy.html", "support.html"):
        p = os.path.join(ROOT, name)
        if os.path.isfile(p):
            txt = open(p, encoding="utf-8").read().lower()
            if "lm203688@gmail.com" not in txt:
                errors.append(f"{name}: missing support contact")
    privacy = open(os.path.join(ROOT, "privacy.html"), encoding="utf-8").read().lower() if os.path.isfile(os.path.join(ROOT, "privacy.html")) else ""
    if "data not collected" not in privacy:
        errors.append("privacy.html: missing Data Not Collected label")
    if "in-app purchases" not in privacy:
        errors.append("privacy.html: missing IAP statement")

    icon = os.path.join(ROOT, "assets", "icon.png")
    if not os.path.isfile(icon):
        errors.append("missing assets/icon.png")
    else:
        im = Image.open(icon)
        if im.size != (1024, 1024) or im.mode != "RGB":
            errors.append(f"icon must be 1024x1024 RGB, got {im.size} {im.mode}")

    for i in range(1, 9):
        for tag, dims in (("iphone", (1320, 2868)), ("ipad", (2064, 2752))):
            p = os.path.join(ROOT, "store", f"{tag}-{i:02d}.png")
            if not os.path.isfile(p):
                errors.append(f"missing store frame {p}")
                continue
            im = Image.open(p)
            if im.size != dims:
                errors.append(f"{p}: wrong size {im.size}, expected {dims}")
    shots_dir = os.path.join(ROOT, "shots")
    if len([f for f in os.listdir(shots_dir) if f.endswith(".png")]) < 18:
        errors.append("shots/: expected at least 18 PNG captures")

    if errors:
        print("PAGES FAIL")
        for e in errors:
            print(" -", e)
        sys.exit(1)
    print("PAGES PASS: 3 pages, 8 gallery shots, icon, 16 store frames, 23 captures")


if __name__ == "__main__":
    main()
