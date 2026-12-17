// PKGPATH: gno.land/r/test/main

package main

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/bricks/v1"
	"gno.land/r/bob/diagrams/v0"
)

func main(cur realm) {
	alice := testutils.TestAddress("alice")
	page := "?addr=" + alice.String()
	println(strings.Contains(diagrams.Render(page), "**Now: Never claimed**"))
	println(strings.Contains(diagrams.Render(page), "No BRICK yet"))

	testing.SetRealm(testing.NewUserRealm(alice))
	bricks.Claim(cross(cur))
	out := diagrams.Render(page)
	println(strings.Contains(out, "**Now: Waiting an hour**"), strings.Contains(out, "can claim again in about 60 minutes"), strings.Contains(out, "has claimed 1 time and holds 100 BRICK"))

	println(strings.Contains(out, "Sankey chart, Where g1v9kx…"), strings.Contains(out, "Faucet → g1v9kx"))
	println(strings.Contains(diagrams.Render(page), "No BRICK yet"))

	testing.SkipHeights(721)
	println(strings.Contains(diagrams.Render(page), "**Now: Can claim again**"))
}

// Output:
// true
// true
// true true true
// true true
// false
// true
