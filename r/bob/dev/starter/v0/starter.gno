// Package starter is a complete small realm built with Bob, meant to be
// copied: a guestbook where anyone can sign a short note. It shows the
// usual parts of a realm page: routing, stat cards, a chart, a searchable
// and paged table, an empty state, a form, validation, and a sign button
// with a review of the call.
//
// To start your own: copy this folder, rename the module in gnomod.toml
// and the package, and change Sign and the pages.
package starter

import (
	"strconv"
	"strings"
	"time"

	"gno.land/p/bob/action/v0"
	"gno.land/p/bob/chart/v0"
	"gno.land/p/bob/ui/v0"
)

const (
	maxNotes = 200 // older notes are dropped, so storage stays bounded
	maxLen   = 140
	perPage  = 10
)

type note struct {
	by   address
	text string
	at   int64 // unix seconds
}

var (
	pkgPath string
	notes   []note // oldest first
)

func init(cur realm) { pkgPath = cur.PkgPath() }

// Sign adds a note to the guestbook. Only people can sign, not realms.
func Sign(cur realm, text string) {
	if !cur.Previous().IsUser() {
		panic("starter: sign from a wallet")
	}
	text = strings.TrimSpace(text)
	if msg := checkNote(text); msg != "" {
		panic("starter: " + msg)
	}
	notes = append(notes, note{by: cur.Previous().Address(), text: text, at: time.Now().Unix()})
	if len(notes) > maxNotes {
		notes = notes[len(notes)-maxNotes:]
	}
}

func checkNote(text string) string {
	switch {
	case text == "":
		return "write something first"
	case len(text) > maxLen:
		return "keep it under " + strconv.Itoa(maxLen) + " characters"
	}
	return ""
}

// Render routes: "" (the guestbook) and "sign" (the form and review).
func Render(path string) string {
	req := ui.ParseRequest(ui.RealmURL(pkgPath), path)
	switch req.Route {
	case "":
		return home(req)
	case "sign":
		return signPage(req)
	}
	return ui.Page(nav(req), ui.Empty("search", "Page not found", "", ui.Button("Back to the guestbook", req.Path(""))))
}

func nav(req ui.Request) string {
	return ui.Tabs(req.Path(req.Route),
		ui.Tab{Label: "Guestbook", Href: req.Path("")},
		ui.Tab{Label: "Sign it", Href: req.Path("sign")},
	)
}

func home(req ui.Request) string {
	q := strings.ToLower(strings.TrimSpace(req.Get("q")))
	var shown []note
	for i := len(notes) - 1; i >= 0; i-- { // newest first
		if q == "" || strings.Contains(strings.ToLower(notes[i].text), q) {
			shown = append(shown, notes[i])
		}
	}
	pages := (len(shown) + perPage - 1) / perPage
	if pages < 1 {
		pages = 1
	}
	page := req.Int("page", 1, 1, pages)
	from := (page - 1) * perPage
	to := from + perPage
	if to > len(shown) {
		to = len(shown)
	}

	// Records, not a table: a list reads well on a phone.
	var recs []ui.Record
	for _, n := range shown[from:to] {
		recs = append(recs, ui.Record{Summary: ui.ShortAddress(n.by.String()) + ": " + n.text, When: ui.Ago(time.Now().Unix() - n.at)})
	}
	list := ui.Records(recs...)
	if list == "" {
		list = ui.Paragraph("No notes yet. Be the first to sign.")
	}
	search := action.Form{Path: "", Fields: []action.Field{action.Input{Name: "q", Label: "Search notes", Value: q}}}.String()

	return ui.Page(
		nav(req),
		ui.Hero("Guestbook", "Leave a short note. It costs a small network fee in GNOT.",
			ui.Button("Sign the guestbook", req.Path("sign")),
		),
		ui.Stats(
			ui.Stat{Label: "Notes", Icon: "document", Value: ui.Number(int64(len(notes)))},
			ui.Stat{Label: "Signers", Icon: "users", Value: ui.Number(int64(signers()))},
		),
		ui.Section("Last 7 days", chart.Bar("", perDay(7), chart.Options{Height: 160, Format: chart.Integer})),
		ui.Section("Notes",
			search,
			list,
			ui.Pager(page, pages, func(p int) string { return req.Path("", "q", q, "page", strconv.Itoa(p)) }),
		),
	)
}

func signPage(req ui.Request) string {
	text := strings.TrimSpace(req.Get("text"))
	form := action.Form{Path: "sign", Fields: []action.Field{
		action.TextArea{Name: "text", Label: "Your note, up to 140 characters", Value: text, Rows: 3},
	}}.String()
	out := ui.Page(nav(req), ui.Title("Sign the guestbook", "Write a note, check it, then sign it with your wallet."))
	if !req.Has("text") {
		return out + form
	}
	if msg := checkNote(text); msg != "" {
		return out + ui.Page(ui.Alert(ui.Warning, "Check your note", ui.Text(msg)+"."), form)
	}
	c := action.Call{Pkg: pkgPath, Func: "Sign", Args: []action.Arg{action.A("text", text)}}
	return out + ui.Page(
		ui.Alert(ui.Tip, "Ready to sign", "Your note: "+ui.Italic(text)),
		action.Review("Review the call", c),
		ui.Details("Change the note", form, false),
	)
}

func signers() int {
	seen := map[address]bool{}
	for _, n := range notes {
		seen[n.by] = true
	}
	return len(seen)
}

// perDay counts notes per UTC calendar day over the last n days, oldest
// first, so each bar matches its date label.
func perDay(n int) []chart.Point {
	today := time.Now().Unix() / 86400
	pts := make([]chart.Point, n)
	for i := range pts {
		pts[i].Label = time.Unix((today-int64(n-1-i))*86400, 0).UTC().Format("Jan 2")
	}
	for _, nt := range notes {
		ago := int(today - nt.at/86400)
		if ago >= 0 && ago < n {
			pts[n-1-ago].Value++
		}
	}
	return pts
}
