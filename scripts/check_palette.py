#!/usr/bin/env python3
"""Checks that every color in p/bob/svg reads on both gnoweb themes.

Series colors and Ink need 3:1 against the light page (#FFFFFF) and the dark
page (#151515). Badge fills need 4.5:1 against their white text.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = (ROOT / "p/bob/svg/v0/style.gno").read_text()
LIGHT, DARK = "#FFFFFF", "#151515"


def lum(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def ratio(a, b):
    hi, lo = sorted([lum(a), lum(b)], reverse=True)
    return (hi + 0.05) / (lo + 0.05)


colors = dict(re.findall(r'^\s*(\w+)\s*=\s*"(#[0-9A-Fa-f]{6})"', SRC, re.M))
failed = []
for name, hexv in sorted(colors.items()):
    if name == "BadgeText":
        continue
    if name.startswith("Badge"):
        need, got = 4.5, ratio(hexv, colors["BadgeText"])
        detail = f"white text {got:.2f}"
        ok = got >= need
    else:
        l, d = ratio(hexv, LIGHT), ratio(hexv, DARK)
        detail = f"light {l:.2f} dark {d:.2f}"
        ok = min(l, d) >= 3.0
    print(f"{'ok  ' if ok else 'FAIL'} {name:14} {hexv} {detail}")
    if not ok:
        failed.append(name)
if not colors:
    sys.exit("no colors found")
sys.exit(1 if failed else 0)
