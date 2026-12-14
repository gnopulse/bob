package ui

import (
	"strconv"
	"strings"
	"testing"
)

func eq(t *testing.T, name, got, want string) {
	t.Helper()
	if got != want {
		t.Errorf("%s:\n got: %q\nwant: %q", name, got, want)
	}
}

func has(t *testing.T, name, got string, wants ...string) {
	t.Helper()
	for _, w := range wants {
		if !strings.Contains(got, w) {
			t.Errorf("%s: missing %q in\n%s", name, w, got)
		}
	}
}

func hasNot(t *testing.T, name, got string, bad ...string) {
	t.Helper()
	for _, b := range bad {
		if strings.Contains(got, b) {
			t.Errorf("%s: unexpected %q in\n%s", name, b, got)
		}
	}
}

func TestNumberFormatting(t *testing.T) {
	eq(t, "Number 0", Number(0), "0")
	eq(t, "Number 999", Number(999), "999")
	eq(t, "Number 1000", Number(1000), "1,000")
	eq(t, "Number big", Number(1234567890), "1,234,567,890")
	eq(t, "Number neg", Number(-1234567), "-1,234,567")
	eq(t, "Number min", Number(-9223372036854775808), "-9,223,372,036,854,775,808")
	eq(t, "Amount", Amount(1234500000, 6), "1,234.5")
	eq(t, "Amount whole", Amount(5000000, 6), "5")
	eq(t, "Amount tiny", Amount(1, 6), "0.000001")
	eq(t, "Amount neg", Amount(-1500000, 6), "-1.5")
	eq(t, "Amount 0 dec", Amount(42, 0), "42")
	eq(t, "Compact small", Compact(950), "950")
	eq(t, "Compact k", Compact(1234), "1.2k")
	eq(t, "Compact M", Compact(5600000), "5.6M")
	eq(t, "Compact edge", Compact(999999), "1M")
	eq(t, "Compact neg", Compact(-2500), "-2.5k")
	eq(t, "Compact frac", Compact(3.14159), "3.14")
	eq(t, "Decimal", Decimal(3.14159, 2), "3.14")
	eq(t, "Decimal trim", Decimal(2.5, 3), "2.5")
	eq(t, "Decimal thousands", Decimal(12345.678, 1), "12,345.7")
	eq(t, "Percent", Percent(0.1234, 1), "12.3%")
	eq(t, "Plural one", Plural(1, "member", "members"), "1 member")
	eq(t, "Plural many", Plural(1200, "member", "members"), "1,200 members")
}

func TestShortAddressAndAgo(t *testing.T) {
	eq(t, "short", ShortAddress("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5"), "g1jg8m…sqf5")
	eq(t, "short tiny", ShortAddress("g1abc"), "g1abc")
	eq(t, "ago now", Ago(2), "just now")
	eq(t, "ago s", Ago(45), "45s ago")
	eq(t, "ago m", Ago(720), "12m ago")
	eq(t, "ago h", Ago(3*3600), "3h ago")
	eq(t, "ago d", Ago(5*86400), "5d ago")
	eq(t, "ago mo", Ago(90*86400), "3mo ago")
	eq(t, "ago y", Ago(800*86400), "2y ago")
}

func TestTextEscapes(t *testing.T) {
	got := Text("**bold** [x](javascript:alert(1)) <gno-frame>\nnext")
	hasNot(t, "Text", got, "**bold**", "[x](", "<gno-frame>", "\n")
	eq(t, "Bold empty", Bold(""), "")
	eq(t, "Bold", Bold("hi"), "**hi**")
}

func TestLink(t *testing.T) {
	eq(t, "Link", Link("Docs", "/r/docs"), "[Docs](/r/docs)")
	eq(t, "Link js", Link("x", "javascript:alert(1)"), "x")
	eq(t, "Link proto-relative", Link("x", "//evil.com"), "x")
	has(t, "Link https", Link("Site", "https://example.com/a?b=1"), "](https://example.com/a?b=1)")
	eq(t, "Link no label", Link("", "/r/docs"), "[/r/docs](/r/docs)")
}

