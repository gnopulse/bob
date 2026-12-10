package chart

import (
	"strconv"
	"encoding/base64"
	"math"
	"strings"
	"testing"
	"time"

	"gno.land/p/nt/uassert/v0"
)

// decode returns the alt text and the SVG source of a markdown image.
func decode(t *testing.T, img string) (alt, src string) {
	t.Helper()
	const pre = "](data:image/svg+xml;base64,"
	i := strings.Index(img, pre)
	if !strings.HasPrefix(img, "![") || i < 0 || !strings.HasSuffix(img, ")") {
		t.Fatalf("not a data image: %.80s", img)
	}
	raw, err := base64.StdEncoding.DecodeString(img[i+len(pre) : len(img)-1])
	if err != nil {
		t.Fatalf("bad base64: %v", err)
	}
	return img[2:i], string(raw)
}

func TestNiceTicks(t *testing.T) {
	cases := []struct {
		lo, hi           float64
		wantMin, wantMax float64
	}{
		{0, 41, 0, 50},
		{0, 1, 0, 1},
		{0, 0, 0, 1},
		{5, 5, 0, 5},
		{-5, -5, -5, 0},
		{-12, 30, -20, 30},
		{0, 0.07, 0, 0.08},
		{0, 1234567, 0, 1250000},
	}
	for _, c := range cases {
		ticks, min, max := niceTicks(c.lo, c.hi, 4)
		if min != c.wantMin || max != c.wantMax {
			t.Errorf("niceTicks(%v, %v) = [%v, %v], want [%v, %v] (ticks %v)", c.lo, c.hi, min, max, c.wantMin, c.wantMax, ticks)
		}
		if len(ticks) < 2 || ticks[0] != min || ticks[len(ticks)-1] != max {
			t.Errorf("ticks %v do not span [%v, %v]", ticks, min, max)
		}
	}
}

func TestFormatValue(t *testing.T) {
	cases := []struct {
		v    float64
		f    Format
		want string
	}{
		{1234, Compact, "1.2k"},
		{999, Compact, "999"},
		{0.5, Compact, "0.5"},
		{2500000, Compact, "2.5M"},
		{1234567, Integer, "1,234,567"},
		{-1234, Integer, "-1,234"},
		{3.14159, Decimal, "3.14"},
		{0.256, Percent, "25.6%"},
		{0, Compact, "0"},
	}
	for _, c := range cases {
		if got := formatValue(c.v, c.f, "", ""); got != c.want {
			t.Errorf("formatValue(%v, %v) = %q, want %q", c.v, c.f, got, c.want)
		}
	}
	if got := formatValue(5, Integer, "$", " GNOT"); got != "$5 GNOT" {
		t.Errorf("prefix/suffix: %q", got)
	}
}

func TestDownsample(t *testing.T) {
	labels := make([]string, 1000)
	vals := make([]float64, 1000)
	for i := range labels {
		labels[i] = groupInt(int64(i))
		vals[i] = float64(i)
	}
	ls, vs := downsample(labels, [][]float64{vals}, 100, false)
	if len(ls) != 100 || len(vs[0]) != 100 {
		t.Fatalf("got %d labels, %d values", len(ls), len(vs[0]))
	}
	if ls[99] != "999" {
		t.Errorf("last bucket should end at the last label, got %q", ls[99])
	}
	if vs[0][0] != 4.5 {
		t.Errorf("first bucket average = %v, want 4.5", vs[0][0])
	}
	same, _ := downsample(labels[:10], [][]float64{vals[:10]}, 100, false)
	if len(same) != 10 {
		t.Error("short series should be kept")
	}
}

func TestBar(t *testing.T) {
	img := Bar("Claims", []Point{{"Mon", 12}, {"Tue", 30}, {"Wed", 22}}, Options{ShowValues: true})
	alt, src := decode(t, img)
	if alt != "Claims. Bar chart: Mon 12, Tue 30, Wed 22" {
		t.Errorf("alt = %q", alt)
	}
	if strings.Count(src, "<rect") != 3 {
		t.Errorf("want 3 bars, got %d", strings.Count(src, "<rect"))
	}
	for _, want := range []string{">Mon</text>", ">Wed</text>", ">30</text>", "<title>Claims</title>"} {
		if !strings.Contains(src, want) {
			t.Errorf("missing %q", want)
		}
	}
	if img != Bar("Claims", []Point{{"Mon", 12}, {"Tue", 30}, {"Wed", 22}}, Options{ShowValues: true}) {
		t.Error("charts must be deterministic")
	}
}

