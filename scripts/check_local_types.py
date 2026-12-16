#!/usr/bin/env python3
"""Fails on a type declared inside a function.

The gno.land mainnet review refuses a value of a function-local type that
leaves its function (rule local-type-escape): stored in a realm, it points at
a type the store never saved, and every later read panics (gnolang/gno#6063).
This check is stricter than the rule and refuses every function-local type,
so nothing has to be judged case by case. Declare such types at package level.

Packages already deployed are skipped: their code on chain cannot change.
"""
import pathlib
import re
import sys

# Deployed and frozen. A new version of any of them must pass the check.
FROZEN = {"p/bob/ui/v0", "p/bob/ui/v1", "r/bob/gallery/v0"}

local = re.compile(r"^[ \t]+type\s+\w+")
bad = []
for root in ("p", "r", "mainnet"):
    for f in sorted(pathlib.Path(root).rglob("*.gno")):
        pkg = str(f.parent.relative_to("mainnet") if root == "mainnet" else f.parent)
        if any(pkg == d or pkg.startswith(d + "/") for d in FROZEN):
            continue
        for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            if local.match(line):
                bad.append(f"{f}:{n}: {line.strip()}")
if bad:
    print("function-local types (declare them at package level):", file=sys.stderr)
    print("\n".join(bad), file=sys.stderr)
    sys.exit(1)
print("no function-local types")
