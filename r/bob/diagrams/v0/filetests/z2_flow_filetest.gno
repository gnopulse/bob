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
	alice, bob := testutils.TestAddress("alice"), testutils.TestAddress("bob")
	testing.SetRealm(testing.NewUserRealm(alice))
	bricks.Claim(cross(cur))
	bricks.Transfer(cross(cur), bob, 30_000_000)
	testing.SetRealm(testing.NewUserRealm(bob))
	bricks.Claim(cross(cur))

	out := diagrams.Render("?addr=" + bob.String())
	for _, want := range []string{"Faucet → g1vfhk…", ": 100 BRICK", "Everyone else → g1vfhk…", ": 30 BRICK", "→ Still held: 130 BRICK"} {
		println(want, strings.Contains(out, want))
	}
	println("sent", strings.Contains(out, "Sent on"))
	out = diagrams.Render("?addr=" + alice.String())
	println(strings.Contains(out, "→ Sent on: 30 BRICK"), strings.Contains(out, "→ Still held: 70 BRICK"))
}

// Output:
// Faucet → g1vfhk… true
// : 100 BRICK true
// Everyone else → g1vfhk… true
// : 30 BRICK true
// → Still held: 130 BRICK true
// sent false
// true true
