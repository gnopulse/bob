#!/usr/bin/env bash
# Builds the packages for a namespace (scripts/build-deploy.sh) and writes
# web/deploy/bundle.json, which the deploy page reads: every file of every
# package, in deploy order, with a SHA-256 to compare against build/.
#
#   scripts/build-deploy-page.sh nym-bobkit001             # onyx: bundle.json
#   scripts/build-deploy-page.sh nym-bobkit001 gnoland-1   # mainnet: bundle-gnoland-1.json
set -euo pipefail
cd "$(dirname "$0")/.."
ns="${1:-}"
chain="${2:-onyx-1}"
scripts/build-deploy.sh "$ns" "$chain" >/dev/null
python3 - "$ns" "$chain" <<'EOF'
import hashlib, json, os, re, sys

ns, chain = sys.argv[1], sys.argv[2]
main = chain == "gnoland-1"
root = os.path.join("build", ns + ("-gnoland-1" if main else ""))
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
    ("p", "diagram/v0", 140_000_000),
    ("r", "diagrams/v0", 80_000_000),
    ("r", "home", 60_000_000),
]
pkgs = []
if main:
    # Mainnet gets only the current packages; BRICK also registers in grc20reg.
    keep = {"svg/v0", "chart/v0", "ui/v1", "action/v1", "bricks/v1", "gallery/v1", "diagram/v0", "diagrams/v0", "home"}
    order = [(k, r, 120_000_000 if r == "bricks/v1" else g) for k, r, g in order if r in keep]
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
out = {"namespace": ns, "chain": chain, "packages": pkgs}
os.makedirs("web/deploy", exist_ok=True)
name = "bundle-gnoland-1.json" if main else "bundle.json"
with open("web/deploy/" + name, "w", encoding="utf-8") as fh:
    json.dump(out, fh, indent=1)
    fh.write("\n")
print(f"web/deploy/{name}: {len(pkgs)} packages under {ns} for {chain}")
for p in pkgs:
    print(f"  {p['path']:40} {len(p['files']):3} files {p['bytes']:7} bytes  {p['sha256'][:12]}")
EOF