func TestTitleSectionPage(t *testing.T) {
	eq(t, "Title", Title("Treasury", "Live balances"), "# Treasury\n\nLive balances\n\n")
	eq(t, "Title only", Title("T", ""), "# T\n\n")
	eq(t, "Heading clamp", Heading(1, "x"), "## x\n\n")
	eq(t, "Heading deep", Heading(9, "x"), "###### x\n\n")
	eq(t, "Section", Section("About", "Some *text*."), "## About\n\nSome *text*.\n\n")
	eq(t, "Page", Page("a\n", "", "\n\nb\n\n\n"), "a\n\nb\n\n")
}

func TestLists(t *testing.T) {
	eq(t, "List", List("one", "", "two\nlines", "- dash", "3. three"), "- one\n- two lines\n- \\- dash\n- 3\\. three\n\n")
	eq(t, "NumberedList", NumberedList("a", "b"), "1. a\n2. b\n\n")
	eq(t, "List empty", List(), "")
}

func TestColumnsAndGrid(t *testing.T) {
	eq(t, "Columns", Columns("a", "b"), "<gno-columns>\n\na\n\n<gno-columns-sep>\n\nb\n\n</gno-columns>\n\n")
	eq(t, "Columns empty col", Columns("a", ""), "<gno-columns>\n\na\n\n<gno-columns-sep>\n\n&nbsp;\n\n</gno-columns>\n\n")
	g := Grid(2, "a", "b", "c")
	eq(t, "Grid", g, Columns("a", "b")+Columns("c"))
	eq(t, "Grid 1", Grid(1, "a", "b"), "a\n\nb\n\n")
	eq(t, "Grid none", Grid(3), "")
}

func TestFrameAndCard(t *testing.T) {
	eq(t, "Frame", Frame("**T**", "body"), "<gno-frame>\n\n**T**\n\nbody\n\n</gno-frame>\n\n")
	eq(t, "Frame empty", Frame("", "\n"), "")
	c := Card{Icon: "rocket", Title: "Launch", Href: "/r/x", Body: "Go."}.String()
	eq(t, "Card", c, "<gno-frame>\n\n**[<gno-icon name=\"rocket\" /> Launch](/r/x)**\n\nGo.\n\n<gno-button href=\"/r/x\" label=\"Open\" variant=\"outline\" />\n\n</gno-frame>\n\n")
	a := Card{Title: "Docs", Href: "/r/x", Action: "Read"}.String()
	eq(t, "Card action", a, "<gno-frame>\n\n**[Docs](/r/x)**\n\n<gno-button href=\"/r/x\" label=\"Read\" variant=\"outline\" />\n\n</gno-frame>\n\n")
	plain := Card{Title: "*Plain*", Body: "x"}.String()
	eq(t, "Card plain", plain, "<gno-frame>\n\n**\\*Plain\\***\n\nx\n\n</gno-frame>\n\n")
	bad := Card{Title: "Bad", Href: "javascript:alert(1)"}.String()
	if strings.Contains(bad, "javascript") || strings.Contains(bad, "gno-button") {
		t.Errorf("unsafe href kept: %q", bad)
	}
}

