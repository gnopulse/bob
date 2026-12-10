package ui

import (
	"strings"
	"testing"
)

func TestRecords(t *testing.T) {
	out := Records(
		Record{Summary: "alice claimed 100 BRICK", Kind: Success, When: "2h ago", Fields: []string{"Amount", "100", "Block", "12"}},
		Record{Summary: "plain line", Kind: Info},
		Record{Summary: ""},
		Record{Summary: "x\" onload=\"y", Fields: []string{"a", "b"}},
	)
	has(t, "fold", out, `<gno-details summary="✓ alice claimed 100 BRICK · 2h ago">`)
	has(t, "fields", out, "- **Amount** 100")
	has(t, "plain", out, `<gno-icon name="info-circle" label="info" /> plain line`)
	hasNot(t, "attr escape", out, `onload="y`)
	if strings.Count(out, "<gno-details") != strings.Count(out, "</gno-details>") {
		t.Error("unbalanced details")
	}
	eq(t, "empty", Records(), "")
}

func TestProfile(t *testing.T) {
	p := Profile{Addr: "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5", Name: "alice", Role: "Founder", Facts: []string{"Votes", "180"}, Bio: "**hi**", Actions: []string{Button("Delegate", "/r/x")}}.String()
	has(t, "name", p, "**alice**")
	has(t, "role", p, "*Founder*")
	has(t, "short addr", p, "`g1jg8m…sqf5`")
	has(t, "bio escaped", p, `\*\*hi\*\*`)
	has(t, "button", p, `<gno-button href="/r/x"`)
	anon := Profile{Addr: "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5"}.String()
	has(t, "anon", anon, "**g1jg8m…sqf5**")
}

func TestChanges(t *testing.T) {
	out := Changes(
		Change{Field: "Fee", Before: "0.3%", After: "0.25%"},
		Change{Field: "Admin", Before: "", After: "g1abc"},
		Change{Field: "Pause", Before: "on", After: ""},
		Change{Field: "Name", Before: "x", After: "x"},
		Change{Field: "", Before: "a", After: "b"},
	)
	has(t, "summary", out, `1 changed, 1 added, 1 removed\.`)
	has(t, "row", out, "**Fee**")
	has(t, "changed", out, "**Fee**: `0.3%` → `0.25%`")
	has(t, "added", out, "**Admin**: `g1abc` *\\(new\\)*")
	has(t, "removed", out, "~~`on`~~ *\\(removed\\)*")
	has(t, "same", out, "**Name**: `x` *\\(unchanged\\)*")
	hasNot(t, "skipped", out, "`a`")
	eq(t, "nothing", Changes(), "")
}

func TestProposal(t *testing.T) {
	p := Proposal{ID: "12", Title: "Orchard", Status: "Voting", Kind: Info, Ends: "in 2 days", Yes: 41, No: 12, Abstain: 5, Quorum: 60,
		Actions: []string{Button("Vote yes", "/r/x")}, Details: Changes(Change{Field: "Budget", Before: "0", After: "2500"})}.String()
	has(t, "title", p, `### \#12 Orchard`)
	has(t, "vote", p, "Yes 41, no 12, abstain 5; quorum not met: 2 more needed")
	has(t, "fold", p, `<gno-details summary="What it changes">`)
	has(t, "button", p, "Vote yes")
	met := VoteBar(50, 5, 5, 60)
	has(t, "met", met, "quorum met")
}

func TestBoard(t *testing.T) {
	b := Board(
		Lane{Title: "Open", Cards: []Card{{Title: "Fix docs", Href: "/r/x"}}},
		Lane{Title: "Done"},
	)
	has(t, "lane", b, `#### Open \(1\)`)
	has(t, "empty lane", b, "*Nothing here*")
	if strings.Count(b, "<gno-columns-sep>") != 1 {
		t.Error("two lanes, one separator")
	}
	five := Board(Lane{Title: "a"}, Lane{Title: "b"}, Lane{Title: "c"}, Lane{Title: "d"}, Lane{Title: "e"})
	hasNot(t, "max four", five, "#### e")
}

func TestPermissions(t *testing.T) {
	out := Permissions(
		Permission{Who: "owner", Can: "Change the signer", Limit: "now " + Code("https://x"), Kind: Warning},
		Permission{Can: "Claim", Limit: "once an hour", Kind: Success},
		Permission{Who: "bob", Can: "Move your BRICK", Limit: "50 BRICK left", Action: Link("Revoke", "/r/x")},
		Permission{Who: "skipped"},
	)
	has(t, "owner", out, "**owner**: Change the signer, now `https://x`")
	has(t, "anyone", out, "***Anyone***: Claim, once an hour")
	has(t, "action", out, "50 BRICK left · [Revoke](/r/x)")
	hasNot(t, "skip", out, "skipped")
	if strings.Count(out, "\n- ") != 2 || !strings.HasPrefix(out, "- ") {
		t.Error("three list items")
	}
	eq(t, "empty", Permissions(), "")
}
