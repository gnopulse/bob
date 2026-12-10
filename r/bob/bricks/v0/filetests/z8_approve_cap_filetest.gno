// PKGPATH: gno.land/r/test/main

package main

import (
	"strconv"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/bricks/v0"
)

func main(cur realm) {
	alice := testutils.TestAddress("alice")
	testing.SetRealm(testing.NewUserRealm(alice))
	for i := 0; i < 20; i++ {
		bricks.Approve(cross(cur), testutils.TestAddress("s"+strconv.Itoa(i)), 1)
	}
	// Changing an existing spender is still allowed at the cap.
	bricks.Approve(cross(cur), testutils.TestAddress("s0"), 2)
	println(len(bricks.SpendersOf(alice)))
	bricks.Approve(cross(cur), testutils.TestAddress("s20"), 1)
}

// Output:
// 20

// Error:
// bricks: too many spenders approved; revoke one first
