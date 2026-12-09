// Package gallery is the home of Bob, a UI kit for gno.land realm pages:
// documentation where every component is shown live next to the code
// that draws it, an icon browser, and a playground to try components
// with your own values.
package gallery

import (
	"strings"

	"gno.land/p/bob/action/v0"
	"gno.land/p/bob/ui/v0"
	"gno.land/p/nt/ownable/v0"
)

// bricksPath is the demo realm. Keep in step with r/bob/bricks.
const bricksPath = "gno.land/r/bob/bricks/v0"

var (
	pkgPath string
	owner   *ownable.Ownable
	// signer is the signing page the gallery's demo buttons open.
	signer string
)

func init(cur realm) {
	pkgPath = cur.PkgPath()
	owner = ownable.NewWithAddress(cur.Previous().Address())
}

// SetSigner points the gallery's sign buttons at another signing page.
// Owner only; an empty URL goes back to Bob's default.
func SetSigner(cur realm, url string) {
	owner.AssertOwnedBy(cur.Previous().Address())
	if url != "" && !strings.HasPrefix(url, "https://") && !strings.HasPrefix(url, "http://127.0.0.1") {
		panic("gallery: signer must be an https URL")
	}
	signer = url
}

// Owner is the address that may move the signing page.
func Owner() address { return owner.Owner() }

// Render routes: "" (home), a section slug ("layout", "data", "charts",
// "actions", "feedback", "text"), "icons" and "playground".
func Render(path string) string {
	req := ui.ParseRequest(ui.RealmURL(pkgPath), path)
	route := req.Route
	switch {
	case route == "":
		return home(req)
	case route == "icons":
		return iconsPage(req)
	case route == "playground" || strings.HasPrefix(route, "playground/"):
		return playground(req, strings.TrimPrefix(strings.TrimPrefix(route, "playground"), "/"))
	}
	for _, s := range sections() {
		if s.slug == route {
			return sectionPage(req, s)
		}
	}
	return ui.Page(
		nav(req, ""),
		ui.Empty("search", "Page not found", "The gallery has no page called "+route+".", ui.Button("Gallery home", req.Path(""))),
	)
}

func bricksURL(route string) string {
	u := ui.RealmURL(bricksPath)
	if route != "" {
		u += ":" + route
	}
	return u
}

func demoCall(fn string, args ...action.Arg) action.Call {
	return action.Call{Pkg: bricksPath, Func: fn, Args: args, Signer: signer, Gas: 50_000_000}
}

func nav(req ui.Request, active string) string {
	tabs := []ui.Tab{{Label: "Home", Href: req.Path("")}}
	for _, s := range sections() {
		tabs = append(tabs, ui.Tab{Label: s.title, Href: req.Path(s.slug)})
	}
	tabs = append(tabs,
		ui.Tab{Label: "Icons", Href: req.Path("icons")},
		ui.Tab{Label: "Playground", Href: req.Path("playground")},
	)
	crumbs := []ui.Crumb{{Label: "Bob", Href: req.Path("")}}
	if active != "" {
		crumbs[0] = ui.Crumb{Label: "Bob", Href: req.Path("")}
		crumbs = append(crumbs, ui.Crumb{Label: titleOf(active)})
	} else {
		crumbs[0].Href = ""
	}
	return ui.Page(ui.Breadcrumb(crumbs...), ui.Tabs(req.Path(active), tabs...))
}

func titleOf(slug string) string {
	switch slug {
	case "icons":
		return "Icons"
	case "playground":
		return "Playground"
	}
	for _, s := range sections() {
		if s.slug == slug {
			return s.title
		}
	}
	return slug
}

func home(req ui.Request) string {
	var cards []ui.Card
	for _, s := range sections() {
		cards = append(cards, ui.Card{Icon: s.icon, Title: s.title, Href: req.Path(s.slug), Body: ui.Text(s.intro)})
	}
	cards = append(cards,
		ui.Card{Icon: "grid", Title: "Icons", Href: req.Path("icons"), Body: ui.Text("All 497 icons gnoweb can draw, searchable, with their names.")},
		ui.Card{Icon: "edit", Title: "Playground", Href: req.Path("playground"), Body: ui.Text("Try a component with your own values and copy the code.")},
	)
	return ui.Page(
		nav(req, ""),
		ui.Hero("Bob builds realm pages",
			"A UI kit for gno.land. Stat cards, tables, charts, badges and buttons that open a wallet, all drawn by your realm's Render, with nothing to host.",
			ui.Button("Get started", req.Path("start")),
			ui.Button("See the demo app", bricksURL(""), ui.Outline),
			ui.Button("Open the playground", req.Path("playground"), ui.Outline),
		),
		ui.Section("Before and after",
			ui.Columns(
				ui.Heading(3, "Before")+ui.Paragraph("Most realm pages today are a title and a list of numbers.")+beforeSample(),
				ui.Heading(3, "After")+ui.Paragraph("The same data, a few lines of Bob later.")+sampleBar(),
			),
			afterStats(),
		),
		ui.Section("What is in the kit", ui.Cards(3, cards...)),
		ui.Section("Five lines to a better page",
			ui.CodeBlock("go", quickStart),
			ui.Paragraph("Import the packages, return "+ui.Code("ui.Page(...)")+" from Render, and gnoweb does the rest. Every function returns a markdown string, so Bob mixes with whatever your realm already writes."),
		),
		ui.Section("Safe by default",
			ui.List(
				"Text arguments are escaped: a user name cannot turn into a link, an image or a button.",
				"Markdown arguments are kept inside their component, so an unbalanced tag cannot break the page.",
				"Charts are SVG images drawn on chain, with alt text that says what they show.",
				"Sign buttons open a page that checks the call against the chain before your wallet sees it.",
			),
		),
		footer(),
	)
}

const quickStart = `import (
	"gno.land/p/bob/chart/v0"
	"gno.land/p/bob/ui/v0"
)

func Render(path string) string {
	return ui.Page(
		ui.Title("My realm", "Numbers that matter"),
		ui.Stats(ui.Stat{Label: "Holders", Value: "1,234"}, ui.Stat{Label: "Supply", Value: "2.4M"}),
		chart.Bar("Claims per day", claims, chart.Options{}),
	)
}`

func beforeSample() string {
	return "\n**Token: BRICK**  \nHolders: 1234  \nSupply: 2400000  \nClaims today: 87\n\nClaims: Mon 12, Tue 30, Wed 22, Thu 41\n"
}

func afterStats() string {
	return ui.Stats(
		ui.Stat{Label: "Holders", Icon: "users", Value: "1,234", Delta: "+12%", Trend: ui.Up, Note: "this week"},
		ui.Stat{Label: "Supply", Icon: "coins", Value: "2.4M", Note: "BRICK"},
		ui.Stat{Label: "Claims today", Icon: "gift", Value: "87"},
	)
}

func footer() string {
	return ui.Footer("Bob is open source. " + ui.Link("Read this realm's code", ui.RealmURL(pkgPath)+"$source") + " · " + ui.Link("Demo app", bricksURL("")) + " · " + ui.Link("Source on GitHub", "https://github.com/gnopulse/bob"))
}