func TestBarNegativeAndBadValues(t *testing.T) {
	img := Bar("", []Point{{"a", -5}, {"b", math.NaN()}, {"c", math.Inf(1)}, {"d", 10}}, Options{})
	alt, src := decode(t, img)
	if alt != "Bar chart: a -5, b 0, c 0, d 10" {
		t.Errorf("alt = %q", alt)
	}
	if strings.Contains(src, "NaN") || strings.Contains(src, "Inf") {
		t.Errorf("non-finite value leaked into the SVG")
	}
}

func TestBarsGroupedAndStacked(t *testing.T) {
	series := []Series{{Name: "In", Values: []float64{1, 2}}, {Name: "Out", Values: []float64{3}}}
	alt, src := decode(t, Bars("", []string{"W1", "W2"}, series, Options{}))
	if alt != "Bar chart of In, Out: W1 1/3, W2 2/0" {
		t.Errorf("alt = %q", alt)
	}
	if !strings.Contains(src, ">In</text>") || !strings.Contains(src, ">Out</text>") {
		t.Error("legend missing")
	}
	_, stacked := decode(t, Bars("", []string{"W1", "W2"}, series, Options{Stacked: true, ShowValues: true}))
	if !strings.Contains(stacked, ">4</text>") {
		t.Error("stack total missing")
	}
	_, nolegend := decode(t, Bars("", []string{"W1"}, series, Options{HideLegend: true}))
	if strings.Contains(nolegend, ">In</text>") {
		t.Error("legend shown when hidden")
	}
}

func TestBarCapsBars(t *testing.T) {
	pts := make([]Point, 500)
	for i := range pts {
		pts[i] = Point{groupInt(int64(i)), float64(i)}
	}
	_, src := decode(t, Bar("", pts, Options{}))
	if n := strings.Count(src, "<rect"); n != 60 {
		t.Errorf("want 60 bars after bucketing, got %d", n)
	}
}

func TestLine(t *testing.T) {
	alt, src := decode(t, Line("Holders", []string{"d1", "d2", "d3"}, []Series{{Name: "H", Values: []float64{10, 30, 20}}}, Options{Area: true}))
	if alt != "Holders. Line chart from d1 to d3. starts at 10, ends at 20, high 30 (d2), low 10 (d1)" {
		t.Errorf("alt = %q", alt)
	}
	if !strings.Contains(src, "<polyline") || !strings.Contains(src, `fill-opacity="0.22"`) {
		t.Error("line or area missing")
	}
	// A single point draws a dot, not a line.
	_, one := decode(t, Line("", []string{"x"}, []Series{{Values: []float64{5}}}, Options{}))
	if strings.Contains(one, "<polyline") || !strings.Contains(one, "<circle") {
		t.Error("single point should be a dot")
	}
}

func TestLineDownsamplesLongSeries(t *testing.T) {
	n := 5000
	labels := make([]string, n)
	vals := make([]float64, n)
	for i := range labels {
		labels[i] = "b" + groupInt(int64(i))
		vals[i] = float64(i % 97)
	}
	img := Line("", labels, []Series{{Values: vals}}, Options{})
	_, src := decode(t, img)
	i := strings.Index(src, `points="`)
	pts := strings.Count(src[i:strings.Index(src[i+8:], `"`)+i+8], ",")
	if pts != 240 {
		t.Errorf("want 240 points, got %d", pts)
	}
	if len(img) > 40000 {
		t.Errorf("chart too large: %d bytes", len(img))
	}
}

func TestSparkline(t *testing.T) {
	alt, src := decode(t, Sparkline([]float64{1, 3, 2, 5}, 0, 0))
	if alt != "Trend up, from 1 to 5" {
		t.Errorf("alt = %q", alt)
	}
	if !strings.Contains(src, `width="120" height="28"`) {
		t.Error("default size wrong")
	}
	alt, _ = decode(t, Sparkline([]float64{5, 1}, 0, 0))
	if alt != "Trend down, from 5 to 1" {
		t.Errorf("alt = %q", alt)
	}
	alt, _ = decode(t, Sparkline(nil, 0, 0))
	if alt != "No data yet" {
		t.Errorf("alt = %q", alt)
	}
}

func TestDonut(t *testing.T) {
	alt, src := decode(t, Donut("Supply", []Point{{"a", 1}, {"b", 3}, {"z", 0}, {"neg", -2}}, Options{}))
	if alt != "Supply. Donut chart, total 4: b 75%, a 25%" {
		t.Errorf("alt = %q", alt)
	}
	if strings.Count(src, "<path") != 2 {
		t.Error("want 2 arcs")
	}
	// One slice is a full ring.
	_, one := decode(t, Donut("", []Point{{"all", 7}}, Options{}))
	if !strings.Contains(one, "<circle") {
		t.Error("single slice should be a circle")
	}
	// More than eight slices merge into Other.
	var many []Point
	for i := 0; i < 20; i++ {
		many = append(many, Point{"p" + groupInt(int64(i)), float64(i + 1)})
	}
	alt, _ = decode(t, Donut("", many, Options{}))
	if !strings.Contains(alt, "p19 9.5%") || !strings.Contains(alt, "Other") || strings.Contains(alt, "p0 ") {
		t.Errorf("Other merge wrong: %q", alt)
	}
}

