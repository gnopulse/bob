package bricks

import (
	"chain"
	"strings"
	"testing"

	"gno.land/p/nt/ownable/v0"
	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/p/nt/urequire/v0"
)

// User calls (Claim, Transfer, SetSigner) are tested in filetests/, where
// the caller is a user. These tests cover the realm's own bookkeeping.

var (
	alice = testutils.TestAddress("alice")
	bobby = testutils.TestAddress("bobby")
	carol = testutils.TestAddress("carol")
)

func mint(addr address, amount int64) {
	checkErr(ledger.Mint(addr, amount))
	reindex(addr)
}

func TestReindexOrdersByBalance(t *testing.T) {
	mint(alice, 50*unit)
	mint(bobby, 200*unit)
	mint(carol, 120*unit)
	var order []string
	byBalance.Iterate("", "", func(_ string, v any) bool {
		order = append(order, v.(address).String())
		return false
	})
	urequire.Equal(t, 3, len(order))
	uassert.Equal(t, bobby.String(), order[0])
	uassert.Equal(t, carol.String(), order[1])
	uassert.Equal(t, alice.String(), order[2])
	uassert.Equal(t, 1, rankOf(holderKeys.Get(bobby.String()).(string)))
	uassert.Equal(t, 3, rankOf(holderKeys.Get(alice.String()).(string)))

	// A balance change moves the holder; an empty account leaves.
	checkErr(ledger.Burn(bobby, 200*unit))
	reindex(bobby)
	uassert.Equal(t, 2, Holders())
	uassert.Equal(t, 1, rankOf(holderKeys.Get(carol.String()).(string)))
	mint(bobby, 10*unit)
}

func TestActivityIsCapped(t *testing.T) {
	for i := 0; i < maxActivity+5; i++ {
		record("transfer", alice, bobby, int64(i+1), int64(i))
	}
	uassert.Equal(t, maxActivity, activity.Size())
	evs := latest(0, 3, nil)
	urequire.Equal(t, 3, len(evs))
	uassert.Equal(t, eventSeq, evs[0].ID)
	uassert.Equal(t, eventSeq-2, evs[2].ID)
	page2 := latest(3, 3, nil)
	uassert.Equal(t, eventSeq-3, page2[0].ID)
	none := latest(0, 5, func(e Event) bool { return e.To == carol })
	uassert.Equal(t, 0, len(none))
}

func TestDaysAreCapped(t *testing.T) {
	for d := int64(0); d < historyDays+10; d++ {
		updateDay(d*86400, func(x *Day) { x.Claims += 2 })
	}
	uassert.Equal(t, historyDays, daily.Size())
	uassert.Equal(t, 2, dayOf((historyDays+9)*86400).Claims)
	uassert.Equal(t, 0, dayOf(0).Claims, "oldest day was dropped")
}

func TestBalanceKey(t *testing.T) {
	big := balanceKey(5_000*unit, alice)
	small := balanceKey(3*unit, alice)
	uassert.True(t, big < small, "larger balances sort first")
	uassert.Equal(t, 19+1+len(alice.String()), len(big))
}

func TestWaitText(t *testing.T) {
	uassert.Equal(t, "1h 0m", waitText(3600))
	uassert.Equal(t, "59m", waitText(3500))
	uassert.Equal(t, "1m", waitText(5))
}

func TestParseAmount(t *testing.T) {
	cases := []struct {
		in   string
		want int64
		bad  bool
	}{
		{"12.5", 12_500_000, false},
		{"1", unit, false},
		{".5", 500_000, false},
		{"0.000001", 1, false},
		{"0.0000001", 0, true},
		{"0", 0, true},
		{"-3", 0, true},
		{"+3", 0, true},
		{"abc", 0, true},
		{"", 0, true},
		{"99999999999999999", 0, true},
	}
	for _, c := range cases {
		got, err := parseAmount(c.in)
		if (err != "") != c.bad || got != c.want {
			t.Errorf("parseAmount(%q) = %d, %q", c.in, got, err)
		}
	}
}