func TestContainersStayBalanced(t *testing.T) {
	// A stray close tag in a card body must not close the card.
	f := Frame("before\n</gno-frame>\nafter")
	eq(t, "stray close", f, "<gno-frame>\n\nbefore\n\\</gno-frame>\nafter\n\n</gno-frame>\n\n")
	// A stray separator must not split the grid around the card.
	c := Columns("x\n<gno-columns-sep>\ny")
	has(t, "stray sep", c, "\\<gno-columns-sep>")
	// A complete nested grid is kept.
	n := Frame(Columns("a", "b"))
	hasNot(t, "nested grid", n, "\\<gno-columns", "\\</gno-columns")
	// A container left open by the body is closed inside it.
	o := Frame("<gno-details summary=\"x\">\ninside")
	has(t, "unclosed", o, "inside\n\n</gno-details>\n\n</gno-frame>")
	// Tags inside a fenced code block are text and are left alone.
	cb := Frame("```\n</gno-frame>\n```")
	has(t, "fenced", cb, "```\n</gno-frame>\n```")
	// An unclosed fence is closed before the frame closes.
	uf := Frame("```\ncode")
	has(t, "unclosed fence", uf, "code\n```\n\n</gno-frame>")
	// A longer fence is closed with as many characters; a shorter run
	// inside it does not close it.
	lf := Frame("````\n```\n</gno-frame>")
	has(t, "long fence", lf, "````\n```\n</gno-frame>\n````\n\n</gno-frame>")
	// A tilde run does not close a backtick fence.
	mix := Frame("```\n~~~\n</gno-frame>")
	has(t, "mixed fence", mix, "~~~\n</gno-frame>\n```\n\n</gno-frame>")
	// Text after a run means the line does not close the fence.
	tail := Frame("```\n``` not a close\n</gno-frame>")
	has(t, "fence tail", tail, "``` not a close\n</gno-frame>\n```\n\n</gno-frame>")
	// Markdown keeps its formatting and its containment.
	eq(t, "Markdown", Markdown(Bold("a")+" "+Link("b", "/r/x")), "**a** [b](/r/x)\n\n")
	has(t, "Markdown contained", Markdown("```\nx"), "x\n```\n\n")
}

func TestHeroAndFooter(t *testing.T) {
	h := Hero("Bob", "Build realm pages", Button("Start", "/r/bob/gallery"))
	eq(t, "Hero", h, "<gno-frame>\n\n# Bob\n\nBuild realm pages\n\n<gno-button href=\"/r/bob/gallery\" label=\"Start\" />\n\n</gno-frame>\n\n")
	eq(t, "Footer", Footer("Made with Bob"), "---\n\nMade with Bob\n\n")
}

func TestAlert(t *testing.T) {
	eq(t, "Alert", Alert(Warning, "Careful", "line one\n\nline two"), "> [!WARNING] Careful\n>\n> line one\n>\n> line two\n\n")
	eq(t, "Folded", FoldedAlert(Tip, "More", "x"), "> [!TIP]- More\n>\n> x\n\n")
	eq(t, "Bad kind", Alert(Kind("evil]"), "", ""), "> [!NOTE]\n\n")
}

func TestDetails(t *testing.T) {
	eq(t, "Details", Details("Logs", "a", false), "<gno-details summary=\"Logs\">\n\na\n\n</gno-details>\n\n")
	eq(t, "Details open", Details(`say "hi" <b>`, "a", true), "<gno-details summary=\"say &quot;hi&quot; &lt;b&gt;\" open>\n\na\n\n</gno-details>\n\n")
	eq(t, "Details default", Details("", "a", false), "<gno-details summary=\"Details\">\n\na\n\n</gno-details>\n\n")
}

func TestIconAndButton(t *testing.T) {
	eq(t, "Icon", Icon("star"), `<gno-icon name="star" />`)
	eq(t, "Icon bad", Icon(`star" onload="x`), "")
	eq(t, "IconLabel", IconLabel("check", `Done "ok"`), `<gno-icon name="check" label="Done &quot;ok&quot;" />`)
	eq(t, "Button", Button("Vote", "/r/x$help&func=Vote"), `<gno-button href="/r/x$help&func=Vote" label="Vote" />`)
	eq(t, "Button variants", Button("Delete", "/r/x", Variant(Caution), Outline, Variant("bogus"), Outline), `<gno-button href="/r/x" label="Delete" variant="caution outline" />`)
	eq(t, "Button js", Button("x", "javascript:alert(1)"), "")
	eq(t, "Button blank", Button("  ", "/r/x"), "")
	has(t, "Button quote", Button(`a"b`, `/r/x?q="1"`), `label="a&quot;b"`, `href="/r/x?q=%221%22"`)
	eq(t, "Buttons", Buttons("a", "", "b"), "a b\n\n")
}

