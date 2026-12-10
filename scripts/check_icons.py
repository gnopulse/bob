#!/usr/bin/env python3
"""Checks every icon name used in Bob's .gno files against gnoweb's icon set.

scripts/gnoweb-icons.txt is the list from gnoweb v1.8.1 (the version onyx
and mainnet serve), taken from gno.land/pkg/gnoweb/markdown/ICONS.md. An
unknown name renders nothing, so a typo would silently drop an icon.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
known = set((ROOT / "scripts/gnoweb-icons.txt").read_text().split())
# Icon("x"), IconLabel("x", ...), Icon: "x" and icon: "x" (struct fields),
# return "x", "label" in kindIcon, and literal <gno-icon name="x">.
pat = re.compile(r'(?:Icon(?:Label)?\(\s*|[Ii]con:\s*|return\s+(?="[a-z-]+", ")|<gno-icon name=\\?")"?([a-z0-9-]+)"(?=[,)\s}\\]|$)')
bad = []
for f in sorted(ROOT.glob("[pr]/**/*.gno")):
    for n, line in enumerate(f.read_text().splitlines(), 1):
        for name in pat.findall(line):
            if name not in known:
                bad.append(f"{f.relative_to(ROOT)}:{n}: unknown icon {name!r}")
print("\n".join(bad) or f"ok: all icon names known ({len(known)} in gnoweb)")
sys.exit(1 if bad else 0)
