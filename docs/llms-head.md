# Bob

> Bob is a UI kit for gno.land realms. A realm's `Render` returns markdown and gnoweb shows it as the page; Bob's functions return that markdown, so a realm gets stat cards, sortable tables, charts, badges, alerts, forms, tabs and sign buttons that open the Adena wallet, with no frontend, no JavaScript and no CSS of its own. Charts and badges are SVG images drawn on chain.

This file is for AI assistants and developers who build realm pages with Bob. Part 1 is the guide: how Bob thinks, what to reach for, the rules gnoweb imposes, and a complete tested example. Part 2 is the full API reference of every package, generated from the source with `gno doc`. Read both before writing code: every exported function and type Bob has is listed in part 2, so if something is not there, Bob does not have it.

Repo: https://github.com/gnopulse/bob (Apache 2.0). gno version: v1.9.0, the version onyx-1 and gnoland-1 run.

## Links

- Home, Bob's front page linking every part: https://gno.land/r/nym-bobkit001/home (mainnet, once its review passes)
- Diagrams, the diagram package on real data: https://gno.land/r/nym-bobkit001/diagrams/v0 (mainnet, once its review passes). Use `diagram.Flow` for flowcharts and graphs (shared imports included), `diagram.State` for a state machine with its current state, `diagram.Tree` only for a true hierarchy (Direction Right when it has many leaves), `diagram.Sankey` for where value went, and `diagram.Sequence` for message flows; gnoweb draws the last one itself. Never write a ```mermaid block by hand from user text: `Seq` escapes it.
- Gallery, the live documentation (every component next to its code): https://gno.land/r/nym-bobkit001/gallery/v1 (mainnet) and https://onyx.testnets.gno.land/r/nym-bobkit001/gallery/v1 (onyx testnet)
  - Sections: `:start`, `:layout`, `:data`, `:charts`, `:actions`, `:feedback`, `:text`, plus `:examples` (five whole pages: a token dashboard, a DAO, a bounty board, a network status page, and a live GovDAO and validator page), `:playground` (try a component with your own values and copy the code) and `:icons` (all 497 icon names gnoweb can draw, searchable). Append the section to the gallery URL, e.g. `.../gallery/v1:charts`.
- BRICK, the demo app (a free test token with a faucet, transfers, spender approvals, a sortable holders table, an activity feed and charts, its whole page built with Bob): https://gno.land/r/nym-bobkit001/bricks/v1 (mainnet, also in the grc20reg token registry) and https://onyx.testnets.gno.land/r/nym-bobkit001/bricks/v1 (onyx)
- Optional hosted signing page, for links used outside gnoweb: https://sign.gnopulse.xyz/
- Starter realm to copy (a guestbook): `r/bob/dev/starter/v0` in the repo
- The example in this file, compiled and tested: `r/bob/dev/tipjar/v0` in the repo
- Deploying: `docs/deploy.md` in the repo

## Import paths

Bob's packages are deployed on gnoland-1 (mainnet) and onyx-1, at the same paths. You import them; you do not deploy them.

| Package | On gnoland-1 and onyx-1 | In a local gnodev started from the Bob repo |
| --- | --- | --- |
| Components | `gno.land/p/nym-bobkit001/ui/v1` | `gno.land/p/bob/ui/v1` |
| Charts | `gno.land/p/nym-bobkit001/chart/v0` | `gno.land/p/bob/chart/v0` |
| Wallet actions and forms | `gno.land/p/nym-bobkit001/action/v1` | `gno.land/p/bob/action/v1` |
| SVG engine (rarely needed directly) | `gno.land/p/nym-bobkit001/svg/v0` | `gno.land/p/bob/svg/v0` |

The package names are `ui`, `chart`, `action` and `svg` whichever path you use. The reference in part 2 shows the `bob` paths; on gnoland-1 or onyx, replace `gno.land/p/bob/` with `gno.land/p/nym-bobkit001/`. Mainnet has only the current packages (ui and action v1, chart and svg v0); the v0 ui and action are on onyx only.

## How Bob works

