// Package tipjar is the complete example in llms.txt, a tip jar: anyone
// can send GNOT with a short note. Kept here so it is compiled and tested.
package tipjar

import (
	"chain/runtime/unsafe"
	"strconv"
	"strings"
	"time"

	"gno.land/p/bob/action/v0"
	"gno.land/p/bob/chart/v0"
	"gno.land/p/bob/ui/v0"
)

const (
	maxTips = 100 // bounded: older tips are dropped
	maxLen  = 140
)

type tip struct {
	from  address
	ugnot int64
	msg   string
	at    int64
}

var (
	pkgPath string
	tips    []tip
)

func init(cur realm) { pkgPath = cur.PkgPath() }

// Tip records the GNOT sent with the call and a short note.
func Tip(cur realm, msg string) {
	if !cur.Previous().IsUser() {
		panic("tipjar: tip from a wallet")
	}
	amt := unsafe.OriginSend().AmountOf("ugnot")
	msg = strings.TrimSpace(msg)
	if e := check(amt, msg); e != "" {
		panic("tipjar: " + e)
	}
	tips = append(tips, tip{from: cur.Previous().Address(), ugnot: amt, msg: msg, at: time.Now().Unix()})
	if len(tips) > maxTips {
		tips = tips[len(tips)-maxTips:]
	}
}

// check is shared by Tip and the review page, so a visitor sees the
// problem before paying for a transaction that would fail.
func check(ugnot int64, msg string) string {
	switch {
	case ugnot <= 0:
		return "send at least some GNOT"
	case len(msg) > maxLen:
		return "keep the note under " + strconv.Itoa(maxLen) + " characters"
	}
	return ""
}

func Render(path string) string {
	req := ui.ParseRequest(ui.RealmURL(pkgPath), path)
	nav := ui.Tabs(req.Path(req.Route),
		ui.Tab{Label: "Overview", Href: req.Path(""), Icon: "home"},
		ui.Tab{Label: "Send a tip", Href: req.Path("send"), Icon: "wallet"},
	)
	switch req.Route {
	case "":
		return ui.Page(nav, overview(req))
	case "send":
		return ui.Page(nav, sendPage(req))
	}
	return ui.Page(nav, ui.Empty("search", "Page not found", "", ui.Button("Home", req.Path(""))))
}

func overview(req ui.Request) string {
	var total int64
	for _, t := range tips {
		total += t.ugnot
	}
	rows := [][]string{}
	for i := len(tips) - 1; i >= 0; i-- {
		t := tips[i]
		rows = append(rows, []string{ui.Text(ui.ShortAddress(t.from.String())), ui.Amount(t.ugnot, 6) + " GNOT", ui.Text(t.msg)})
	}
	pages := (len(rows) + 9) / 10
	if pages < 1 {
		pages = 1
	}
	page := req.Int("page", 1, 1, pages)
	from, to := (page-1)*10, page*10
	if to > len(rows) {
		to = len(rows)
	}
	return ui.Page(
		ui.Title("Tip jar", "Send GNOT with a note"),
		ui.Stats(
			ui.Stat{Label: "Tips", Value: ui.Number(int64(len(tips))), Icon: "heart"},
			ui.Stat{Label: "Total", Value: ui.Amount(total, 6), Note: "GNOT"},
		),
		ui.Section("Recent tips",
			ui.Table{
				Columns: []ui.Column{{Title: "From"}, {Title: "Amount", Align: ui.Right}, {Title: "Note"}},
				Rows:    rows[from:to],
				Empty:   "No tips yet.",
			}.String(),
			ui.Pager(page, pages, func(p int) string { return req.With("page", strconv.Itoa(p)) }),
		),
		ui.Section("Sizes", chart.Bar("", sizes(), chart.Options{Height: 160, Format: chart.Integer})),
	)
}

func sendPage(req ui.Request) string {
	msg := strings.TrimSpace(req.Get("msg"))
	amount := req.Int("gnot", 1, 1, 1000)
	form := action.Form{Path: "send", Fields: []action.Field{
		action.Input{Name: "gnot", Label: "GNOT to send", Type: "number", Value: strconv.Itoa(amount), Required: true},
		action.TextArea{Name: "msg", Label: "Your note", Value: msg, Rows: 2},
	}}.String()
	if !req.Has("gnot") {
		return form
	}
	if e := check(int64(amount)*1_000_000, msg); e != "" {
		return ui.Page(ui.Alert(ui.Warning, "Check your tip", ui.Text(e)+"."), form)
	}
	c := action.Call{
		Pkg:  pkgPath,
		Func: "Tip",
		Args: []action.Arg{action.A("msg", msg)},
		Send: strconv.Itoa(amount*1_000_000) + "ugnot",
	}
	return ui.Page(action.Review("Check your tip", c), ui.Details("Change it", form, false))
}

func sizes() []chart.Point {
	b := []chart.Point{{"<1", 0}, {"1-10", 0}, {">10", 0}}
	for _, t := range tips {
		switch g := t.ugnot / 1_000_000; {
		case g < 1:
			b[0].Value++
		case g <= 10:
			b[1].Value++
		default:
			b[2].Value++
		}
	}
	return b
}
