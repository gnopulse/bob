# Deploying Bob

Packages and realms on gno.land are permanent: once added, a path cannot be changed or removed. Read the whole page before running anything.

Bob itself is deployed on onyx-1 under `nym-bobkit001`, by `g1x4z24q2v95kct7yf7ez8g5kkysl58tnkez2gc9`, the owner of both realms.

## 1. Pick a namespace

You can deploy under a name you registered, or under your own address (`gno.land/r/g1.../`). On onyx, names are registered at `r/sys/namereg/v0` for free and must look like `nym-<stem><digits>`: a stem of 5 to 13 lowercase letters and exactly 3 digits, such as `nym-bobkit001`. Short names like `bob` are only granted by GovDAO. A name covers both `p/<name>/` and `r/<name>/`.

Build a copy of the packages rewritten for it:

```bash
scripts/build-deploy.sh <namespace>
```

The copy lands in `build/<namespace>/`. It leaves out tests, filetests and the dev-only kitchen realm.

## 2. The signing page (optional)

v1 sign buttons need no hosted page: they link to the function's `$help` page and Adena opens the call. Only a `Call` that sets `Signer` uses a signing page, and the v0 packages default to one.

Bob's hosted page is `https://sign.gnopulse.xyz/` (`action.HostedSigner`), a static copy of `web/sign/` served by the GnoPulse edge. It is its own site: it shares no cookies, storage or wallet connection with gnopulse.xyz or rush.gnopulse.xyz. To update it, copy `web/sign/` into the GnoPulse repo's `deploy/bob-sign/` and bump the `?v=` numbers in `index.html`. Keep it up while v0 realms are on chain, since their buttons open it.

## 3. Deploy in order

### With Adena (the deploy page)

```bash
scripts/build-deploy-page.sh <namespace>   # writes web/deploy/bundle.json
python3 -m http.server 8090 --bind 127.0.0.1 --directory web
```

Open `http://127.0.0.1:8090/deploy/`, connect Adena, register the name, then send the packages in the order shown. Every file is listed in full under its package, with a SHA-256 to compare against the script's output. Add `?chain=dev` to run the same steps against a local gnodev.

Onyx runs in inert mode (`vm:p:code_submission_policy` is `inert`): a sent package waits until one of the chain's package approvers enables it, and the page shows it as waiting until then. Approvers enable packages in import order, so a realm cannot go live before the packages it imports.

### With gnokey

Packages first, each after the ones it imports:

1. `p/<ns>/svg/v0`
2. `p/<ns>/ui/v0`
3. `p/<ns>/chart/v0`
4. `p/<ns>/action/v0`
5. `r/<ns>/bricks/v0`
6. `r/<ns>/gallery/v0`
7. `p/<ns>/ui/v1`
8. `p/<ns>/action/v1`
9. `r/<ns>/bricks/v1`
10. `r/<ns>/gallery/v1`
11. `p/<ns>/diagram/v0`
12. `r/<ns>/diagrams/v0`
13. `r/<ns>/home`, Bob's front page: gnoweb links a namespace's page to it

A new namespace only needs svg/v0, chart/v0 and the v1 packages. The deploy page skips packages already live.

```bash
gnokey maketx addpkg \
  -pkgdir build/<ns>/p/<ns>/svg/v0 -pkgpath gno.land/p/<ns>/svg/v0 \
  -gas-fee 400000ugnot -gas-wanted 400000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land \
  -broadcast <key>
```

The v0 realms make the deployer their owner, the address that may call `SetSigner`. The v1 realms have no owner and no `SetSigner`.

## 4. Check

* Open the gallery and the demo app on the chain's gnoweb.
* Press Claim on the v1 demo app: Adena should open on the same page. Approve it, reload, and the balance shows 100 BRICK.

## Mainnet (gnoland-1)

Mainnet gets only the current packages: `svg/v0`, `chart/v0`, `ui/v1`, `action/v1`, `bricks/v1`, `gallery/v1`, `diagram/v0`, `diagrams/v0` and `home`. Its BRICK also registers in `gno.land/r/nt/grc20reg/v0` at deploy, through `mainnet/r/bob/bricks/v1/register.gno`, which the build adds for gnoland-1 only (`scripts/test.sh` tests BRICK with it). The onyx BRICK is not registered.

```bash
scripts/build-deploy-page.sh nym-bobkit001 gnoland-1   # writes web/deploy/bundle-gnoland-1.json
python3 -m http.server 8090 --bind 127.0.0.1 --directory web
```

Open `http://127.0.0.1:8090/deploy/?chain=gnoland-1`. The page marks the network as mainnet, shows the account's balance against an estimate of what the remaining packages need, and refuses a bundle built for another chain. Names are registered the same way as on onyx (`r/sys/namereg/v0`, free, `nym-` names), and mainnet is also in inert mode: sent packages wait for a package approver.

Sent on 2026-12-14 from the onyx deploy address; all six wait for the mainnet approver (automatic mode). Rehearsed on 2026-12-14 by sending the exact mainnet build, under another name, to a local gnodev with mainnet's storage price:

