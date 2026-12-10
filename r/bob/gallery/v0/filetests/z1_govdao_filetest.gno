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

	page := gallery.Render("examples/govdao")
	println(strings.Contains(page, "Latest proposal"), strings.Contains(page, "func=MustVoteOnProposalSimple"))
	println(strings.Contains(page, "#0 Fund the docs sprint"), strings.Contains(page, "Pay two writers for a month"))
	println(strings.Contains(page, "<b>"), strings.Contains(page, "Details follow"))
}

// Output:
// true
// true true
// true true
// false false