1. **Every function returns a string of markdown.** `Render(path string) string` returns what you build. You can mix Bob's output with your own markdown freely.
2. **Block components** (Title, Section, Stats, Table, Alert, charts and so on) end with a blank line, so they concatenate safely. **Inline components** (Badge, Icon, Button, Link, Bold, Code, Mark) return one line and go inside paragraphs, table cells and lists. Use `ui.Page(blocks...)` to join blocks; it is plain concatenation with the spacing fixed.
3. **Text versus markdown arguments: the safety contract.** Each argument is documented as either *text* or *markdown*.
   - *Text* (labels, titles, `Stat.Value`, `Record.Summary`, most struct fields marked `// text`) is always escaped. A user's name or message there cannot become a link, an image, a heading, a button, a profile link (`@name` or a bare `g1` address) or a formula (`$...$`). Pass raw user input to text arguments directly.
   - *Markdown* (card bodies, table cells, section bodies, `Alert` body, `KeyValue` values, `Details` body) is trusted. Build it from other Bob components. Never put user input there raw: wrap it with `ui.Text(s)` (inline, one line, everything escaped) or `ui.UserMarkdown(s)` (keeps paragraphs, emphasis, links and code but no headings, tables or gno-* tags; `@name` mentions and `$...$` math still work there, as a user writing markdown expects).
   - Whatever a markdown argument holds, it cannot break out of its component: a table cell cannot add a column, a card body cannot close its card, an open code fence is closed.
4. **Links are sanitized.** `ui.Link`, `ui.Button` and every `Href` accept relative paths, https, http and mailto; anything else (`javascript:`, `data:`, `//host`) is dropped.
5. **Charts and badges are images.** They are SVG documents embedded as base64 data URIs, with alt text that says what they show. Their colors are chosen to read on both gnoweb's light and dark themes, because an image cannot follow the theme switch.
6. **Pages are free to load but have a ceiling.** Rendering is a query: visitors pay nothing. A single render may use at most 3,000,000,000 gas and return at most 8 MiB. Charts cap their own data (see the chart section) so their cost stays bounded.

## Routing, URLs and input

gnoweb calls `Render` with everything after the realm path and a colon: `/r/you/app/v0:holders?sort=balance&page=2` calls `Render("holders?sort=balance&page=2")`.

```go
var pkgPath string

func init(cur realm) { pkgPath = cur.PkgPath() }

func Render(path string) string {
	req := ui.ParseRequest(ui.RealmURL(pkgPath), path)
	switch req.Route {
	case "":
		return home(req)
	case "holders":
		return holders(req)
	}
	return ui.Empty("search", "Page not found", "", ui.Button("Home", req.Path("")))
}
```

- `req.Route` is the part before `?`; `req.Get`, `req.Has`, `req.Int(key, def, min, max)` and `req.Bool` read the query. `req.Int` clamps, so a hand-edited URL cannot ask for page 1,000,000.
- `req.Path("holders", "page", "2")` builds a link to a route; `req.With("page", "3")` keeps the current route and query and replaces one value (an empty value removes the key). Use `req.With` for pagers and filters so other query values survive.
- **Forms.** `action.Form{Path: "send", Fields: ...}.String()` renders a gnoweb form. Without `Exec`, submitting it reloads your realm at `Path` with the fields in the query, which you read with `req`. That is how a page takes input: searches, filters, and the arguments of a call to review before signing. With `Exec: "FuncName"`, submitting calls that function: Adena catches the submit and opens the call to approve, and without Adena gnoweb shows the gnokey command, filled in as the visitor types. Field types: `Input` (Type text, number, email, tel or password), `TextArea` (2 to 10 rows), `Select`, `Radio`, `Checkbox`. For input the visitor types, the usual flow is a form without `Exec` that leads to a review page with a sign button, so the realm can validate first.
- **Pagination:** `ui.Pager(current, total, func(p int) string { return req.With("page", strconv.Itoa(p)) })`. Nothing shows when there is one page.
- **Sorting:** give `ui.Table` columns a `SortKey`, set `SortBy` and `Desc` from the query, and a `SortLink` that returns the URL for a key and order. Headers become sort links that flip the order when clicked again. You still sort the rows yourself.
- **Tabs:** `ui.Tabs(req.Path(req.Route), ui.Tab{Label: "Overview", Href: req.Path("")}, ...)`; the tab whose Href equals the first argument is filled.

