// PKGPATH: gno.land/r/test/main

package main

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/gallery/v0"
	"gno.land/r/gov/dao"
	govinit "gno.land/r/gov/dao/init/v0"
)

func main(cur realm) {
	alice := testutils.TestAddress("alice")
	testing.SetRealm(testing.NewUserRealm(alice))
	govinit.InitWithUsers(cross(cur), alice)

	println(strings.Contains(gallery.Render("examples/govdao"), "No GovDAO proposals"))

	dao.MustCreateProposal(cross(cur), dao.NewProposalRequest("Fund the docs sprint", "Pay two writers for a month.\n\nDetails follow.", nil))
	dao.MustCreateProposal(cross(cur), dao.NewProposalRequest("Second <b>proposal</b>", "Text only.", nil))
	dao.MustCreateProposal(cross(cur), dao.NewProposalRequest("Add two validators",
		"Grow the set.\n\n## Validator Updates\n- "+alice.String()+": add (power 4)\n- g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5: remove\n- not-an-address: add (power 9)\n", nil))

	page := gallery.Render("examples/govdao")
	println(strings.Contains(page, "Latest proposal"), strings.Contains(page, "MustVoteOnProposalSimple"))
	println(strings.Contains(page, "#0 Fund the docs sprint"), strings.Contains(page, "Pay two writers for a month"))
	println(strings.Contains(page, "<b>"), strings.Contains(page, "Details follow"))
	println(strings.Contains(page, "Proposed validator changes: 1 added or set, 1 removed"), strings.Contains(page, "`power 4`"), strings.Contains(page, "not-an-address"))
	println(strings.Contains(page, "/r/gov/dao:2/votes"))
	println(strings.Count(page, "Fund the docs sprint"))
}

// Output:
// true
// true false
// true true
// false false
// true true false
// true
// 1
