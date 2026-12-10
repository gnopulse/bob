// PKGPATH: gno.land/r/test/main

package main

import (
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/gallery/v0"
	"gno.land/r/gov/dao"
	govinit "gno.land/r/gov/dao/init/v0"
)

func main(cur realm) {
	alice := testutils.TestAddress("alice")
	bob := testutils.TestAddress("bob")
	testing.SetRealm(testing.NewUserRealm(alice))
	govinit.InitWithUsers(cross(cur), alice, bob)

	long := strings.Repeat("A long description line. ", 200)
	updates := "\n\n## Validator Updates\n"
	for i := 0; i < 40; i++ {
		updates += "- " + testutils.TestAddress("v"+strconv.Itoa(i)).String() + ": add (power 4)\n"
	}
	for i := 0; i < 400; i++ {
		desc := long
		switch i % 4 {
		case 0:
			desc += updates
		case 1:
			desc += "\n\n## Some future section\n- g1 nothing we know: frobnicate\n"
		case 2:
			desc = "## Validator Updates\n- " + bob.String() + ": set (weight 9)\n- broken line\n"
		}
		dao.MustCreateProposal(cross(cur), dao.NewProposalRequest("Proposal "+strconv.Itoa(i), desc, nil))
	}
	page := gallery.Render("examples/govdao")
	println(strings.Contains(page, "400"), strings.Contains(page, "Proposal 399"))
	// Pages never repeat a proposal: 399 is the card, 398..394 on page 1,
	// 393..389 on page 2.
	p1, p2 := gallery.Render("examples/govdao?page=1"), gallery.Render("examples/govdao?page=2")
	println(strings.Contains(p1, "#394 "), strings.Contains(p2, "#394 "), strings.Contains(p2, "#393 "))
	last := gallery.Render("examples/govdao?page=80")
	println(strings.Contains(last, "Proposal 0"), strings.Contains(gallery.Render("examples/govdao?page=9999"), "Proposal 0"))
}

// Output:
// true true
// true false true
// true true