## Wallet actions: sign buttons

A Bob sign button is a link to the function's `$help` page on the same site, with the call filled in: `/r/you/app/v1$help&func=Transfer&to=g1...&amount=1000000&.send=5000000ugnot`. Adena's Gno Connect, built into the Adena extension, watches gno.land pages: when a visitor clicks such a link, Adena stops the navigation and opens the call to approve, so the visitor stays on your page. It does the same for a gnoweb form with `Exec` and for a `$help` link opened directly.

- Adena acts on gno.land and the onyx testnet, reading the network from the page, and on a local gnodev (127.0.0.1:8888) only while Adena itself is set to that local network (RPC `http://127.0.0.1:26657`, chain ID `dev`).
- Without Adena, the link opens gnoweb's own function page, which shows the call and the gnokey command. That page is gnoweb's, not your realm's, so it does not look like your page.
- Adena estimates gas itself; `Gas` is used for the gnokey command and the hosted signing page.
- Arguments are percent-encoded with spaces as `%20` (Adena does not read `+` as a space). Coins sent go in `.send`, a deposit cap in `.max_deposit`.

```go
c := action.Call{
	Pkg:  pkgPath,                    // a gno.land/r/ realm path; usually your own
	Func: "Transfer",                 // an exported function
	Args: []action.Arg{action.A("to", "g1..."), action.A("amount", "1000000")},
	Send: "5000000ugnot",             // optional coins sent with the call
	Gas:  50_000_000,                 // optional; DefaultGas (30,000,000) when 0; for gnokey and the signing page
	// MaxDeposit: "1000000ugnot",  // optional cap on the storage deposit
	// Signer: action.HostedSigner,   // optional: use a signing page instead of Adena on $help
}
page := ui.Page(
	action.SignButton("Send", c),                  // a button that opens the call in Adena
	action.SignButton("Send (outlined)", c, ui.Variant(ui.Caution), ui.Outline),
	action.Review("Check the transfer", c),        // network, realm, function, each argument, coins, then the button and the gnokey command folded
	action.HelpLink("Run it with gnokey", c),      // a link to gnoweb's own function page, prefilled
)
cmd := c.Command("mykey") // the gnokey command as text
url := c.HelpURL()        // the bare $help link the button uses, "" if the call is invalid
```

- **Every argument is a string**, in the function's parameter order, named as in its signature. Numbers are decimal (`"1000000"`), addresses are `g1...` strings, booleans are `"true"` or `"false"`. Adena converts them to the function's real types.
- **The name matters.** Adena matches each value to the function's parameter by `Arg.Name`, and gnoweb prefills its function page by it. Use the exact parameter name.
- **Limits** (`Call.Validate` enforces them): at most 16 arguments, each at most 1,024 bytes; gas from 1 to 1,000,000,000; `Send` must be coins like `1000ugnot`; the chain must be known. An invalid call renders as a visible warning in place of the button, never as a broken link.
- **Gas** is paid in full whether used or not. 30M covers a typical call including loading a realm with several imports (about 6M alone). Measure your heaviest call with gnodev and set `Gas` with some margin; BRICK sets 50M for calls that measure about 12.5M.
- **Review before signing anything the visitor typed.** Pattern: a form (no `Exec`) leads to a route; that route validates the input with the same check the function uses, shows `ui.Alert(ui.Warning, ...)` and the form again on error, and otherwise shows `action.Review(...)` and the form folded in `ui.Details`. The starter and the example below do exactly this.
- **A signing page instead of Adena on `$help`.** Set `Call.Signer` to `action.HostedSigner` (`https://sign.gnopulse.xyz/`) or your own page, for links that must work outside gnoweb (an email, another website). It must be https, or http on 127.0.0.1 or localhost for testing, with no query. That page checks the function against the chain and shows its types, the fee and a deposit warning before calling Adena, and signs only for `gnoland-1`, `onyx-1` and `dev`, which `action.Networks()` mirrors. `c.SignURL()` gives the link; its parameters are `chain`, `pkg`, `func`, then `arg` and `name` in pairs, optional `send`, `gas`.
- **Storage deposits.** A call that stores new data locks 100 ugnot per stored byte on gno.land, on top of the fee. Bounded data (capped lists, rolling day counts) keeps that small. Tell visitors when a call stores a lot.

