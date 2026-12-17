package home

import (
	"strings"
	"testing"
)

func TestRenderLinksEveryPart(t *testing.T) {
	out := Render("")
	for _, want := range []string{
		"/r/bob/gallery/v1", "/r/bob/gallery/v1:start", "/r/bob/gallery/v1:playground", "/r/bob/gallery/v1:examples", "/r/bob/bricks/v1",
		"gno.land/p/bob/ui/v1", "gno.land/p/bob/chart/v0", "gno.land/p/bob/action/v1", "gno.land/p/bob/svg/v0",
		"/p/bob/ui/v1", "llms.txt", "/r/bob/diagrams/v0", "gno.land/p/bob/diagram/v0", "r/bob/dev/starter/v0",
		"Live on this page", "Be the first to claim BRICK", "Claim 100 BRICK", "onyx.testnets.gno.land",
	} {
		if !strings.Contains(out, want) {
			t.Errorf("home page does not link %q", want)
		}
	}
	if strings.Count(out, "See them in the gallery") != 3 {
		t.Error("the SVG engine card should not link to the gallery")
	}
	if strings.Contains(out, "## New") {
		t.Error("the New section shows with no links")
	}
}

func TestUnknownRoute(t *testing.T) {
	if out := Render("nope"); !strings.Contains(out, "Page not found") {
		t.Errorf("unknown route: %s", out)
	}
}

func TestValidHref(t *testing.T) {
	for href, want := range map[string]bool{
		"/r/nym-bobkit001/graph/v0":        true,
		"/p/nym-bobkit001/graph/v0$source": true,
		"/r/a/b:page?x=1&y=2":              true,
		"https://evil.example":             false,
		"//evil.example/r/":                false,
		"/r//x":                            false,
		"/u/someone":                       false,
		"/r/a\"onclick":                    false,
		"/r/a) [x](https://evil.example":   false,
		"/r/" + strings.Repeat("a", 200):   false,
		"":                                 false,
	} {
		if got := validHref(href); got != want {
			t.Errorf("validHref(%q) = %v, want %v", href, got, want)
		}
	}
}