func TestTabsBreadcrumbPager(t *testing.T) {
	tabs := Tabs("/r/x:b", Tab{Label: "A", Href: "/r/x:a"}, Tab{Label: "B", Href: "/r/x:b"})
	eq(t, "Tabs", tabs, `<gno-button href="/r/x:a" label="A" variant="outline" /> <gno-button href="/r/x:b" label="B" />`+"\n\n")
	eq(t, "Breadcrumb", Breadcrumb(Crumb{"Home", "/r/x"}, Crumb{"Docs", ""}), "[Home](/r/x) / **Docs**\n\n")
	link := func(p int) string { return "/r/x?page=" + strconv.Itoa(p) }
	eq(t, "Pager single", Pager(1, 1, link), "")
	p := Pager(5, 10, link)
	has(t, "Pager", p, "[1](/r/x?page=1) · … · [3](/r/x?page=3)", "**5**", "[7](/r/x?page=7) · … · [10](/r/x?page=10)", "← Previous", "Next →")
	first := Pager(1, 3, link)
	hasNot(t, "Pager first", first, "Previous")
	last := Pager(9, 3, link) // clamps to 3
	hasNot(t, "Pager last", last, "Next")
	has(t, "Pager last", last, "**3**")
}

func TestStat(t *testing.T) {
	s := Stat{Label: "Holders", Value: "1,234", Icon: "users", Delta: "+12%", Trend: Up, Note: "this week"}.String()
	eq(t, "Stat", s, "<gno-frame>\n\n# 1,234\n\n<gno-icon name=\"users\" /> Holders · <gno-icon name=\"arrow-up-right\" label=\"up\" /> **\\+12%** this week\n\n</gno-frame>\n\n")
	empty := Stat{Label: "X"}.String()
	has(t, "Stat empty", empty, "# —")
	row := Stats(Stat{Label: "a", Value: "1"}, Stat{Label: "b", Value: "2"})
	has(t, "Stats", row, "<gno-columns>", "<gno-columns-sep>")
	eq(t, "Stats none", Stats(), "")
}

func TestTable(t *testing.T) {
	tb := Table{
		Columns: []Column{{Title: "Name"}, {Title: "Amount", Align: Right}, {Title: "Mid", Align: Center}},
		Rows:    [][]string{{"alice", "10", "x"}, {"bob|evil", "line\nbreak"}},
	}
	eq(t, "Table", tb.String(), "| Name | Amount | Mid |\n| --- | ---: | :---: |\n| alice | 10 | x |\n| bob\\|evil | line break |   |\n\n")
	eq(t, "Table empty", Table{Columns: []Column{{Title: "A"}}, Empty: "No rows"}.String(), "*No rows*\n\n")
	eq(t, "Table no cols", Table{}.String(), "")
	// An already escaped pipe is not escaped twice.
	eq(t, "cell", cellText(`a\|b|c`), `a\|b\|c`)
}

func TestTableSort(t *testing.T) {
	tb := Table{
		Columns: []Column{{Title: "Name", SortKey: "name"}, {Title: "Size", SortKey: "size"}},
		Rows:    [][]string{{"a", "1"}},
		SortBy:  "size",
		Desc:    true,
		SortLink: func(key string, desc bool) string {
			d := "0"
			if desc {
				d = "1"
			}
			return "/r/x?sort=" + key + "&desc=" + d
		},
	}
	s := tb.String()
	has(t, "sort", s, "[Name](/r/x?sort=name&desc=0)", "[Size ↓](/r/x?sort=size&desc=0)")
}

func TestKeyValueAndSteps(t *testing.T) {
	eq(t, "KeyValue", KeyValue("Owner", "alice", "Status", "live"), "- **Owner** alice\n- **Status** live\n\n")
	s := Steps(Step{Title: "Write", Done: true}, Step{Title: "Test"}, Step{Title: "Ship", Text: "Friday"})
	has(t, "Steps", s, `name="check-circle" label="done" /> **Write**`, `name="arrow-right-circle" label="current" /> **Test**`, `name="circle" label="to do" /> **Ship** Friday`)
}

