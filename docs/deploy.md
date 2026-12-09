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
  -gas-fee 1000000ugnot -gas-wanted 300000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land \
  -broadcast <key>
```

The deployer becomes the owner of both realms (the address that may call `SetSigner`).

## 4. Check

* Open the gallery and the demo app on the chain's gnoweb.
* Press Claim on the demo app and sign it through the signing page.
* Run `SetSigner` from the owner key if the signing page lives somewhere other than the default.

## Costs

Every stored byte locks a deposit of 100 ugnot (0.0001 GNOT). Measure a full deploy on a local gnodev first (see the gas notes in the repo history) so the account holds enough.
