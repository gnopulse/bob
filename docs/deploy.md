# Deploying Bob

Packages and realms on gno.land are permanent: once added, a path cannot be changed or removed. Read the whole page before running anything.

## 1. Pick a namespace

You can deploy under a name you registered in `r/sys/users`, or under your own address (`gno.land/r/g1.../`). Build a copy of the packages rewritten for it:

```bash
scripts/build-deploy.sh <namespace>
```

The copy lands in `build/<namespace>/`. It leaves out tests, filetests and the dev-only kitchen realm.

## 2. Choose the signing page address

`p/bob/action/v0` has a default signing page (`DefaultSigner`). The package is immutable once deployed, so that address should be one you control for good. Realms can override it at any time with `SetSigner`.

## 3. Deploy in order

Packages first, each after the ones it imports:

1. `p/<ns>/svg/v0`
2. `p/<ns>/ui/v0`
3. `p/<ns>/chart/v0`
4. `p/<ns>/action/v0`
5. `r/<ns>/bricks/v0`
6. `r/<ns>/gallery/v0`

```bash
gnokey maketx addpkg \
  -pkgdir build/<ns>/p/<ns>/svg/v0 -pkgpath gno.land/p/<ns>/svg/v0 \
  -gas-fee 200000ugnot -gas-wanted 200000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land \
  -broadcast <key>
```

The deployer becomes the owner of both realms (the address that may call `SetSigner`).

## 4. Check

* Open the gallery and the demo app on the chain's gnoweb.
* Press Claim on the demo app and sign it through the signing page.
* Run `SetSigner` from the owner key if the signing page lives somewhere other than the default.

## Costs

Measured by deploying a renamed build to a local gnodev with mainnet's prices (storage 100 ugnot per byte, gas 1 ugnot per 1,000), gno v1.8.1, 2026-12-09:

| Package | Gas used | Locked and spent |
| --- | ---: | ---: |
| svg | 18.9M | 2.93 GNOT |
| ui | 67.6M | 8.76 GNOT |
| chart | 42.4M | 4.88 GNOT |
| action | 33.1M | 4.03 GNOT |
| bricks | 54.9M | 6.84 GNOT |
| gallery | 86.8M | 8.84 GNOT |
| **Total** | | **36.3 GNOT** |

The totals include a 1 GNOT fee per transaction from the measuring run; with the 0.2 GNOT fee above, a full deploy needs about 31 GNOT. Most of it is the storage deposit, which stays locked with the code. A gas limit of 200M leaves more than twice the headroom of the largest package.

After deploying, a BRICK claim used 12.5M gas, under the 50M the demo's buttons ask for.

## Chain dependencies

The gallery imports `gno.land/r/gov/dao`, `gno.land/r/gov/dao/memberstore/v0`, `gno.land/r/sys/users` and `gno.land/r/sys/validators/v0` for its live GovDAO page, so the target chain must have all four. Checked on 2026-12-09: onyx-1 (47 proposals) and gnoland-1 have them.

A page load has a gas ceiling (3,000,000,000 on v1.8.1). The GovDAO page reads only the newest 50 proposals and caps each change table at 8 rows, so its cost does not grow with GovDAO's history: about 0.9 billion with 400 deliberately long proposals (`filetests/z2_govdao_many_filetest.gno`). If GovDAO changes in a way the page cannot read, it shows a notice instead of failing. On a local gnodev, GovDAO starts uninitialized and the page shows its empty state; `gno.land/r/gov/dao/init/v0.InitWithUsers` sets it up on dev chains.