func TestHBar(t *testing.T) {
	alt, src := decode(t, HBar("Top", []Point{{"router", 48210}, {"bricks", 21400}}, Options{Format: Integer}))
	if alt != "Top. Bar chart: router 48,210, bricks 21,400" {
		t.Errorf("alt = %q", alt)
	}
	if !strings.Contains(src, ">48,210</text>") {
		t.Error("value label missing")
	}
}

func TestEmptyCharts(t *testing.T) {
	for name, img := range map[string]string{
		"bar":   Bar("T", nil, Options{}),
		"bars":  Bars("T", []string{"a"}, nil, Options{}),
		"line":  Line("T", nil, nil, Options{}),
		"donut": Donut("T", []Point{{"x", 0}}, Options{}),
		"hbar":  HBar("T", nil, Options{}),
	} {
		alt, src := decode(t, img)
		if alt != "T: no data yet" || !strings.Contains(src, "No data yet") {
			t.Errorf("%s: alt %q", name, alt)
		}
	}
}

func TestHostileLabelsAreEscaped(t *testing.T) {
	img := Bar(`<script>x</script>`, []Point{{`"><img src=x onerror=alert(1)>`, 1}, {"](javascript:alert(1))", 2}}, Options{})
	alt, src := decode(t, img)
	if strings.Contains(src, "<script") || strings.Contains(src, "<img") {
		t.Errorf("markup leaked into SVG: %s", src)
	}
	if strings.Contains(alt, "](javascript") && !strings.Contains(alt, `\](javascript`) {
		t.Errorf("alt not escaped: %q", alt)
	}
}

func TestColorsValidated(t *testing.T) {
	_, src := decode(t, Bar("", []Point{{"a", 1}}, Options{Colors: []string{`red" onload="x`}}))
	if strings.Contains(src, "onload") {
		t.Error("invalid color accepted")
	}
	_, src = decode(t, Bar("", []Point{{"a", 1}}, Options{Colors: []string{"#ff0000"}}))
	if !strings.Contains(src, `fill="#ff0000"`) {
		t.Error("valid color dropped")
	}
	_, src = decode(t, Line("", []string{"a", "b"}, []Series{{Values: []float64{1, 2}, Color: "#123abc"}}, Options{}))
	if !strings.Contains(src, `stroke="#123abc"`) {
		t.Error("series color dropped")
	}
}

func TestSizeClamped(t *testing.T) {
	_, src := decode(t, Bar("", []Point{{"a", 1}}, Options{Width: 99999, Height: 1}))
	if !strings.Contains(src, `width="1200" height="80"`) {
		t.Errorf("size not clamped: %.120s", src)
	}
}

func TestIntegerAxisHasWholeSteps(t *testing.T) {
	_, src := decode(t, Bar("", []Point{{"a", 0}, {"b", 1}}, Options{Format: Integer}))
	for _, want := range []string{">0</text>", ">1</text>", ">2</text>", ">3</text>", ">4</text>"} {
		if !strings.Contains(src, want) {
			t.Errorf("axis missing %q", want)
		}
	}
}

func TestHeatmap(t *testing.T) {
	out := Heatmap("Activity", []string{"Mon", "Tue"}, []string{"0h", "6h", "12h"}, [][]float64{{1, 5, 2}, {0, 9}}, Options{})
	alt := altOf(t, out)
	uassert.True(t, strings.Contains(alt, "Activity: 2 rows by 3 columns, total 17"))
	uassert.True(t, strings.Contains(alt, "highest 9 at Tue, 6h"))
	uassert.True(t, strings.Contains(altOf(t, Heatmap("H", nil, nil, nil, Options{})), "no data yet"))
}

func TestCalendar(t *testing.T) {
	start := time.Date(2026, 1, 5, 0, 0, 0, 0, time.UTC) // a Monday
	vals := make([]float64, 400)
	vals[399] = 7
	vals[398] = 3
	alt := altOf(t, Calendar("Claims", start, vals, Options{}))
	uassert.True(t, strings.Contains(alt, "10 over 371 days"), alt)
	uassert.True(t, strings.Contains(alt, "active on 2 days, busiest day 7"))
}

func TestGauge(t *testing.T) {
	uassert.True(t, strings.Contains(altOf(t, Gauge("Quorum", 62, 100, 0.5, Options{})), "Quorum: 62%, 62 of 100"))
	uassert.True(t, strings.Contains(altOf(t, Gauge("", 300, 100, 0, Options{})), "100%"))
	uassert.True(t, strings.Contains(altOf(t, Gauge("", 5, 0, 0, Options{})), "0%"))
}

