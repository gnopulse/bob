# Bob

Bob builds realm pages. It is a UI kit for [gno.land](https://gno.land): stat cards, sortable tables, charts, badges, alerts, forms and sign buttons that open the Adena wallet, all drawn by your realm's `Render` and shown by gnoweb. Realm pages need no frontend, server or JavaScript of their own.

## Live on gno.land and onyx-1

| | gno.land mainnet (gnoland-1) | onyx-1 testnet |
| --- | --- | --- |
| Gallery: every component next to its code, example pages, icons and a playground | [gno.land/r/nym-bobkit001/gallery/v1](https://gno.land/r/nym-bobkit001/gallery/v1) | [onyx](https://onyx.testnets.gno.land/r/nym-bobkit001/gallery/v1) |
| Home: Bob's front page, linking every part and package | [gno.land/r/nym-bobkit001/home](https://gno.land/r/nym-bobkit001/home) | [onyx](https://onyx.testnets.gno.land/r/nym-bobkit001/home) |
| Diagrams: flowcharts, a live state diagram and Sankey chart, trees and sequence diagrams | [gno.land/r/nym-bobkit001/diagrams/v0](https://gno.land/r/nym-bobkit001/diagrams/v0) | [onyx](https://onyx.testnets.gno.land/r/nym-bobkit001/diagrams/v0) |
| BRICK: the demo app, a free token whose whole page is built with Bob | [gno.land/r/nym-bobkit001/bricks/v1](https://gno.land/r/nym-bobkit001/bricks/v1) | [onyx](https://onyx.testnets.gno.land/r/nym-bobkit001/bricks/v1) |

On mainnet BRICK is also listed in the token registry (`r/nt/grc20reg/v0`), so wallets can show it.

v1 is current. The v0 packages and realms stay on chain, since code there is permanent, but new realms should import v1.

On chain the packages live under the `nym-bobkit001` namespace; this repo uses `bob` so it runs on a local gnodev as is.

```go
import (
	"gno.land/p/nym-bobkit001/chart/v0"
	"gno.land/p/nym-bobkit001/ui/v1"
)

func Render(path string) string {
	return ui.Page(
		ui.Title("My realm", "Numbers that matter"),
		ui.Stats(ui.Stat{Label: "Holders", Value: "1,234"}, ui.Stat{Label: "Supply", Value: "2.4M"}),
		chart.Bar("Claims per day", claims, chart.Options{}),
	)
}
```

## Use Bob in your realm

Bob's packages are already on gno.land and onyx-1, so you only deploy your own realm. Every component, with its code, is in the [gallery](https://gno.land/r/nym-bobkit001/gallery/v1); use the playground there to try values before you write them.

**1. Import the packages.** The path depends on where your realm runs:

| Where | Import |
| --- | --- |
| gnoland-1 or onyx-1 | `gno.land/p/nym-bobkit001/ui/v1`, `action/v1`, `chart/v0` and `diagram/v0` |
| A local gnodev started from this repo | `gno.land/p/bob/ui/v1`, `action/v1`, `chart/v0` and `diagram/v0` |

`chart` and `svg` had no changes, so they stay at v0.

**2. Draw your page.** `Render` returns what Bob's functions return; each one is markdown, so you can mix them with your own text. See the snippet above.

**3. Add a sign button.** The button opens the call in Adena, right on your page; the visitor checks it there and approves. Nothing else is needed: no server, no script, no setup.

```go
var pkgPath string

func init(cur realm) { pkgPath = cur.PkgPath() }

func Claim(cur realm, amount int) { /* ... */ }

func Render(path string) string {
	claim := action.Call{Pkg: pkgPath, Func: "Claim", Args: []action.Arg{action.A("amount", "100")}}
	return ui.Page(
		ui.Title("Faucet", "Free test tokens"),
		action.SignButton("Claim 100", claim),
	)
}
```

`Args` go in the function's parameter order, named as in its signature. For anything the visitor types, show the call back first with `action.Review` on the page a form leads to; the starter does this.

**4. Start from the starter.** [`r/bob/dev/starter/v0`](r/bob/dev/starter/v0/starter.gno), built on v1, is a complete small realm: a guestbook with stat cards, a chart, a searchable paged list, a form with validation and a reviewed sign button.

![The starter realm](docs/starter.png)

To build on it, copy the folder to `r/bob/<yourapp>/v0`, rename the module in its `gnomod.toml` and the package, run `scripts/dev.sh` and open `http://127.0.0.1:8888/r/bob/<yourapp>/v0`. Edits reload on save.

**5. Deploy it.** Switch the imports to the `nym-bobkit001` paths, set the module to a path you own (a registered name, or your address as `gno.land/r/g1.../`), then send it with Adena or gnokey:

```bash
sed -i '' 's#gno.land/p/bob/#gno.land/p/nym-bobkit001/#g' *.gno   # on Linux: sed -i
gnokey maketx addpkg -pkgdir . -pkgpath gno.land/r/<you>/<yourapp>/v0 \
  -gas-fee 400000ugnot -gas-wanted 200000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land -broadcast <key>
```

For mainnet use `-chainid gnoland-1 -remote https://rpc.gno.land`. Test on onyx first: code on gno.land is permanent.

Onyx holds new code until one of its package approvers enables it; [docs/deploy.md](docs/deploy.md) covers namespaces, inert mode and costs.

Using an AI assistant? Point it at [`llms.txt`](llms.txt): it holds the guide, the gnoweb rules, a tested example and every function Bob has.

## What is in the repo

| Part | Path | What it is |
| --- | --- | --- |
| UI components | `p/bob/ui/v1` | Layout, data (stat cards, sortable tables, leaderboards, timelines, record lists), app pieces (proposal cards with a vote bar, change lists, profiles, boards, permission panels), feedback, navigation, text and identity components. Every function returns markdown. |
| Charts | `p/bob/chart/v0` | Bar, grouped and stacked bar, horizontal bar, line, area, sparkline, donut, heatmap, activity calendar, gauge, uptime tracker, segment bar and bullet charts, drawn on chain as SVG. |
| Diagrams | `p/bob/diagram/v0` | Flowcharts and state diagrams laid out on chain (loops, labels, the current state marked), trees and Sankey charts, in the visitor's light or dark theme, and Mermaid sequence diagrams that gnoweb draws in the page's theme, with every label escaped. Nodes can link to pages, and each diagram has a text version for screen readers. |
| Actions | `p/bob/action/v1` | Sign buttons that open Adena, a review card, links to gnoweb's function pages, gnokey commands, and typed form builders. |
| SVG engine | `p/bob/svg/v0` | The small, safe SVG writer the charts and badges use, with the color palette. |
| Gallery | `r/bob/gallery/v1` | The documentation: every component live next to its code, five whole example pages (a token dashboard, a DAO, a bounty board, a network status page, and a live page reading the chain's real GovDAO and validator set), an icon browser, and a playground. |
| Diagrams page | `r/bob/diagrams/v0` | The diagram package on real data: the BRICK claim state of any address and where its BRICK went, a flowchart into the gallery, Bob's imports, a site map and what a sign button does. |
| Home | `r/bob/home` | Bob's front page: what Bob is, the gallery, BRICK, each package with its import path, the starter and `llms.txt`. gnoweb links the namespace's page to it. The owner can add links to new packages with `AddLink`; nothing else on it changes. |
| Demo app | `r/bob/bricks/v1` | BRICK, a free test token with a faucet, transfers and spender approvals, whose whole page is built with Bob. It has no owner. |
| Signing page | `web/sign/` | An optional static page that checks a call against the chain and hands it to Adena, for links shared outside gnoweb. v0 buttons use it. |
| Deploy page | `web/deploy/` | A local page that registers a namespace and sends the packages with Adena. |
| Starter | `r/bob/dev/starter/v0` | A complete small realm to copy: a guestbook with stats, a chart, a searchable table, a form, validation and a sign button. Not deployed. |
| Tip jar | `r/bob/dev/tipjar/v0` | The complete example in `llms.txt`: GNOT sent with a call, a paged table, a chart and a reviewed sign button. Not deployed. |
| AI guide | `llms.txt` | Everything an AI assistant needs to build with Bob: the guide, the rules, a tested example and the full API reference. Regenerate with `scripts/gen-llms.sh`. |

## How signing works

A Bob sign button is a link to the function's `$help` page on the same site, with the call filled in:

```
/r/you/app/v1$help&func=Transfer&to=g1...&amount=2500000&.send=1000000ugnot
```

Adena's Gno Connect watches gno.land pages. When a visitor clicks such a link, Adena stops the navigation and opens the call for the visitor to check and approve, so they stay on your page. It does the same for a gnoweb form with `Exec`, and for a `$help` link opened directly, such as one shared in a chat.

* Adena acts only on the gnoweb sites it knows: gno.land and onyx, whose network it reads from the page, and a local gnodev while Adena itself is set to that local network.
* Without Adena, the link opens gnoweb's function page, which shows the call and the gnokey command to run it.
* Adena estimates the gas itself. `Call.Gas` is used for the gnokey command and the signing page.
* Values are percent-encoded with spaces as `%20`, which Adena and gnoweb both read back exactly. Coins sent go in `.send`, a deposit cap in `.max_deposit`.

A call can instead go to a signing page with `Signer: action.HostedSigner` (or your own page's URL). That page, in `web/sign/`, checks the function against the chain, shows its real parameter types, the fee and a deposit warning, and only then calls Adena. Use it for links that must work outside gnoweb. It signs only for the chains in its built-in table, refuses to run in a frame and loads nothing from other sites.

## Safe by default

* Arguments named `label`, `title` or `text` are plain text and always escaped. A user name cannot become a link, an image, a button, a mention, a profile link or a formula: v1 also escapes `@`, `$` and full `g1` addresses, which gnoweb would otherwise turn into links and math.
* Arguments named `body` or `md` are markdown you trust. Bob keeps them inside their component, closing any tag or code fence they leave open. Wrap user input in `ui.Text` or `ui.UserMarkdown`.
* Links go through gno's URL sanitizer: `javascript:` and friends are dropped.
* Charts and badges are SVG images whose text is escaped and whose attributes are filtered. They carry alt text that says what they show.

## Things worth knowing about gnoweb

* Images are blocks: two images never share a line. Bob draws badge groups, status dots and address chips as one image each.
* gnoweb puts its own icon after every link to a user (`/u/...`) or to another realm, and after a block image it lands on top of the image. Bob's address chips are therefore plain images; link them only to pages in your own namespace, which get no icon (BRICK does this).
* Columns do not nest. `Stats`, `Cards` and `Grid` are column layouts, so place them outside `ui.Columns`.
* Images cannot follow the theme switch, so chart colors are picked to read on both the light and the dark background (`scripts/check_palette.py` checks the contrast).
* Keep stat values short (`2.4M`) and put the unit in `Note`.
* On a phone gnoweb stacks columns and squeezes tables to the screen, breaking words mid-letter rather than scrolling, and images in a cell shrink with their text. Keep tables to about three columns, keep image chips out of cells next to long text, and use `Mark` instead of the `Status` chip in a table. `Changes` and `Permissions` are lists for this reason.
* The folded line of a details block (and so of a `Records` entry) is plain text: no links, icons or bold.
* There is no hover, popover, toast or drag and drop. Bob turns those patterns into links, folded details and signed calls: a board moves a card with a call, a confirmation is a review page.
* A realm's state costs a deposit of 100 ugnot per stored byte on gno.land. Prefer bounded data (capped feeds, rolling day counts) over ever-growing lists. See `r/bob/bricks/v1` for the patterns.

## Develop

```bash
scripts/setup-tools.sh   # builds gno v1.9.0 into ~/.cache/bob-tools (set BOB_TOOLS to move it)
scripts/dev.sh           # local chain + gnoweb at http://127.0.0.1:8888
scripts/test.sh          # format, lint, unit tests, filetests, page tests, consistency checks
```

To see Adena open from a local page, add a custom network in Adena with RPC `http://127.0.0.1:26657` and chain ID `dev`, and switch to it. Without that, sign buttons open gnoweb's function page. To try the signing page locally, serve `web/` (`python3 -m http.server 8090 --bind 127.0.0.1` inside `web/`) and set `Call.Signer` to `http://127.0.0.1:8090/sign/`.

v1.9.0 is the gno version onyx-1 and gnoland-1 run, so local checks apply the chain's own type rules.

## Deploy

See [docs/deploy.md](docs/deploy.md).

## License

Apache License 2.0. See [LICENSE](LICENSE).
