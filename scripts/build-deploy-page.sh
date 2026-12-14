#!/usr/bin/env bash
# Builds the packages for a namespace (scripts/build-deploy.sh) and writes
# web/deploy/bundle.json, which the deploy page reads: every file of every
# package, in deploy order, with a SHA-256 to compare against build/.
#
#   scripts/build-deploy-page.sh nym-bobkit001
set -euo pipefail
cd "$(dirname "$0")/.."
ns="${1:-}"
scripts/build-deploy.sh "$ns" >/dev/null
python3 - "$ns" <<'EOF'
import hashlib, json, os, re, sys

ns = sys.argv[1]
root = os.path.join("build", ns)
# Deploy order: each package after the ones it imports. Gas is about 1.5
# times what the package used on gnodev; Adena simulates and may lower it.
order = [
    ("p", "svg/v0", 30_000_000),
    ("p", "ui/v0", 140_000_000),
    ("p", "chart/v0", 100_000_000),
    ("p", "action/v0", 55_000_000),
    ("r", "bricks/v0", 105_000_000),
    ("r", "gallery/v0", 245_000_000),
    ("p", "ui/v1", 140_000_000),
    ("p", "action/v1", 55_000_000),
    ("r", "bricks/v1", 100_000_000),
    ("r", "gallery/v1", 245_000_000),
]
pkgs = []
for kind, rest, gas in order:
    d = os.path.join(root, kind, ns, rest)
    files, name = [], None
    for f in sorted(os.listdir(d)):
        body = open(os.path.join(d, f), encoding="utf-8").read()
        files.append({"name": f, "body": body})
        if name is None and f.endswith(".gno"):
            m = re.search(r"^package (\w+)", body, re.M)
            name = m and m.group(1)
    h = hashlib.sha256()
    for f in files:
        h.update(f["name"].encode() + b"\0" + f["body"].encode() + b"\0")
    pkgs.append({
        "path": f"gno.land/{kind}/{ns}/{rest}",
        "name": name,
        "gas": gas,
        "bytes": sum(len(f["body"].encode()) for f in files),
        "sha256": h.hexdigest(),
        "files": files,
    })
out = {"namespace": ns, "packages": pkgs}
os.makedirs("web/deploy", exist_ok=True)
with open("web/deploy/bundle.json", "w", encoding="utf-8") as fh:
    json.dump(out, fh, indent=1)
    fh.write("\n")
print(f"web/deploy/bundle.json: {len(pkgs)} packages under {ns}")
for p in pkgs:
    print(f"  {p['path']:40} {len(p['files']):3} files {p['bytes']:7} bytes  {p['sha256'][:12]}")
EOF