## Which component do I use?

| I want | Use |
| --- | --- |
| The page heading | `ui.Title(title, subtitle)`: the only level-1 heading |
| A banner with a call to action | `ui.Hero(title, text, ui.Button(...))` |
| A titled section (listed in the page's table of contents) | `ui.Section(title, body...)`; `ui.Heading(level, s)` for a bare heading |
| Headline numbers | `ui.Stats(ui.Stat{Label, Value, Icon, Delta, Trend, Note, Href}...)`: three per row, four as two by two |
| Side by side content | `ui.Columns(col1, col2, ...)`; `ui.Grid(perRow, cells...)` for many equal cells |
| Boxes with a title, link and body | `ui.Card{...}.String()`, `ui.Cards(perRow, cards...)`; `ui.Frame(body...)` for a plain bordered box |
| A data table | `ui.Table{Columns, Rows, Empty, SortBy, Desc, SortLink}.String()` |
| A phone-friendly list of items with details | `ui.Records(ui.Record{Summary, Kind, When, Fields, Links}...)` |
| A ranking with medals and score bars | `ui.Leaderboard(entries...)`, later pages `ui.LeaderboardPage(start, leader, entries...)` |
| History or a changelog | `ui.Timeline(ui.Event{...}...)` |
| Progress through steps | `ui.Steps(ui.Step{...}...)` |
| A percentage bar | `ui.Progress(value, max, label, width)` |
| A status in a table cell | `ui.Mark(kind, text)` (reads at any width) |
| A status dot outside tables | `ui.Status(kind, text)` |
| Small colored labels | `ui.Badge(label, kind)`, `ui.Pill(label, value, kind)`, several on one line: `ui.Badges(ui.B(...), ui.BP(...))` |
| A callout | `ui.Alert(kind, title, body)`, collapsed: `ui.FoldedAlert(...)` |
| Something to expand | `ui.Details(summary, body, open)` |
| An empty list or a 404 | `ui.Empty(icon, title, text, action)` |
| Navigation | `ui.Tabs`, `ui.Breadcrumb`, `ui.Pager`, `ui.Button`, `ui.Buttons(...)` for a row |
| A governance proposal | `ui.Proposal{...}.String()`, vote split alone: `ui.VoteBar(yes, no, abstain, quorum)` |
| What a proposal or upgrade changes | `ui.Changes(ui.Change{Field, Before, After}...)` |
| Who can do what in your realm | `ui.Permissions(ui.Permission{Who, Can, Limit, Action, Kind}...)` |
| A kanban board | `ui.Board(ui.Lane{Title, Cards}...)`, at most four lanes |
| A member or person | `ui.Profile{...}.String()` |
| An address | `ui.Address(addr)` (identicon and short address), with a name: `ui.User(addr, name)`, as text: `ui.ShortAddress(addr)`, picture only: `ui.Identicon(seed, size)` |
| Labeled values | `ui.KeyValue(label, value, ...)` |
| An icon | `ui.Icon(name)`, meaningful to screen readers: `ui.IconLabel(name, label)`; names in the gallery's `:icons` |
| Numbers | `ui.Number(1234567)` → 1,234,567; `ui.Amount(1234500000, 6)` → 1,234.5; `ui.Compact(5.6e6)` → 5.6M; `ui.Decimal(f, n)`; `ui.Percent(0.123, 1)` → 12.3%; `ui.Plural(n, "member", "members")`; `ui.Ago(seconds)` → 3h ago |
| Text | `ui.Paragraph(s)` (plain), `ui.Markdown(md)` (trusted), `ui.UserMarkdown(s)` (a user's post), `ui.Text(s)` (escape for inline), `ui.Bold`, `ui.Italic`, `ui.Code`, `ui.CodeBlock(lang, s)`, `ui.Quote`, `ui.List`, `ui.NumberedList`, `ui.Link`, `ui.Divider()`, `ui.Footer(md)` |
| A wallet action | `action.SignButton`, `action.Review`, `action.HelpLink`, `Call.Command` |
| Input | `action.Form{Path, Exec, Fields}` with `action.Input`, `TextArea`, `Select`, `Radio`, `Checkbox` |
| A custom SVG drawing | `svg.New(w, h)` then `Rect`, `Circle`, `Line`, `Polyline`, `Path`, `Text`, and `.Image(alt)`; colors from `svg.Series` |

`Kind` is one of `ui.Note`, `ui.Info`, `ui.Tip`, `ui.Success`, `ui.Warning`, `ui.Caution`, and sets the color and icon of alerts, badges, marks, records, timeline events and button variants.

## Charts

| I want | Use |
| --- | --- |
| Values per label (claims per day) | `chart.Bar(title, []chart.Point{{"Mon", 12}, ...}, o)` |
| Several series per label | `chart.Bars(title, labels, []chart.Series{...}, o)`, stacked with `o.Stacked` |
| A ranking or long labels | `chart.HBar(title, points, o)` |
| A trend over time | `chart.Line(title, labels, series, o)`, filled with `o.Area` |
| A tiny trend in a cell or stat card | `chart.Sparkline(values, width, height)` |
| Shares of a whole | `chart.Donut(title, points, o)`, or one bar: `chart.Segments(title, points, o)` (better when space is short) |
| Activity by two dimensions (weekday by hour) | `chart.Heatmap(title, rows, cols, values, o)` |
| A GitHub-style year of activity | `chart.Calendar(title, start, values, o)` |
| A value against a maximum | `chart.Gauge(title, value, max, warn, o)` |
| A value against a target (votes toward quorum) | `chart.Bullet(title, value, target, max, o)` |
| Uptime or health over intervals | `chart.Tracker(title, []chart.Tick{{"Dec 9", chart.OK}, ...}, o)` |

`chart.Options{}` is a sensible default. Width defaults to 640 (160 to 1200), Height to 260 (80 to 800). `Format` is `chart.Compact` (default, 1.2k), `chart.Integer`, `chart.Decimal` or `chart.Percent` (0.25 → 25%); `Prefix` and `Suffix` wrap every value (`Suffix: " GNOT"`). `ShowValues`, `HideGrid`, `HideLegend`, `Colors`. Long data is merged into buckets (line charts keep 240 points by default, at most 1,000; bar charts 60, at most 200; set with `MaxPoints`); set `Sum: true` for counts so a bucket adds up, and leave it off for levels such as balances, where the average is honest. Donuts and segments merge beyond eight parts into "Other"; heatmaps draw at most 31 by 60 cells; calendars the last 371 days; trackers the last 90 ticks. Every chart's alt text states what it shows.

## gnoweb rules Bob works around (follow them too)

- **Columns do not nest.** `Stats`, `Cards`, `Grid` and `Board` are column layouts already: put them at the top level, never inside `ui.Columns`.
- **Images are blocks.** Two images never share a line, which is why `Badges` draws a whole row as one image. Do not try to put two badges side by side yourself.
- **gnoweb adds an icon after every link to a user (`/u/...`) or another realm**, and after a block image it lands on top of the image. Bob's address chips are therefore not links; link an address only to a page in your own realm, which gets no icon (BRICK links holders to its own `:account?addr=...` route).
- **Images cannot follow the theme switch.** Use Bob's colors (`svg.Series`, the `Kind`s) in custom drawings; they read on both themes.
- **On a phone** columns stack and tables squeeze to the screen, breaking words rather than scrolling. Keep tables to about three columns, keep image chips out of cells next to long text, use `ui.Mark` rather than `ui.Status` in tables, and prefer `ui.Records` for anything wide.
- **The folded line of a details block is plain text**, so `Record.Summary` and `Details` summaries take no links, icons or bold.
- **No hover, popover, toast, modal or drag and drop.** Turn them into links, folded details, review pages and signed calls (a board moves a card with a call).
- **Keep stat values short** (`2.4M`) and put the unit in `Stat.Note`.
- **Only one level-1 heading** per page (`ui.Title`); `ui.Section` and `ui.Heading` at level 2 and deeper appear in gnoweb's table of contents.

## Realm habits that pair with Bob

- **Bound your state.** Every stored byte locks a deposit. Keep capped lists (drop the oldest), counts per day for charts rather than every event, and `avl.Tree` indexes for sorted, paged reads (`IterateByOffset`) instead of sorting everything in `Render`.
- **Validate once, use twice.** Write a `check(input) string` that returns a message; call it in the function (panic with the message) and on the review page (show it in an alert). Visitors see the error before paying.
- **Keep `pkgPath` from `init`** (`cur.PkgPath()`) for `Call.Pkg` and `ui.RealmURL`, so the realm works under any namespace without edits.
- **Guard who may call.** `cur.Previous().IsUser()` to accept only wallets, `ownable` for owner-only functions, and show those powers with `ui.Permissions`.

## Develop, test and deploy

```bash
git clone https://github.com/gnopulse/bob && cd bob
scripts/setup-tools.sh   # builds gno v1.9.0 into ~/.cache/bob-tools
scripts/dev.sh           # local chain + gnoweb at http://127.0.0.1:8888 with every Bob package loaded; edits reload
scripts/test.sh          # fmt, lint, unit tests, filetests, signing page tests, consistency checks
```

- Put your realm under `r/bob/<app>/v0` with a `gnomod.toml` (`module = "gno.land/r/bob/<app>/v0"`, `gno = "0.9"`), restart `scripts/dev.sh`, open `http://127.0.0.1:8888/r/bob/<app>/v0`. The fastest start is copying `r/bob/dev/starter/v0`.
- Test pages with plain Go-style tests that call `Render` for each route and check for key text (see `starter_test.gno`), and `gno test ./r/bob/<app>/v0`.
- To see sign buttons open Adena locally, add a custom network in Adena (RPC `http://127.0.0.1:26657`, chain ID `dev`) and switch to it.
- To deploy on gnoland-1 or onyx, switch imports to `gno.land/p/nym-bobkit001/...`, set the module path to a namespace you own (a name registered at `r/sys/namereg/v0`, of the form `nym-<5 to 13 letters><3 digits>`, or your address `gno.land/r/g1.../`) and send it with Adena or `gnokey maketx addpkg`. Both chains run in inert mode: new code waits until one of its package approvers enables it. Code on gno.land is permanent: a path cannot be changed or removed, so version paths (`/v0`, `/v1`).

## Mistakes to avoid

- Putting user input in a markdown argument without `ui.Text` or `ui.UserMarkdown`.
- Nesting `Stats`, `Cards`, `Grid` or `Board` inside `Columns`.
- Making `Arg` values anything but strings, or giving them in a different order from the function's parameters.
- Pointing `Call.Pkg` at a `p/` package (only realms can be called) or calling an unexported function.
- Using a `gno.land/p/bob/...` import on gnoland-1 or onyx (it does not exist there) or a `nym-bobkit001` import in a local gnodev started from the repo.
- Giving a form `Exec` when the input needs checking first. An `Exec` form calls the function straight away; validate on a review page instead.
- Wide tables on phones, long stat values, links in `Record.Summary`.
- Unbounded slices or maps that grow with every call, and sorting all data inside `Render`.
- Inventing functions. If it is not in part 2, it does not exist; compose it from what does, or draw it with `svg`.

## Complete example

A tip jar: an overview page with stat cards, a paged table and a chart, and a send page with a form, validation and a reviewed sign button that sends GNOT with the call. This exact file is `r/bob/dev/tipjar/v0/tipjar.gno` in the repo, where it is compiled and tested.

