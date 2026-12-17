// PKGPATH: gno.land/r/test/main

package main

import (
	"strings"
	"testing"

	"gno.land/r/bob/home"
)

func main(cur realm) {
	testing.SetRealm(testing.NewUserRealm(address("g1x4z24q2v95kct7yf7ez8g5kkysl58tnkez2gc9")))
	home.AddLink(cross(cur), "Diagrams", "/r/bob/graph/v0", "Flowcharts and state diagrams.")
	home.AddLink(cross(cur), "Gallery v2", "/r/bob/gallery/v2", "")
	out := home.Render("")
	println(strings.Contains(out, "## New"), strings.Index(out, "Gallery v2") < strings.Index(out, "Diagrams"))
	println(len(home.Links()))

	home.RemoveLink(cross(cur), "/r/bob/graph/v0")
	println(len(home.Links()), home.Links()[0].Title)
}

// Output:
// true true
// 2
// 1 Gallery v2
