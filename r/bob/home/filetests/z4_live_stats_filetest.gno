// PKGPATH: gno.land/r/test/main

package main

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/bricks/v1"
	"gno.land/r/bob/home"
)

func main(cur realm) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	bricks.Claim(cross(cur))
	out := home.Render("")
	println(strings.Contains(out, "BRICK holders"), strings.Contains(out, "Be the first"))
}

// Output:
// true false
