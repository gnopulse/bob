// Package kitchen renders every ui component on one page, for checking how
// they look in gnoweb. It is a development aid and is not deployed.
package kitchen

import (
	"gno.land/p/bob/chart/v0"
	"gno.land/p/bob/ui/v0"
)

func Render(path string) string {
	req := ui.ParseRequest("/r/bob/dev/kitchen/v0", path)
	link := func(p int) string { return req.With("page", ui.Number(int64(p))) }
	return ui.Page(
		ui.Breadcrumb(ui.Crumb{Label: "Bob", Href: "/r/bob/dev/kitchen/v0"}, ui.Crumb{Label: "Kitchen sink"}),
		ui.Title("Kitchen sink", "Every Bob component, as gnoweb renders it."),
		ui.Hero("Build realm pages that look like apps", "Cards, charts, tables and one-click actions, in a few lines of Gno.",
			ui.Button("Open the gallery", "/r/bob/dev/kitchen/v0"),
			ui.Button("Read the source", "/r/bob/dev/kitchen/v0$source", ui.Outline)),
		ui.Tabs(req.With("tab", "overview"),
			ui.Tab{Label: "Overview", Href: req.With("tab", "overview")},
			ui.Tab{Label: "Holders", Href: req.With("tab", "holders")},
			ui.Tab{Label: "Activity", Href: req.With("tab", "activity")}),
		ui.Section("Stats"),
		ui.Stats(
			ui.Stat{Label: "Holders", Value: "1,234", Icon: "users", Delta: "+12%", Trend: ui.Up, Note: "this week"},
			ui.Stat{Label: "Supply", Value: "2.4M", Icon: "coins", Note: "BRICK in circulation"},
			ui.Stat{Label: "Claims today", Value: "87", Icon: "gift", Delta: "-4%", Trend: ui.Down},
			ui.Stat{Label: "Transfers", Value: "5,610", Icon: "swap", Delta: "0%", Note: "flat"},
		),
		ui.Section("Cards"),
		ui.Cards(3,
			ui.Card{Icon: "grid", Title: "Layout", Href: "/r/bob/dev/kitchen/v0", Body: "Headers, sections, columns, grids and cards."},
			ui.Card{Icon: "chart-bar", Title: "Charts", Body: "Bar, line, area, sparkline and donut charts, drawn on chain."},
			ui.Card{Icon: "hand", Title: "Actions", Body: "Buttons that open Adena with the call filled in.", Footer: ui.Badge("New", ui.Success)},
			ui.Card{Icon: "table", Title: "Tables", Body: "Sortable, paginated tables."},
		),
		ui.Section("Charts"),
		chart.Bar("Claims per day", []chart.Point{{"Mon", 12}, {"Tue", 30}, {"Wed", 22}, {"Thu", 41}, {"Fri", 38}, {"Sat", 17}, {"Sun", 25}}, chart.Options{ShowValues: true}),
		chart.Line("Holders over time", days(30), []chart.Series{{Name: "Holders", Values: growth(30, 40, 9)}}, chart.Options{Area: true}),
		chart.Line("Volume by token", days(14), []chart.Series{{Name: "BRICK", Values: growth(14, 300, 41)}, {Name: "GNOT", Values: growth(14, 520, 17)}, {Name: "GNS", Values: growth(14, 120, 63)}}, chart.Options{Suffix: " GNOT"}),
		ui.Columns(
			chart.Donut("Supply by holder", []chart.Point{{"Treasury", 400000}, {"alice", 120000}, {"bob", 90000}, {"carol", 30000}, {"Others", 60000}}, chart.Options{Width: 420}),
			chart.HBar("Top realms by calls", []chart.Point{{"r/gnoswap/router", 48210}, {"r/bob/bricks", 21400}, {"r/gnoland/boards2", 9800}, {"r/sys/users", 4100}}, chart.Options{Width: 420, Format: chart.Integer}),
		),
		chart.Bars("Deposits vs withdrawals", []string{"W1", "W2", "W3", "W4", "W5", "W6"}, []chart.Series{{Name: "Deposits", Values: []float64{40, 52, 61, 48, 70, 82}}, {Name: "Withdrawals", Values: []float64{20, 31, 25, 40, 33, 29}}}, chart.Options{}),
		chart.Bars("Fees by source (stacked)", []string{"Jan", "Feb", "Mar", "Apr", "May"}, []chart.Series{{Name: "Swaps", Values: []float64{12, 18, 25, 22, 30}}, {Name: "Mints", Values: []float64{5, 7, 6, 9, 12}}, {Name: "Other", Values: []float64{2, 3, 2, 4, 3}}}, chart.Options{Stacked: true, ShowValues: true, Prefix: "$"}),
		ui.Table{Columns: []ui.Column{{Title: "Token"}, {Title: "Price", Align: ui.Right}, {Title: "7d"}}, Rows: [][]string{
			{"BRICK", "0.42", chart.Sparkline(growth(20, 30, 5), 0, 0)},
			{"GNS", "1.10", chart.Sparkline([]float64{9, 8, 8.5, 7, 6.2, 6.8, 5.9}, 0, 0)},
		}}.String(),
		chart.Bar("Empty chart", nil, chart.Options{Height: 160}),
		ui.Section("Badges and status"),
		ui.Paragraph("Inline pieces for tables and lists:"),
		ui.Badges(ui.B("Live", ui.Success), ui.B("Beta", ui.Info), ui.B("Paused", ui.Warning), ui.B("Failed", ui.Caution), ui.B("Draft", ui.Note), ui.B("New", ui.Tip)),
		ui.Badges(ui.BP("status", "live", ui.Success), ui.BP("version", "v0.1.0", ui.Info), ui.BP("tests", "142 passing", ui.Success)),
		ui.List(ui.Status(ui.Success, "Validator online"), ui.Status(ui.Warning, "Syncing"), ui.Status(ui.Caution, "Offline")),
		ui.Progress(68, 100, "Funding goal", 420),
		ui.Section("Table"),
		ui.Table{
			Columns: []ui.Column{{Title: "Holder"}, {Title: "Balance", Align: ui.Right, SortKey: "bal"}, {Title: "Status", Align: ui.Center}},
			Rows: [][]string{
				{ui.Address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5"), "120,000", ui.Badge("Top", ui.Tip)},
				{ui.User("g1us8428u2a5satrlxzagqqa5m6vmuze025anjlj", "alice"), "48,500", ui.Status(ui.Success, "active")},
				{ui.Address("g1manfred47kzduec920z88wfr64ylksmdcedlf5"), "1,200", ui.Status(ui.Note, "idle")},
			},
			SortBy: req.Get("sort"), Desc: req.Bool("desc"),
			SortLink: func(key string, desc bool) string {
				d := ""
				if desc {
					d = "1"
				}
				return req.With("sort", key, "desc", d)
			},
		}.String(),
		ui.Pager(req.Int("page", 3, 1, 12), 12, link),
		ui.Section("Alerts and details"),
		ui.Alert(ui.Note, "Note", "Alerts take markdown: **bold**, `code`, [links](/r/bob/dev/kitchen/v0)."),
		ui.Alert(ui.Success, "Saved", "Your change is on chain."),
		ui.Alert(ui.Warning, "Testnet", "Tokens here have no value."),
		ui.FoldedAlert(ui.Tip, "Click to open", "Folded alerts start collapsed."),
		ui.Details("Raw event", ui.CodeBlock("json", `{"type":"Transfer","amount":"100"}`), false),
		ui.Section("Steps and key values"),
		ui.Columns(
			ui.Steps(ui.Step{Title: "Write", Text: "the realm", Done: true}, ui.Step{Title: "Style", Text: "with Bob", Done: true}, ui.Step{Title: "Deploy", Text: "to onyx"}, ui.Step{Title: "Share"}),
			ui.KeyValue("Owner", ui.Address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5"), "Created", "block 1,588,222", "Status", ui.Badge("Live", ui.Success)),
		),
		ui.Section("Empty state"),
		ui.Empty("inbox", "No transfers yet", "When someone sends BRICK, it shows up here.", ui.Button("Claim 100 BRICK", "/r/bob/dev/kitchen/v0")),
		ui.Footer("Built with "+ui.Link("Bob", "/r/bob/dev/kitchen/v0")),
	)
}

func days(n int) []string {
	out := make([]string, n)
	for i := range out {
		out[i] = "Dec " + ui.Number(int64(i+1))
	}
	return out
}

// growth makes a deterministic, gently noisy rising series.
func growth(n int, start, seed float64) []float64 {
	out := make([]float64, n)
	v := start
	for i := range out {
		wobble := float64((int(seed)*(i+3)*7919)%23) - 9
		v += start*0.05 + wobble
		if v < 0 {
			v = 0
		}
		out[i] = v
	}
	return out
}