func altOf(t *testing.T, img string) string {
	t.Helper()
	alt, src := decode(t, img)
	if !strings.HasPrefix(src, "<svg") {
		t.Fatalf("not an svg: %.60s", src)
	}
	return alt
}

func TestLimitsAndAggregation(t *testing.T) {
	labels := make([]string, 30)
	vals := make([]float64, 30)
	for i := range labels {
		labels[i] = "d" + strconv.Itoa(i+1)
		vals[i] = 1
	}
	// MaxPoints 1 no longer turns the limit off: it means the minimum, 2.
	alt := altOf(t, Bars("Claims", labels, []Series{{Values: vals}}, Options{MaxPoints: 1, Sum: true}))
	uassert.True(t, strings.Contains(alt, "d15 15, d30 15"), alt)
	uassert.True(t, strings.Contains(alt, "Each point adds up about 15 values"), alt)
	avg := altOf(t, Line("Holders", labels, []Series{{Values: vals}}, Options{MaxPoints: 3}))
	uassert.True(t, strings.Contains(avg, "Each point averages about 10 values"), avg)
	// No note when nothing was merged.
	uassert.False(t, strings.Contains(altOf(t, Bars("x", labels[:5], []Series{{Values: vals[:5]}}, Options{})), "Each point"))
	// A huge MaxPoints is capped.
	uassert.Equal(t, 200, Options{MaxPoints: 1_000_000}.limit(60, 200))
	// Series past the cap are dropped.
	many := make([]Series, 20)
	for i := range many {
		many[i] = Series{Name: "s" + strconv.Itoa(i), Values: []float64{1, 2}}
	}
	ml := altOf(t, Line("m", []string{"a", "b"}, many, Options{}))
	uassert.True(t, strings.Contains(ml, "s11"))
	uassert.False(t, strings.Contains(ml, "s12"))
}

func TestTracker(t *testing.T) {
	ticks := []Tick{{"d1", OK}, {"d2", OK}, {"d3", Down}, {"d4", Down}, {"d5", Degraded}, {"d6", Unknown}, {"d7", OK}}
	alt := altOf(t, Tracker("Uptime", ticks, Options{}))
	uassert.True(t, strings.Contains(alt, "Uptime: 7 intervals from d1 to d7"), alt)
	uassert.True(t, strings.Contains(alt, "50% up"), alt) // 3 of 6 known
	uassert.True(t, strings.Contains(alt, "2 down"), alt)
	uassert.True(t, strings.Contains(alt, "longest outage 2 from d3"), alt)
	long := make([]Tick, 200)
	uassert.True(t, strings.Contains(altOf(t, Tracker("", long, Options{})), "90 intervals"))
	uassert.True(t, strings.Contains(altOf(t, Tracker("x", []Tick{{"a", State(9)}}, Options{})), "1 no data"))
}

func TestSegments(t *testing.T) {
	alt := altOf(t, Segments("Votes", []Point{{"Yes", 30}, {"No", 10}, {"Zero", 0}}, Options{}))
	uassert.True(t, strings.Contains(alt, "Total 40: Yes 30 (75%), No 10 (25%)"), alt)
	var many []Point
	for i := 0; i < 10; i++ {
		many = append(many, Point{"p" + strconv.Itoa(i), float64(i + 1)})
	}
	m := altOf(t, Segments("", many, Options{}))
	uassert.True(t, strings.Contains(m, "p9 10"), m)
	uassert.True(t, strings.Contains(m, "Other 6"), m) // p0 + p1 + p2 = 1+2+3
	uassert.False(t, strings.Contains(m, "p0 "), m)
}

func TestBullet(t *testing.T) {
	uassert.True(t, strings.Contains(altOf(t, Bullet("Quorum", 58, 60, 0, Options{})), "Quorum: 58 of 60, 2 to go"))
	uassert.True(t, strings.Contains(altOf(t, Bullet("", 70, 60, 100, Options{})), "target reached"))
	uassert.Equal(t, "5", altOf(t, Bullet("", 5, 0, 0, Options{})))
}

func TestTrackerNarrow(t *testing.T) {
	ticks := make([]Tick, 90)
	for i := range ticks {
		ticks[i].State = OK
	}
	out := Tracker("", ticks, Options{Width: 160})
	_, src := decode(t, out)
	uassert.False(t, strings.Contains(src, `width="-`), "no negative widths at the minimum size")
	uassert.Equal(t, 90, strings.Count(src, "<rect")-0-strings.Count(src, `height="10"`), "every interval drawn")
}