func TestBadges(t *testing.T) {
	b := Badge("Live", Success)
	has(t, "Badge", b, "![Live](data:image/svg+xml;base64,")
	eq(t, "Badge empty", Badge("  ", Success), "")
	p := Pill("status", "live", Success)
	has(t, "Pill", p, "![status: live](data:image/svg+xml;base64,")
	eq(t, "Pill one side", Pill("", "x", Info), Badge("x", Info))
	has(t, "Status", Status(Caution, "down"), "![down](data:image/svg+xml;base64,")
	has(t, "Status bare", Status(Caution, ""), "![caution](data:image/svg+xml;base64,")
	has(t, "Badges", Badges(B("Live", Success), BP("v", "1", Info), B("", Note)), "![Live, v: 1](data:image/svg+xml;base64,")
	eq(t, "Badges none", Badges(), "")
	has(t, "Progress", Progress(30, 120, "Funded", 0), "![Funded: 25%](data:image/svg+xml;base64,")
	has(t, "Progress over", Progress(500, 100, "", 0), "![100%]")
	has(t, "Progress tiny", Progress(1, 1000, "", 0), `![\<1%]`)
	has(t, "Progress zero max", Progress(5, 0, "", 0), "![0%]")
	has(t, "Badge inject", Badge("](javascript:x)", Note), `![\](javascript:x)](data:`)
}

func TestIdentity(t *testing.T) {
	addr := "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5"
	a := Address(addr)
	has(t, "Address", a, "![g1jg8m…sqf5](data:image/svg+xml;base64,")
	if strings.Contains(a, "/u/") {
		t.Error("address chips must not be links")
	}
	eq(t, "Address bad", Address("not an address"), "not an address")
	hasNot(t, "Address inject", Address("g1x](javascript:alert(1))"), "](javascript")
	u := User(addr, "Alice")
	has(t, "User", u, "![Alice](data:image/svg+xml;base64,")
	if Identicon("a", 16) == Identicon("b", 16) {
		t.Error("identicons should differ")
	}
	if Identicon("a", 16) != Identicon("a", 16) {
		t.Error("identicons should be stable")
	}
}

func TestRequest(t *testing.T) {
	r := ParseRequest("/r/bob/gallery/", "tokens/BOB/?page=2&sort=holders&on=1")
	eq(t, "Base", r.Base, "/r/bob/gallery")
	eq(t, "Route", r.Route, "tokens/BOB")
	eq(t, "Get", r.Get("sort"), "holders")
	if r.Int("page", 1, 1, 10) != 2 || r.Int("missing", 3, 1, 10) != 3 || r.Int("page", 1, 5, 10) != 5 {
		t.Error("Int clamping wrong")
	}
	if !r.Bool("on") || r.Bool("sort") || !r.Has("page") || r.Has("nope") {
		t.Error("Bool/Has wrong")
	}
	eq(t, "Path", r.Path("charts", "type", "bar", "empty", ""), "/r/bob/gallery:charts?type=bar")
	eq(t, "Path root", r.Path(""), "/r/bob/gallery")
	eq(t, "With", r.With("page", "3", "on", ""), "/r/bob/gallery:tokens/BOB?page=3&sort=holders")
	eq(t, "RealmURL", RealmURL("gno.land/r/bob/gallery"), "/r/bob/gallery")
	eq(t, "RealmURL bare", RealmURL("r/bob/x"), "/r/bob/x")
	bad := ParseRequest("/r/x", "?%zz")
	if len(bad.Query) != 0 {
		t.Error("bad query should parse to empty")
	}
	esc := ParseRequest("/r/x", "").With("q", "a b&c")
	eq(t, "With escape", esc, "/r/x?q=a+b%26c")
}

func TestTextQuietsMentionsAndMath(t *testing.T) {
	cases := map[string]string{
		"@alice":          `\@alice`,
		"pay $5 or $x^2$": `pay \$5 or \$x^2\$`,
		"g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5": "&#103;1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5",
		"short g1abcd…wxyz kept":                   "short g1abcd…wxyz kept",
		"plain":                                    "plain",
	}
	for in, want := range cases {
		if got := Text(in); got != want {
			t.Errorf("Text(%q) = %q, want %q", in, got, want)
		}
	}
	// Pairs the sanitizer already escaped stay as they are.
	for _, s := range []string{`\$5`, `\@bob`, `\\`, `a \$x\$ b`} {
		if got := quiet(s); got != s {
			t.Errorf("quiet(%q) = %q", s, got)
		}
	}
	if got := Text(`a\b $1`); got != `a\\b \$1` {
		t.Errorf("backslash then dollar = %q", got)
	}
}
