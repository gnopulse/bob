#!/usr/bin/env python3
"""Check that the signing page and p/bob/action/v0 list the same networks."""
import pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
gno = (root / "p/bob/action/v0/chains.gno").read_text()
js = (root / "web/sign/core.js").read_text()

g = set(re.findall(r'ChainID: "([^"]+)", Name: "([^"]+)", Web: "([^"]+)", RPC: "([^"]+)"', gno))
j = set(re.findall(r'"([^"]+)": \{ name: "([^"]+)", web: "([^"]+)", rpc: "([^"]+)"', js))
csp = re.search(r"connect-src ([^;]+);", (root / "web/sign/index.html").read_text()).group(1).split()

ok = True
if not g or g != j:
    print("network tables differ:\n  gno:", sorted(g), "\n  js: ", sorted(j)); ok = False
alts = re.findall(r'alt: \[([^\]]*)\]', js)
rpcs = [r for _, _, _, r in g] + [u for a in alts for u in re.findall(r'"([^"]+)"', a)]
for rpc in rpcs:
    if not rpc.startswith(("https://", "http://127.0.0.1:")):
        print("RPC is not https:", rpc); ok = False
    if rpc not in csp:
        print("RPC missing from the page's connect-src:", rpc); ok = False
print("networks ok" if ok else "networks FAIL")
sys.exit(0 if ok else 1)
