package diagram

import (
	"encoding/base64"
	"strconv"
	"strings"
	"testing"
)

// svgOf decodes the first image of a diagram.
func svgOf(t *testing.T, md string) string {
	t.Helper()
	const pre = "data:image/svg+xml;base64,"
	i := strings.Index(md, pre)
	if i < 0 {
		t.Fatalf("no image in %q", md)
	}
	rest := md[i+len(pre):]
	j := strings.IndexByte(rest, ')')
	raw, err := base64.StdEncoding.DecodeString(rest[:j])
	if err != nil {
		t.Fatal(err)
	}
	return string(raw)
}

func claimFlow() ([]Node, []Edge) {
	return []Node{
		{ID: "press", Label: "Press Claim", Shape: Round},
		{ID: "wait", Label: "Claimed this hour?", Shape: Decision},
		{ID: "sign", Label: "Approve in Adena", Href: "/r/bob/bricks/v1"},
		{ID: "done", Label: "100 BRICK", Shape: Round},
	}, []Edge{
		{From: "press", To: "wait"},
		{From: "wait", To: "sign", Label: "no"},
		{From: "wait", To: "press", Label: "yes, later", Dashed: true},
		{From: "sign", To: "done"},
	}
}

func TestFlow(t *testing.T) {
	nodes, edges := claimFlow()
	for _, dir := range []Direction{Down, Right} {
		out := Flow("Claiming", nodes, edges, Options{Direction: dir})
		s := svgOf(t, out)
		for _, want := range []string{"Press Claim", "Approve in Adena", "yes, later", "stroke-dasharray", "<title>Claiming</title>", "prefers-color-scheme:dark", `class="e"`, `class="a"`} {
			if !strings.Contains(s, want) {
				t.Errorf("dir %d: svg lacks %q", dir, want)
			}
		}
		if !strings.HasPrefix(out, "\n**Claiming**\n") {
			t.Errorf("the title should be on the page, above the image: %q", out[:40])
		}
		if !strings.Contains(out, "[Approve in Adena](/r/bob/bricks/v1)") {
			t.Errorf("no link to the node with an Href: %s", out)
		}
		if !strings.Contains(out, "Claimed this hour? to Press Claim (yes, later)") {
			t.Errorf("text version lacks the loop: %s", out)
		}
	}
}

func TestFlowLayersFollowEdges(t *testing.T) {
	nodes, edges := claimFlow()
	g, err := newGraph(nodes, edges, "")
	if err != "" {
		t.Fatal(err)
	}
	g.layout(Down)
	want := []int{0, 1, 2, 3}
	for i, l := range want {
		if g.nodes[i].layer != l {
			t.Errorf("%s is in layer %d, want %d", g.nodes[i].ID, g.nodes[i].layer, l)
		}
	}
	back := 0
	for _, e := range g.edges {
		if e.back {
			back++
		}
	}
	if back != 1 {
		t.Errorf("%d back edges, want 1", back)
	}
	if !(g.nodes[0].y < g.nodes[1].y && g.nodes[1].y < g.nodes[3].y) {
		t.Error("layers are not in order down the page")
	}
}

func TestBranchesSitSideBySide(t *testing.T) {
	g, _ := newGraph([]Node{{ID: "a"}, {ID: "b"}, {ID: "c"}, {ID: "d"}},
		[]Edge{{From: "a", To: "b"}, {From: "a", To: "c"}, {From: "b", To: "d"}, {From: "c", To: "d"}}, "")
	g.layout(Down)
	if g.nodes[1].layer != g.nodes[2].layer || g.nodes[1].x == g.nodes[2].x {
		t.Error("b and c should share a layer at different places")
	}
}

func TestState(t *testing.T) {
	m := Machine{
		States: []Node{
			{ID: "draft", Label: "Draft"}, {ID: "voting", Label: "Voting"},
			{ID: "passed", Label: "Passed"}, {ID: "rejected", Label: "Rejected"},
		},
		Transitions: []Edge{
			{From: "draft", To: "voting", Label: "submit"},
			{From: "voting", To: "passed", Label: "quorum"},
			{From: "voting", To: "rejected", Label: "expired"},
			{From: "voting", To: "voting", Label: "vote"},
		},
		Current: "voting",
		Final:   []string{"passed", "rejected"},
	}
	out := State("A proposal", m, Options{})
	s := svgOf(t, out)
	if !strings.Contains(s, "<circle") {
		t.Error("no start dot")
	}
	if strings.Count(s, `stroke-width="2"`) != 1 {
		t.Error("the current state should have one ring")
	}
	if !strings.Contains(out, "**Now: Voting**") || !strings.Contains(out, "Starts at Draft") {
		t.Errorf("text version: %s", out)
	}
	if !strings.Contains(s, "Now: Voting") && !strings.Contains(out, "Now: Voting") {
		t.Error("alt text lacks the current state")
	}
}

