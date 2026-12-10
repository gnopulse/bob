package ui

import (
	"strings"
	"testing"

	"gno.land/p/nt/uassert/v0"
)

func TestLeaderboard(t *testing.T) {
	out := Leaderboard(
		Entry{Addr: "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5", Name: "alice", Value: "1,200", Score: 1200},
		Entry{Name: "bob", Value: "600", Score: 600},
		Entry{Name: "**carol**", Value: "10", Score: 10},
		Entry{Name: "dave", Value: "0"},
	)
	uassert.True(t, strings.Contains(out, "Rank 1"), "rank 1")
	uassert.True(t, strings.Contains(out, "Rank 4"), "rank 4")
	uassert.True(t, strings.Contains(out, "50% of the leader"), "half bar")
	uassert.True(t, strings.Contains(out, `\*\*carol\*\*`), "names are escaped")
	uassert.Equal(t, 3, strings.Count(out, "of the leader"), "no bar without a score")
	uassert.True(t, strings.Contains(LeaderboardPage(11, 0, Entry{Name: "x"}), "Rank 11"), "start")
	uassert.True(t, strings.Contains(Leaderboard(), "Nobody on the board yet"), "empty")
	// A later page compares against the real leader when given one.
	p2 := LeaderboardPage(21, 1000, Entry{Name: "x", Value: "100", Score: 100})
	uassert.True(t, strings.Contains(p2, "10% of the leader"), "page two vs leader")
	p3 := LeaderboardPage(21, 0, Entry{Name: "x", Value: "100", Score: 100})
	uassert.True(t, strings.Contains(p3, "100% of the top score shown"), "page two without leader")
}

func TestTimeline(t *testing.T) {
	out := Timeline(
		Event{Title: "Proposal 4 passed", When: "Dec 8", Text: "Raise the claim to 100.", Kind: Success},
		Event{Title: "", When: "skipped"},
		Event{Title: "Node down", Kind: Caution, Icon: "bell"},
		Event{Title: "[x](javascript:1)", Kind: "bogus"},
	)
	uassert.True(t, strings.Contains(out, `<gno-icon name="check-circle" label="done" />`))
	uassert.True(t, strings.Contains(out, `<gno-icon name="bell" label="failed" />`))
	uassert.True(t, strings.Contains(out, `<gno-icon name="circle" label="event" />`))
	uassert.False(t, strings.Contains(out, "skipped"))
	uassert.False(t, strings.Contains(out, "](javascript"))
	uassert.Equal(t, "", Timeline())
}