svg/v0, ui/v1 and action/v1 went live on 2026-12-14 and 15. The review held chart/v0 with "a value of a function-local type leaves the function": a closure in `xLabels` returned a type declared inside the function. That rule comes from the review, not the chain, so gnodev, onyx and `gno test` all accept the code. Every type now sits at package level, and `scripts/check_local_types.py` (run by `scripts/test.sh`) fails on any function-local type outside the frozen, already deployed packages. The rule is the review's, tracked in gnolang/gno#6063; the review's own rule list is not public. On 2026-12-16 chart went live, then bricks/v1 and gallery/v1 passed review but the chain refused them at enable: gnoland-1 had moved to v1.9.0, whose type check refuses a binding named after a builtin (`realm`) or `cur` outside a crossing function's first parameter. Both were renamed, and the pinned toolchain moved to v1.9.0 so `scripts/test.sh` applies the chain's own checks. A package still waiting for approval shows a Resend button on the deploy page: the account that sent it may replace its parked copy at the same path, and a resend costs only gas.

`r/<ns>/home` is Bob's front page, added on 2026-12-16 so a visitor arriving at the namespace finds every part in one place. Its page is fixed except for a "New" list of links, which only the owner address written in `r/bob/home/home.gno` can change, with `AddLink` and `RemoveLink`: that is how a later package, such as a new diagram package or `gallery/v2`, gets listed without touching anything already live. The owner is a constant, not the caller of `init`, because on gnoland-1 `init` runs when the reviewer enables the package. Links must be paths on the site (`/r/...` or `/p/...`), at most 20. The diagram package and its page ship before home, so home links to them directly. diagram/v0, diagrams/v0 and home were sent to gnoland-1 on 2026-12-16 and went live on 2026-12-17, and were sent to onyx-1 on 2026-12-17, where they are live too.

| Package | Gas used | Gas asked | Storage deposit |
| --- | ---: | ---: | ---: |
| svg/v0 | 19.0M | 30M | 1.84 GNOT |
| chart/v0 | 65.1M | 100M | 5.21 GNOT |
| ui/v1 | 94.0M | 140M | 8.85 GNOT |
| action/v1 | 35.9M | 55M | 2.99 GNOT |
| bricks/v1 | 67.5M | 120M | 6.12 GNOT |
| gallery/v1 | 161.4M | 245M | 9.80 GNOT |
| diagram/v0 | 71.8M | 140M | 4.03 GNOT |
| diagrams/v0 | 38.6M | 80M | 1.50 GNOT |
| home | 27.6M | 60M | 1.38 GNOT |
| **Total (first six)** | | | **34.8 GNOT** |
| **Total (diagram, diagrams, home)** | | | **6.91 GNOT** |

The last three were measured on 2026-12-16 the same way, on gno v1.9.0: the exact gnoland-1 build, renamed, deployed to a local gnodev that charges 100 ugnot per byte like mainnet. Their gas limits are about twice what they used. Sending them costs about 0.3 GNOT in fees on top of the 6.91 GNOT deposit.

Mainnet's gas price is 1 ugnot per 1,000 gas, so the fees for all six plus the name come to about 0.7 GNOT. Fund the deploying account with about 36 GNOT of spendable balance (vesting coins do not count); the page's estimate is a little higher on purpose.

## Costs

Measured by deploying a renamed build to a local gnodev with mainnet's storage price (100 ugnot per byte), gno v1.8.1, 2026-12-10, after the GovDAO page, permissions and app components were added:

| Package | Gas used | Locked and spent |
| --- | ---: | ---: |
| svg | 19.0M | 2.93 GNOT |
| ui | 91.3M | 10.41 GNOT |
| chart | 65.4M | 6.70 GNOT |
| action | 34.1M | 4.03 GNOT |
| bricks | 68.7M | 7.62 GNOT |
| gallery | 164.2M | 11.70 GNOT |
| **Total** | | **43.4 GNOT** |

The totals include a 1 GNOT fee per transaction from the measuring run; with the 0.4 GNOT fee above, a full deploy needs about 40 GNOT. Have 45 to be safe. Most of it is the storage deposit, which stays locked with the code. The gallery is the largest at 164M gas, so the 400M limit above leaves more than twice its need.

After deploying, a BRICK claim used 12.5M gas, under the 50M the demo's buttons ask for.

## Chain dependencies

The gallery imports `gno.land/r/gov/dao`, `gno.land/r/gov/dao/memberstore/v0`, `gno.land/r/sys/users` and `gno.land/r/sys/validators/v0` for its live GovDAO page, so the target chain must have all four. Checked on 2026-12-09: onyx-1 (47 proposals) and gnoland-1 have them.

A page load has a gas ceiling (3,000,000,000 on v1.8.1). The GovDAO page reads only the newest 50 proposals and caps each change table at 8 rows, so its cost does not grow with GovDAO's history: about 0.9 billion with 400 deliberately long proposals (`filetests/z2_govdao_many_filetest.gno`). If GovDAO changes in a way the page cannot read, it shows a notice instead of failing. On a local gnodev, GovDAO starts uninitialized and the page shows its empty state; `gno.land/r/gov/dao/init/v0.InitWithUsers` sets it up on dev chains.

BRICK's costs, measured on gnodev with v1.8.1: a first claim stores 11,509 bytes (1.15 GNOT of deposit at 0.0001 GNOT a byte), because a new holder adds a faucet record, a token balance and two holder index entries; a later claim stores 2,710 bytes (0.27 GNOT). The activity page shows all 100 stored events on one page for about 1.1 billion gas; it draws addresses as text links, since an identicon per address cost five times as much.