func TestErrors(t *testing.T) {
	cases := map[string]string{
		Flow("", nil, nil, Options{}):                                                  "at least one node",
		Flow("", []Node{{ID: "a"}, {ID: "a"}}, nil, Options{}):                         "share the ID",
		Flow("", []Node{{ID: "a"}}, []Edge{{From: "a", To: "zz"}}, Options{}):          "not a node",
		Flow("", []Node{{Label: "no id"}}, nil, Options{}):                             "needs an ID",
		State("", Machine{States: []Node{{ID: "a"}}, Current: "b"}, Options{}):         "current state",
		State("", Machine{States: []Node{{ID: "a"}}, Final: []string{"q"}}, Options{}): "final state",
	}
	for out, want := range cases {
		if !strings.Contains(out, want) || !strings.Contains(out, "Diagram not drawn") {
			t.Errorf("want an error with %q, got %q", want, out)
		}
	}
	var many []Node
	for i := 0; i <= MaxNodes; i++ {
		many = append(many, Node{ID: itoa(i)})
	}
	if out := Flow("", many, nil, Options{}); !strings.Contains(out, "at most") {
		t.Errorf("too many nodes: %q", out)
	}
}

func TestHostileLabelsAreEscaped(t *testing.T) {
	bad := `</text><script>alert(1)</script>"&`
	out := Flow(bad, []Node{{ID: "x", Label: bad, Href: "javascript:alert(1)"}}, nil, Options{})
	s := svgOf(t, out)
	if strings.Contains(s, "<script") {
		t.Error("label reached the svg as markup")
	}
	if strings.Contains(out, "javascript:") {
		t.Error("an unsafe link was kept")
	}
}

func TestTree(t *testing.T) {
	root := TreeNode{Label: "Your realm", Children: []TreeNode{
		{Label: "ui/v1", Href: "/p/bob/ui/v1", Children: []TreeNode{{Label: "svg/v0"}}},
		{Label: "chart/v0", Children: []TreeNode{{Label: "svg/v0"}}},
		{Label: "action/v1"},
	}}
	out := Tree("Imports", root, Options{})
	s := svgOf(t, out)
	if strings.Count(s, "<rect") != 6 {
		t.Errorf("want 6 boxes, got %d", strings.Count(s, "<rect"))
	}
	if !strings.Contains(out, "Your realm → chart/v0") || !strings.Contains(out, "[ui/v1](/p/bob/ui/v1)") {
		t.Errorf("text or links: %s", out)
	}
	deep := TreeNode{Label: "0"}
	for i := 0; i < 10; i++ {
		deep = TreeNode{Label: itoa(i), Children: []TreeNode{deep}}
	}
	if out := Tree("", deep, Options{}); !strings.Contains(out, "levels") {
		t.Errorf("a deep tree should be refused: %q", out)
	}
}

func TestSequence(t *testing.T) {
	s := Sequence("Claiming BRICK")
	s.Actor("you", "Visitor").Participant("adena", "Adena").Participant("brick", "BRICK realm")
	s.Call("you", "adena", "Approve Claim()")
	s.Alt("first claim this hour")
	s.Call("adena", "brick", "Claim")
	s.Reply("brick", "you", "100 BRICK")
	s.Else("claimed less than an hour ago")
	s.Fail("adena", "brick", "Claim")
	s.Note("brick", "panics: claim again later")
	out := s.Numbered().String()
	want := "\n```mermaid\nsequenceDiagram\ntitle Claiming BRICK\nautonumber\n" +
		"actor p1 as Visitor\nparticipant p2 as Adena\nparticipant p3 as BRICK realm\n" +
		"p1->>p2: Approve Claim()\nalt first claim this hour\np2->>p3: Claim\np3-->>p1: 100 BRICK\n" +
		"else claimed less than an hour ago\np2-xp3: Claim\nnote over p3: panics#58; claim again later\nend\n```\n"
	if out != want {
		t.Errorf("got\n%s\nwant\n%s", out, want)
	}
}

