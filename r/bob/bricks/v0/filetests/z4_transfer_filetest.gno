// PKGPATH: gno.land/r/test/main

package main

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/bricks/v0"
)

func main(cur realm) {
	alice := testutils.TestAddress("alice")
	bob := testutils.TestAddress("bob")
	carol := testutils.TestAddress("carol")

	testing.SetRealm(testing.NewUserRealm(alice))
	bricks.Claim(cross(cur))
	bricks.Transfer(cross(cur), bob, 30_000_000)
	println(bricks.BalanceOf(alice), bricks.BalanceOf(bob), bricks.Holders())

	bricks.Approve(cross(cur), carol, 5_000_000)
	testing.SetRealm(testing.NewUserRealm(carol))
	bricks.TransferFrom(cross(cur), alice, carol, 5_000_000)
	println(bricks.BalanceOf(alice), bricks.BalanceOf(carol), bricks.Allowance(alice, carol))

	// Bob sends everything back and leaves the holders list.
	testing.SetRealm(testing.NewUserRealm(bob))
	bricks.Transfer(cross(cur), alice, 30_000_000)
	println(bricks.Holders())

	page := bricks.Render("activity")
	println(strings.Count(page, "Transfer"), strings.Count(page, "Claim"))
}

// Output:
// 70000000 30000000 2
// 65000000 5000000 0
// 2
// 3 1
