# Bob

Bob builds realm pages. It is a UI kit for [gno.land](https://gno.land): stat cards, sortable tables, charts, badges, alerts, forms and buttons that open a wallet, all drawn by your realm's `Render` and shown by gnoweb. Realm pages need no frontend of their own; the only hosted piece is a small static signing page for wallet calls.

## Live on onyx-1

* [Gallery](https://onyx.testnets.gno.land/r/nym-bobkit001/gallery/v0): every component next to its code, example pages, icons and a playground
* [BRICK](https://onyx.testnets.gno.land/r/nym-bobkit001/bricks/v0): the demo app, a free test token whose whole page is built with Bob
* [Signing page](https://sign.gnopulse.xyz/): the static page Bob's sign buttons open

On chain the packages live under the `nym-bobkit001` namespace; this repo uses `bob` so it runs on a local gnodev as is.

```go
import (
	"gno.land/p/nym-bobkit001/chart/v0"
	"gno.land/p/nym-bobkit001/ui/v0"
)

func Render(path string) string {
	return ui.Page(
		ui.Title("My realm", "Numbers that matter"),
		ui.Stats(ui.Stat{Label: "Holders", Value: "1,234"}, ui.Stat{Label: "Supply", Value: "2.4M"}),
		chart.Bar("Claims per day", claims, chart.Options{}),
	)
}
```

## What is in the repo

| Part | Path | What it is |
| --- | --- | --- |
| UI components | `p/bob/ui/v0` | Layout, data (stat cards, sortable tables, leaderboards, timelines, record lists), app pieces (proposal cards with a vote bar, change lists, profiles, boards, permission panels), feedback, navigation, text and identity components. Every function returns markdown. |
| Charts | `p/bob/chart/v0` | Bar, grouped and stacked bar, horizontal bar, line, area, sparkline, donut, heatmap, activity calendar, gauge, uptime tracker, segment bar and bullet charts, drawn on chain as SVG. |
| Actions | `p/bob/action/v0` | Sign buttons, a review card, links to gnoweb's function pages, gnokey commands, and typed form builders. |
| SVG engine | `p/bob/svg/v0` | The small, safe SVG writer the charts and badges use, with the color palette. |
| Gallery | `r/bob/gallery/v0` | The documentation: every component live next to its code, five whole example pages (a token dashboard, a DAO, a bounty board, a network status page, and a live page reading the chain's real GovDAO and validator set), an icon browser, and a playground. |
| Demo app | `r/bob/bricks/v0` | BRICK, a free test token with a faucet, transfers and spender approvals, whose whole page is built with Bob. |
| Signing page | `web/sign/` | A static page that checks a call against the chain and hands it to Adena. |
| Deploy page | `web/deploy/` | A local page that registers a namespace and sends the packages with Adena. |
| Starter | `r/bob/dev/starter/v0` | A complete small realm to copy: a guestbook with stats, a chart, a searchable table, a form, validation and a sign button. Not deployed. |

## How signing works

gnoweb pages cannot talk to a wallet. A Bob sign button is a link to the signing page with the call in its query string:

1. The page reads the link and refuses anything it does not fully understand: an unknown chain, an unknown parameter, a path that is not a realm, a function that is not exported.
2. It asks the chain (`vm/qfuncs`) whether the function exists, and shows its real parameter names and types next to the values. A value that cannot parse as its type gets a warning.
3. It reads the chain's gas price and shows the fee, and that a storage deposit may apply.
4. Only when the visitor presses Connect and then Sign does it call Adena. Nothing is ever sent on page load.

The page only signs for the chains in its built-in table (gnoland-1, onyx-1 and a local gnodev), so a link cannot point a wallet at an RPC endpoint of its choosing. A chain can list spare RPC nodes in that table: the page reads from the main node while it is current and switches to a spare when it is down or behind (onyx-1 has one). Your wallet still broadcasts through its own node. The page refuses to run inside a frame and loads nothing from other sites.

Realms built with Bob keep the signing page address in a variable their owner can change with `SetSigner`, so the page can move hosts without a redeploy.

## Safe by default

* Arguments named `label`, `title` or `text` are plain text and always escaped. A user name cannot become a link, an image or a button.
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
* A realm's state costs a deposit of 100 ugnot per stored byte on gno.land. Prefer bounded data (capped feeds, rolling day counts) over ever-growing lists. See `r/bob/bricks/v0` for the patterns.

## Develop

```bash
scripts/setup-tools.sh   # builds gno v1.8.1 into ~/.cache/bob-tools (set BOB_TOOLS to move it)
scripts/dev.sh           # local chain + gnoweb at http://127.0.0.1:8888
scripts/test.sh          # format, lint, unit tests, filetests, page tests, consistency checks
```

To use the signing page locally, serve `web/` (for example `python3 -m http.server 8090 --bind 127.0.0.1` inside `web/`) and point a realm at it with `SetSigner("http://127.0.0.1:8090/sign/")`.

v1.8.1 is the gno version whose gnoweb onyx-1 and gnoland-1 serve, so the local preview matches the live sites.

## Deploy

See [docs/deploy.md](docs/deploy.md).

## License

Apache License 2.0. See [LICENSE](LICENSE).