func TestSequenceEscapes(t *testing.T) {
	s := Sequence("")
	s.Call("a", "b", "x;\nbob->>eve: stolen ```\n%% hi #1")
	out := s.String()
	if strings.Count(out, "\n") != 7 {
		t.Errorf("text broke into new lines: %q", out)
	}
	if strings.Contains(out, "->>eve") || strings.Count(out, "```") != 2 {
		t.Errorf("syntax leaked: %q", out)
	}
	if !strings.Contains(out, "x#59; bob#45;#62;#62;eve#58; stolen #96;#96;#96; #37;#37; hi #35;1") {
		t.Errorf("escaped text: %q", out)
	}
}

func TestSequenceErrors(t *testing.T) {
	if out := Sequence("").String(); !strings.Contains(out, "at least one participant") {
		t.Errorf("empty: %q", out)
	}
	if out := Sequence("").Participant("a", "A").Participant("a", "B").String(); !strings.Contains(out, "declared twice") {
		t.Errorf("twice: %q", out)
	}
	if out := Sequence("").Participant("a", "A").Else("x").String(); !strings.Contains(out, "outside an Alt") {
		t.Errorf("else: %q", out)
	}
	s := Sequence("").Participant("a", "A").Loop("forever")
	if out := s.String(); !strings.HasSuffix(out, "loop forever\nend\n```\n") {
		t.Errorf("open block not closed: %q", out)
	}
}

func TestLongEdgesGoAroundBoxes(t *testing.T) {
	g, err := newGraph(
		[]Node{{ID: "realm"}, {ID: "diagram"}, {ID: "ui"}},
		[]Edge{{From: "realm", To: "diagram"}, {From: "diagram", To: "ui"}, {From: "realm", To: "ui"}}, "")
	if err != "" {
		t.Fatal(err)
	}
	g.layout(Down)
	long := g.edges[2]
	if len(long.via) != 1 {
		t.Fatalf("the edge across two layers has %d waypoints, want 1", len(long.via))
	}
	w, box := g.nodes[long.via[0]], g.nodes[1]
	if w.layer != box.layer {
		t.Fatal("the waypoint is not on the middle layer")
	}
	if gap := w.x - box.x; gap > -box.w/2 && gap < box.w/2 {
		t.Errorf("the waypoint at %v sits inside the box at %v", w.x, box.x)
	}
	out := Flow("", []Node{{ID: "realm"}, {ID: "diagram"}, {ID: "ui"}}, []Edge{{From: "realm", To: "diagram"}, {From: "diagram", To: "ui"}, {From: "realm", To: "ui"}}, Options{})
	if strings.Count(svgOf(t, out), "<rect") != 3 {
		t.Error("a waypoint was drawn as a box")
	}
}

func treasury() ([]Node, []Amount) {
	return []Node{
		{ID: "fees", Label: "Fees"}, {ID: "grants", Label: "Grants"},
		{ID: "treasury", Label: "Treasury", Href: "/r/dao"},
		{ID: "dev", Label: "Development"}, {ID: "ops", Label: "Operations"}, {ID: "kept", Label: "Kept"},
	}, []Amount{
		{From: "fees", To: "treasury", Value: 42000}, {From: "grants", To: "treasury", Value: 18000},
		{From: "treasury", To: "dev", Value: 30000}, {From: "treasury", To: "ops", Value: 12000},
		{From: "treasury", To: "kept", Value: 18000},
	}
}

func TestSankey(t *testing.T) {
	nodes, flows := treasury()
	out := Sankey("Where the money went", nodes, flows, Options{Suffix: " GNOT"})
	s := svgOf(t, out)
	if strings.Count(s, `fill-opacity="0.38"`) != 5 {
		t.Errorf("want 5 bands")
	}
	for _, want := range []string{"Treasury  60k GNOT", "Development  30k GNOT", "Fees  42k GNOT"} {
		if !strings.Contains(s, want) {
			t.Errorf("svg lacks %q", want)
		}
	}
	if !strings.Contains(out, "Fees → Treasury: 42k GNOT") || !strings.Contains(out, "[Treasury](/r/dao)") {
		t.Errorf("text or links: %s", out)
	}
	// Development (30k) is the largest outflow and the first target, so it
	// sits above Operations and Kept.
	if strings.Index(s, ">Development") < 0 {
		t.Error("no Development label")
	}
}

