// PKGPATH: gno.land/r/test/main

package main

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/bricks/v0"
)

func main(cur realm) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("alice")))
	bricks.Claim(cross(cur))
	testing.SkipHeights(10)
	bricks.Claim(cross(cur))
}

// Error:
// bricks: claim again in 1h 0m
