package diagrams

import (
	"strings"
	"testing"
)

func TestPageRenders(t *testing.T) {
	out := Render("")
	for _, want := range []string{
		"Where a BRICK claim stands", "Which Bob component do I need?", "What Bob is built from",
		"Every page of Bob", "What a sign button does", "Where value went", "A DAO treasury", "```mermaid\nsequenceDiagram",
		"data:image/svg+xml;base64,", "/r/bob/gallery/v1:charts", "/r/bob/home",
	} {
		if !strings.Contains(out, want) {
			t.Errorf("page lacks %q", want)
		}
	}
	if strings.Contains(out, "Diagram not drawn") {
		t.Error("a diagram on the page failed to draw")
	}
}

func TestBadAddress(t *testing.T) {
	if out := Render("?addr=nope"); !strings.Contains(out, "Not an address") {
		t.Error("a bad address is not reported")
	}
}

func TestUnknownRoute(t *testing.T) {
	if out := Render("x"); !strings.Contains(out, "Page not found") {
		t.Error("unknown route")
	}
}
