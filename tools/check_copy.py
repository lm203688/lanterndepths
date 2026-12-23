#!/usr/bin/env python3
"""English-only copy, placeholder and reading-level checks for Lantern Depths."""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI_FILES = ["scripts/data.gd", "scripts/main.gd", "scripts/ui_kit.gd", "scripts/save.gd"]
PAGES = ["index.html", "privacy.html", "support.html"]
CJK = re.compile(r"[\u3000-\u303f\u3400-\u4dbf\u4e00-\u9fff\uff00-\uffef]")
BAD = ["TODO", "FIXME", "lorem ipsum", "placeholder", "xxx", "TEST STRING"]


def syllables(word):
    w = word.lower()
    w = re.sub(r"[^a-z]", "", w)
    if not w:
        return 0
    if len(w) <= 3:
        return 1
    w = re.sub(r"(?:[^laeiouy]es|ed|[^laeiouy]e)$", "", w)
    w = re.sub(r"^y", "", w)
    return max(1, len(re.findall(r"[aeiouy]{1,2}", w)))


def grade(text):
    words = re.findall(r"[A-Za-z']+", text)
    sentences = max(1, len([s for s in re.split(r"[.!?]+", text) if s.strip()]))
    syl = sum(syllables(w) for w in words)
    if not words:
        return 0.0
    return 0.39 * (len(words) / sentences) + 11.8 * (syl / len(words)) - 15.59


def extract_block(src, name, end_marker):
    i = src.index(name)
    j = src.index(end_marker, i)
    return src[i:j]


def main():
    errors = []
    for rel in UI_FILES + PAGES:
        path = os.path.join(ROOT, rel)
        if not os.path.isfile(path):
            errors.append(f"missing {rel}")
            continue
        txt = open(path, encoding="utf-8").read()
        if CJK.search(txt):
            errors.append(f"{rel}: non-English CJK characters found")
        low = txt.lower()
        for bad in BAD:
            if bad.lower() in low:
                errors.append(f"{rel}: placeholder text '{bad}'")
    data = open(os.path.join(ROOT, "scripts/data.gd"), encoding="utf-8").read()
    help_block = extract_block(data, "const HELP_PAGES", "const METADATA_COPY")
    tips_block = extract_block(data, "const TIPS", "const METADATA_COPY")
    strings = re.findall(r'"([^"]+)"', help_block + " " + tips_block)
    strings = [s for s in strings if len(s.split()) >= 4 and s not in ("regular", "semibold", "bold")]
    for s in strings:
        g = grade(s)
        if g > 8.6:
            errors.append(f"help/tip copy above grade 8: grade={g:.1f}: {s[:70]}")
    all_help = " ".join(strings)
    overall = grade(all_help)
    if overall > 8.0:
        errors.append(f"aggregate help copy grade {overall:.1f} > 8.0")
    m = re.search(r'"keywords":\s*"([^"]*)"', data)
    if not m:
        errors.append("metadata keywords missing from data.gd")
    else:
        kw = m.group(1)
        if len(kw) > 100:
            errors.append(f"keywords length {len(kw)} > 100")
        if any(ord(c) > 127 for c in kw):
            errors.append("keywords must be ASCII")
    for token in ["LANTERN DEPTHS", "MIRA", "BRAM", "YSOLDE", "SONAR", "DAILY DESCENT", "THE SUNKEN CROWN"]:
        if token.lower() not in data.lower():
            errors.append(f"data.gd missing core name {token}")
    index = open(os.path.join(ROOT, "index.html"), encoding="utf-8").read().lower()
    for token in ["lantern depths", "no-guess", "sonar", "daily descent", "offline", "no in-app purchases"]:
        if token not in index:
            errors.append(f"index.html missing copy {token}")
    if errors:
        print("COPY FAIL")
        for e in errors:
            print(" -", e)
        sys.exit(1)
    print(f"COPY PASS: English-only, 0 placeholders, help grade={overall:.1f}, {len(strings)} strings, keywords ok ({len(m.group(1))} chars)")


if __name__ == "__main__":
    main()
