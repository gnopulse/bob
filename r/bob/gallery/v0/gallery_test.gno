package gallery

import (
	"strings"
	"testing"

	"gno.land/p/nt/uassert/v0"
)

func TestEveryPageRenders(t *testing.T) {
	routes := []string{"", "icons", "icons?q=arrow&page=1", "icons?q=zzzz", "playground", "nope", "examples", "examples/nope", "examples/dao?vote=yes"}
	for _, e := range examplePages() {
		routes = append(routes, "examples/"+e.slug)
	}
	for _, s := range sections() {
		routes = append(routes, s.slug)
	}
	for _, c := range components() {
		routes = append(routes, "playground/"+c.slug)
	}
	for _, r := range routes {
		out := Render(r)
		if len(out) < 200 {
			t.Errorf("%q: page too short", r)
		}
		if strings.Count(out, "<gno-columns>") != strings.Count(out, "</gno-columns>") {
			t.Errorf("%q: unbalanced columns", r)
		}
		if len(out) > 1_000_000 {
			t.Errorf("%q: page too large (%d bytes)", r, len(out))
		}
	}
	uassert.True(t, strings.Contains(Render("nope"), "Page not found"))
	uassert.True(t, strings.Contains(Render("playground/nope"), "No such component"))
}

func TestEveryExampleHasCodeAndDemo(t *testing.T) {
	for _, s := range sections() {
		if len(s.examples) == 0 {
			t.Errorf("section %s has no examples", s.slug)
		}
		for _, ex := range s.examples {
			if strings.TrimSpace(ex.code) == "" || ex.demo == nil {
				t.Errorf("%s/%s: missing code or demo", s.slug, ex.title)
			}
		}
	}
}

func TestColumnsAreNotNested(t *testing.T) {
	for _, r := range []string{"", "layout", "charts", "data", "examples/token", "examples/dao", "examples/status", "examples/bounties"} {
		depth, max := 0, 0
		for _, line := range strings.Split(Render(r), "\n") {
			switch strings.TrimSpace(line) {
			case "<gno-columns>":
				depth++
				if depth > max {
					max = depth
				}
			case "</gno-columns>":
				depth--
			}
		}
		if max > 1 {
			t.Errorf("%q nests columns %d deep; gnoweb cannot draw that", r, max)
		}
	}
}

func TestIcons(t *testing.T) {
	uassert.Equal(t, 497, len(iconNames))
	page := Render("icons?q=arrow")
	uassert.True(t, strings.Contains(page, `<gno-icon name="arrow-down"`))
	uassert.False(t, strings.Contains(page, `<gno-icon name="user"`))
	// The search box keeps hostile input as text.
	evil := Render(`icons?q=%22%3E%3Cgno-button+href%3D%22x%22`)
	uassert.False(t, strings.Contains(evil, `<gno-button href="x"`))
}

func TestPlaygroundDefaultsAndValues(t *testing.T) {
	def := Render("playground/bar")
	uassert.True(t, strings.Contains(def, "chart.Bar(\"Claims per day\""))
	uassert.True(t, strings.Contains(def, "ShowValues: true"), "checkbox defaults on")

	// A submitted form with the box unticked turns it off.
	off := Render("playground/bar?title=Fees&labels=Q1,Q2&values=5,9&format=integer")
	uassert.True(t, strings.Contains(off, `chart.Bar("Fees", []chart.Point{{"Q1", 5}, {"Q2", 9}}, chart.Options{Format: chart.Integer})`))

	bad := Render("playground/bar?labels=a,b&values=1,x")
	uassert.True(t, strings.Contains(bad, "Check the values"))
	uassert.True(t, strings.Contains(bad, "x is not a number"))

	mismatch := Render("playground/line?labels=a,b,c&values=1,2")
	uassert.True(t, strings.Contains(mismatch, "3 labels, 2 values"))

	stat := Render("playground/stat?label=Validators&value=42&trend=down")
	uassert.True(t, strings.Contains(stat, "Trend: ui.Down"))

	// Generated code quotes strings, so input cannot break out of them.
	q := Render(`playground/alert?kind=caution&title=a%22b&body=x`)
	uassert.True(t, strings.Contains(q, `ui.Alert(ui.Caution, "a\"b", "x")`))

	// Unknown kinds fall back instead of reaching the output.
	k := Render("playground/badges?items=Live:evil")
	uassert.True(t, strings.Contains(k, `ui.B("Live", ui.Note)`))

	// An unsafe link is refused.
	js := Render("playground/button?label=x&href=javascript:alert(1)&variant=filled")
	uassert.True(t, strings.Contains(js, "not a safe URL"))

	// Long input is cut, and too many items are refused.
	long := Render("playground/empty?title=" + strings.Repeat("a", 1000) + "&icon=inbox&text=t")
	uassert.False(t, strings.Contains(long, strings.Repeat("a", maxField+1)))
	many := Render("playground/bar?labels=" + strings.Repeat("x,", 40) + "&values=" + strings.Repeat("1,", 40))
	uassert.True(t, strings.Contains(many, "at most 30 labels"))
}

func TestSignButtonsPointAtBricks(t *testing.T) {
	page := Render("actions")
	uassert.True(t, strings.Contains(page, "pkg=gno.land%2Fr%2Fbob%2Fbricks%2Fv0"))
	uassert.True(t, strings.Contains(page, "func=Claim"))
}

func TestExamples(t *testing.T) {
	dao := Render("examples/dao?vote=no")
	uassert.True(t, strings.Contains(dao, "In a real DAO"))
	uassert.True(t, strings.Contains(dao, "-func Vote"))
	uassert.False(t, strings.Contains(Render("examples/dao?vote=evil"), "In a real DAO"))
	uassert.True(t, strings.Contains(Render("examples/token"), "made up"), "examples say their data is made up")
	uassert.True(t, strings.Contains(Render("examples/nope"), "No such example"))
	// The data is fixed: two renders match.
	uassert.Equal(t, Render("examples/token"), Render("examples/token"))
}

func TestNewExamples(t *testing.T) {
	uassert.True(t, strings.Contains(Render("examples/dao?delegate=alice"), "-func Delegate"))
	uassert.True(t, strings.Contains(Render("examples/bounties?bounty=Logo"), "A real board"))
	uassert.True(t, strings.Contains(Render("examples/status"), "longest outage"))
}