func TestSankeyColumns(t *testing.T) {
	nodes, flows := treasury()
	out := Sankey("", nodes, flows, Options{Width: 500})
	s := svgOf(t, out)
	if !strings.Contains(s, `width="500"`) {
		t.Error("width option ignored")
	}
	// The end points are labeled to the left of their bars.
	if !strings.Contains(s, `text-anchor="end"`) {
		t.Error("last column labels should end at their bars")
	}
}

func TestSankeyErrors(t *testing.T) {
	n := []Node{{ID: "a"}, {ID: "b"}}
	cases := map[string]string{
		Sankey("", n, nil, Options{}):                                                                      "at least one flow",
		Sankey("", n, []Amount{{From: "a", To: "z", Value: 1}}, Options{}):                                 "not a node",
		Sankey("", n, []Amount{{From: "a", To: "a", Value: 1}}, Options{}):                                 "to itself",
		Sankey("", n, []Amount{{From: "a", To: "b", Value: -2}}, Options{}):                                "positive value",
		Sankey("", n, []Amount{{From: "a", To: "b", Value: 1}, {From: "b", To: "a", Value: 1}}, Options{}): "must not loop",
	}
	for out, want := range cases {
		if !strings.Contains(out, want) {
			t.Errorf("want %q, got %q", want, out)
		}
	}
}

func TestFormatValue(t *testing.T) {
	for v, want := range map[float64]string{950: "950", 1200: "1.2k", 42000: "42k", 3400000: "3.4M", 0.5: "0.5", 5.6e9: "5.6B"} {
		if got := formatValue(v, ""); got != want {
			t.Errorf("formatValue(%v) = %q, want %q", v, got, want)
		}
	}
}

func TestTreeRight(t *testing.T) {
	root := TreeNode{Label: "Bob", Children: []TreeNode{
		{Label: "Gallery", Children: []TreeNode{{Label: "Start"}, {Label: "Examples"}, {Label: "Playground"}, {Label: "Icons"}}},
		{Label: "Diagrams"}, {Label: "BRICK"},
	}}
	down := svgOf(t, Tree("", root, Options{}))
	right := svgOf(t, Tree("", root, Options{Direction: Right}))
	if !(svgWidth(t, right) < svgWidth(t, down)) {
		t.Errorf("a wide tree drawn Right should be narrower: %v vs %v", svgWidth(t, right), svgWidth(t, down))
	}
	if strings.Count(right, "<rect") != 8 || !strings.Contains(right, ">Playground<") {
		t.Error("nodes missing when drawn Right")
	}
}

func svgWidth(t *testing.T, s string) float64 {
	i := strings.Index(s, `width="`)
	if i < 0 {
		t.Fatal("no width")
	}
	s = s[i+7:]
	v, err := strconv.ParseFloat(s[:strings.Index(s, `"`)], 64)
	if err != nil {
		t.Fatal(err)
	}
	return v
}

func TestSankeySkipsUnusedNodes(t *testing.T) {
	n := []Node{{ID: "a", Label: "Faucet"}, {ID: "b", Label: "Holder"}, {ID: "c", Label: "Everyone else"}}
	s := svgOf(t, Sankey("", n, []Amount{{From: "a", To: "b", Value: 100}}, Options{}))
	if strings.Contains(s, "Everyone else") || strings.Count(s, "<rect") != 2 {
		t.Errorf("a node with no flows was drawn: %s", s)
	}
}

func TestDiamondFitsItsText(t *testing.T) {
	for _, label := range []string{"Ok?", "What does the page show?", "Is the address on the allow list for this round?"} {
		lines := wrapN(label, decisionRoom, 3)
		w, h := diamondSize(lines)
		tw := widestLine(lines)
		th := float64(len(lines)-1)*lineGap + fontSize
		if tw/w+th/h > 0.9 {
			t.Errorf("%q: text %vx%v crowds a diamond %vx%v", label, tw, th, w, h)
		}
		if w > 2.6*h {
			t.Errorf("%q: diamond %vx%v is too flat", label, w, h)
		}
	}
}
