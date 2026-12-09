// PKGPATH: gno.land/r/test/main

package main

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/bricks/v0"
)

func main(cur realm) {
	alice := testutils.TestAddress("alice")
	testing.SetRealm(testing.NewUserRealm(alice))
	bricks.Claim(cross(cur))
	println(bricks.BalanceOf(alice), bricks.ClaimsOf(alice), bricks.Holders())

	// An hour later the faucet opens again.
	testing.SkipHeights(721)
	bricks.Claim(cross(cur))
	println(bricks.BalanceOf(alice), bricks.ClaimsOf(alice), bricks.TotalSupply())
}

// Output:
// 100000000 1 1
// 200000000 2 200000000
