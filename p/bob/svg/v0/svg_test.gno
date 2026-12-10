package svg

import (
	"encoding/base64"
	"strings"
	"testing"
)

func TestN(t *testing.T) {
	cases := []struct {
		in   float64
		want string
	}{
		{0, "0"}, {1, "1"}, {1.5, "1.5"}, {1.25, "1.25"}, {1.256, "1.26"},
		{1.204, "1.2"}, {-2.5, "-2.5"}, {-0.001, "0"}, {100, "100"}, {0.05, "0.05"},
	}
	for _, c := range cases {
		if got := N(c.in); got != c.want {
			t.Errorf("N(%v) = %q, want %q", c.in, got, c.want)
		}
	}
}

func TestDocString(t *testing.T) {
	d := New(100, 20).Title("a <b> & c")
	d.Rect(0, 0, 100, 20, 4, Teal)
	d.Text(50, 14, `x<script>"y"`, 11, Middle, Ink, 600)
	got := d.String()
	for _, want := range []string{
		`<svg xmlns="http://www.w3.org/2000/svg" width="100" height="20" viewBox="0 0 100 20"`,
		`<title>a &lt;b&gt; &amp; c</title>`,
		`<rect x="0" y="0" width="100" height="20" rx="4" fill="#2F8F7A"/>`,
		`font-weight="600">x&lt;script&gt;&#34;y&#34;</text>`,
	} {
		if !strings.Contains(got, want) {
			t.Errorf("missing %q in\n%s", want, got)
		}
	}
	if strings.Contains(got, "<script") {
		t.Errorf("unescaped script tag in %s", got)
	}
}

func TestSkipsEmptyShapes(t *testing.T) {
	d := New(10, 10)
	d.Rect(0, 0, 0, 5, 0, Teal).Circle(1, 1, 0, Teal).Path("", Teal).Text(0, 0, "", 10, Start, Ink, 0)
	d.Polyline(nil, nil, Teal, 1)
	if strings.Contains(d.String(), "<rect") || strings.Contains(d.String(), "<circle") ||
		strings.Contains(d.String(), "<path") || strings.Contains(d.String(), "<text") ||
		strings.Contains(d.String(), "<polyline") {
		t.Errorf("empty shapes drawn: %s", d.String())
	}
}

func TestAttrsRejectHandlers(t *testing.T) {
	d := New(10, 10)
	d.Rect(0, 0, 5, 5, 0, Teal, "onload", "alert(1)", "opacity", "0.5", "x\" y", "1", "fill-opacity", `1" onclick="x`)
	s := d.String()
	if strings.Contains(s, "onload") || strings.Contains(s, "alert") || strings.Contains(s, "x\" y") {
		t.Errorf("unsafe attribute kept: %s", s)
	}
	if !strings.Contains(s, `opacity="0.5"`) {
		t.Errorf("safe attribute dropped: %s", s)
	}
	if strings.Contains(s, `onclick="x"`) {
		t.Errorf("attribute value broke out of quotes: %s", s)
	}
}

func TestControlCharsStripped(t *testing.T) {
	d := New(10, 10)
	d.Text(0, 0, "a\x00b\x1fc\nd", 10, Start, Ink, 0)
	if !strings.Contains(d.String(), ">abc d</text>") {
		t.Errorf("control characters kept: %s", d.String())
	}
}

func TestDataURIRoundTrip(t *testing.T) {
	d := New(4, 4).Circle(2, 2, 2, Blue)
	uri := d.DataURI()
	const prefix = "data:image/svg+xml;base64,"
	if !strings.HasPrefix(uri, prefix) {
		t.Fatalf("bad prefix: %s", uri)
	}
	raw, err := base64.StdEncoding.DecodeString(uri[len(prefix):])
	if err != nil {
		t.Fatal(err)
	}
	if string(raw) != d.String() {
		t.Errorf("round trip mismatch")
	}
}

func TestImageAlt(t *testing.T) {
	img := New(1, 1).Image("50% [done] *now*\n")
	if !strings.HasPrefix(img, `![50% \[done\] \*now\* ](data:image/svg+xml;base64,`) {
		t.Errorf("alt not escaped: %s", img[:60])
	}
	if !strings.HasSuffix(img, ")") {
		t.Errorf("image not closed")
	}
}

func TestTextWidthAndTruncate(t *testing.T) {
	if TextWidth("", 10) != 0 {
		t.Error("empty width")
	}
	if TextWidth("WWW", 10) <= TextWidth("iii", 10) {
		t.Error("wide letters not wider")
	}
	if got := Truncate("hello", 10, 1000); got != "hello" {
		t.Errorf("truncated short text: %q", got)
	}
	got := Truncate("a very long label indeed", 10, 60)
	if !strings.HasSuffix(got, "…") || TextWidth(got, 10) > 60 {
		t.Errorf("bad truncate: %q (%v)", got, TextWidth(got, 10))
	}
	if got := Truncate("WWWW", 10, 1); got != "…" {
		t.Errorf("tiny budget: %q", got)
	}
}

func TestColorCycles(t *testing.T) {
	if Color(0) != Teal || Color(len(Series)) != Teal || Color(-1) != Blue {
		t.Error("color cycling wrong")
	}
}

func TestAnchorRestricted(t *testing.T) {
	d := New(10, 10)
	d.Text(0, 0, "x", 12, Anchor(`end" onload="alert(1)`), "#000", 400)
	s := d.String()
	if strings.Contains(s, "onload") || !strings.Contains(s, `text-anchor="start"`) {
		t.Errorf("anchor not restricted: %s", s)
	}
}