func TestRender(t *testing.T) {
	home := Render("")
	for _, want := range []string{
		"# BRICK",
		`<gno-button href="https://sign.gnopulse.xyz/?chain=`,
		"func=Claim",
		"gas=50000000",
		"Claims and transfers",
		"data:image/svg+xml;base64,",
		"Top holders",
	} {
		if !strings.Contains(home, want) {
			t.Errorf("home missing %q", want)
		}
	}

	holders := Render("holders?sort=address&order=asc")
	uassert.True(t, strings.Contains(holders, "# Holders"))
	uassert.True(t, strings.Contains(holders, ":holders?order=desc&sort=address"), "address header flips the order")
	uassert.True(t, strings.Contains(Render("holders?page=999"), "# Holders"), "out of range page is clamped")

	uassert.True(t, strings.Contains(Render("send"), `<gno-form path="send">`))
	review := Render("send?to=" + carol.String() + "&amount=2.5")
	for _, want := range []string{"Review the transfer", "func=Transfer", "arg=2500000", "**amount** `2500000`"} {
		if !strings.Contains(review, want) {
			t.Errorf("review missing %q", want)
		}
	}
	bad := Render("send?to=nope&amount=-1")
	uassert.True(t, strings.Contains(bad, "not a valid gno address"))
	uassert.True(t, strings.Contains(bad, "positive number"))
	uassert.False(t, strings.Contains(bad, "func=Transfer"), "no sign button for a bad form")

	acct := Render("account?addr=" + carol.String())
	uassert.True(t, strings.Contains(acct, "Rank"))
	uassert.True(t, strings.Contains(acct, "Can claim now"))
	uassert.True(t, strings.Contains(Render("account?addr=zzz"), "Not an address"))

	uassert.True(t, strings.Contains(Render("activity?page=2"), "# Activity"))
	uassert.True(t, strings.Contains(Render("plain"), "Total supply:"))
	uassert.True(t, strings.Contains(Render("nope"), "Page not found"))

	// Hostile input is shown as text, never as markup.
	evil := Render("send?to=%3Cgno-button+href%3D%22x%22+%2F%3E&amount=1")
	uassert.False(t, strings.Contains(evil, `<gno-button href="x"`))
	evil2 := Render("nope%3Cgno-button+href%3D%22x%22+%2F%3E")
	uassert.False(t, strings.Contains(evil2, `<gno-button href="x"`))
}

// In tests there is no deployer, so the owner is set by hand to the
// address an in-package call comes from: the realm's own.
func TestSetSigner(cur realm, t *testing.T) {
	saved := owner
	defer func() { owner = saved }()
	owner = ownable.NewWithAddress(chain.PackageAddress(pkgPath))

	SetSigner(cross(cur), "https://sign.example/")
	uassert.True(t, strings.Contains(Render(""), "https://sign.example/?chain="))
	uassert.AbortsWithMessage(t, cur, "bricks: signer must be an https URL without a query", func() { SetSigner(cross(cur), "javascript:alert(1)") })
	SetSigner(cross(cur), "")
	uassert.True(t, strings.Contains(Render(""), "https://sign.gnopulse.xyz/?chain="))
}

func TestApprovePage(t *testing.T) {
	blank := Render("approve")
	if !strings.Contains(blank, "Only approve addresses you trust") {
		t.Error("blank approve page warns")
	}
	if !strings.Contains(Render("approve?spender=nope&amount=1"), "not a valid gno address") {
		t.Error("bad spender caught")
	}
	ok := Render("approve?spender=g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5&amount=12.5")
	if !strings.Contains(ok, `12\.5 BRICK`) || !strings.Contains(ok, "func=Approve") {
		t.Error("valid approval gets a review")
	}
	if !strings.Contains(Render("approve?spender=g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5&amount=0"), "revoking") {
		t.Error("zero revokes")
	}
	if !strings.Contains(Render(""), "Who can do what") {
		t.Error("home lists the realm's powers")
	}
}
