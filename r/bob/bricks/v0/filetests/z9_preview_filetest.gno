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
	testing.SetRealm(testing.NewUserRealm(alice))
	bricks.Claim(cross(cur))

	send := bricks.Render("send?to=" + bob.String() + "&amount=40&from=" + alice.String())
	println(strings.Contains(send, "`100 BRICK` → `60 BRICK`"), strings.Contains(send, "`0 BRICK` → `40 BRICK`"))
	println(strings.Contains(bricks.Render("send?to="+bob.String()+"&amount=500&from="+alice.String()), "Not enough BRICK"))
	println(strings.Contains(bricks.Render("send?to="+bob.String()+"&amount=4"), "Add your address"))

	ap := bricks.Render("approve?spender=" + bob.String() + "&amount=25&from=" + alice.String())
	println(strings.Contains(ap, "`25 BRICK` *\\(new\\)*"), strings.Contains(ap, "`25 BRICK`"), strings.Contains(ap, "1 added"))
	bricks.Approve(cross(cur), bob, 25_000_000)
	println(strings.Contains(bricks.Render("approve?spender="+bob.String()+"&amount=25&from="+alice.String()), "Nothing changes"))
	println(strings.Contains(bricks.Render("approve?spender="+bob.String()+"&amount=0&from="+alice.String()), "1 removed"))
	println(strings.Contains(bricks.Render("account?addr="+alice.String()), "from="+alice.String()))
}

// Output:
// true true
// true
// true
// true true true
// true
// true
// true
