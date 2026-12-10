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
	bricks.Approve(cross(cur), bob, 30_000_000)
	bricks.Approve(cross(cur), carol, 5_000_000)
	println(len(bricks.SpendersOf(alice)), bricks.Allowance(alice, bob))

	// The account page lists both, with links to change or revoke.
	page := bricks.Render("account?addr=" + alice.String())
	println(strings.Contains(page, "30 BRICK left"), strings.Contains(page, "Revoke"))

	// Revoking removes carol.
	bricks.Approve(cross(cur), carol, 0)
	println(len(bricks.SpendersOf(alice)))

	// bob spends all of his allowance and drops off the list.
	testing.SetRealm(testing.NewUserRealm(bob))
	bricks.TransferFrom(cross(cur), alice, bob, 30_000_000)
	println(bricks.BalanceOf(bob), len(bricks.SpendersOf(alice)))
	println(strings.Contains(bricks.Render("account?addr="+alice.String()), "No spenders approved"))
}

// Output:
// 2 30000000
// true true
// 1
// 30000000 0
// true
