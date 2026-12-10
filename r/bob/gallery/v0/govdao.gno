package gallery

import (
	"strconv"
	"strings"

	"gno.land/p/bob/action/v0"
	"gno.land/p/bob/chart/v0"
	"gno.land/p/bob/ui/v0"
	pvals "gno.land/p/sys/validators/v0"
	"gno.land/r/gov/dao"
	valset "gno.land/r/sys/validators/v0"
)

// The GovDAO example reads the real GovDAO and validator set of the chain
// this realm runs on. Nothing on it is made up. GovDAO keeps vote tallies
// and results inside its implementation, out of reach of another realm's
// Render, so those link to GovDAO's own page.

const govPerPage = 5

// proposalCount finds how many proposals exist. IDs start at 0 with no
// gaps, so it doubles until a lookup fails, then halves back.
func proposalCount() int {
	exists := func(id int) bool {
		_, err := dao.GetProposal(dao.ProposalID(id))
		return err == nil
	}
	if !exists(0) {
		return 0
	}
	hi := 1
	for exists(hi) {
		hi *= 2
		if hi > 1<<20 {
			return hi
		}
	}
	lo := hi / 2 // exists(lo), !exists(hi)
	for hi-lo > 1 {
		mid := (lo + hi) / 2
		if exists(mid) {
			lo = mid
		} else {
			hi = mid
		}
	}
	return lo + 1
}

// proposalKind names what a proposal does, from the realm that built its
// executor.
func proposalKind(realm string) (string, ui.Kind) {
	switch {
	case strings.HasPrefix(realm, "gno.land/r/sys/validators"):
		return "Validators", ui.Warning
	case strings.Contains(realm, "memberstore"):
		return "Members", ui.Info
	case strings.Contains(realm, "treasury"):
		return "Treasury", ui.Caution
	case strings.HasPrefix(realm, "gno.land/r/gov/dao"):
		return "GovDAO", ui.Info
	case realm == "":
		return "Text only", ui.Note
	}
	return "Other", ui.Note
}

func govVote(id int, option string) action.Call {
	return action.Call{Pkg: "gno.land/r/gov/dao", Func: "MustVoteOnProposalSimple", Args: []action.Arg{action.A("pid", strconv.Itoa(id)), action.A("option", option)}, Signer: signer}
}

func govPageURL(id int) string { return "/r/gov/dao:" + strconv.Itoa(id) }

func govdaoExample(req ui.Request) string {
	n := proposalCount()
	set := valset.GetValidators()
	var power uint64
	for _, v := range set {
		power += v.VotingPower
	}

	out := ui.Page(
		ui.Title("GovDAO, live", "The real GovDAO and validator set of this chain, read by this realm's Render as you load the page. Nothing here is made up."),
		ui.FoldedAlert(ui.Note, "What a realm can and cannot read", "Proposal titles, authors and descriptions are public reads. Vote tallies and results are kept inside GovDAO's implementation, so each proposal links to "+ui.Link("GovDAO's own page", "/r/gov/dao")+" for its vote."),
		ui.Stats(
			ui.Stat{Label: "Proposals", Icon: "document", Value: ui.Number(int64(n)), Note: "since genesis"},
			ui.Stat{Label: "Validators", Icon: "shield", Value: ui.Number(int64(len(set)))},
			ui.Stat{Label: "Voting power", Icon: "chart-bar", Value: ui.Number(int64(power)), Note: "in total"},
		),
	)
	if n == 0 {
		out += ui.Empty("document", "No GovDAO proposals on this chain yet", "On a local chain GovDAO starts empty. On onyx-1 or gnoland-1 this page lists the real proposals.", ui.Button("Open GovDAO", "/r/gov/dao", ui.Outline))
	} else {
		out += govProposals(req, n)
	}
	return out + govValidators(set, power)
}

func govProposals(req ui.Request, n int) string {
	pages := (n + govPerPage - 1) / govPerPage
	page := req.Int("page", 1, 1, pages)
	top := n - 1 - (page-1)*govPerPage // newest first

	var b strings.Builder
	if page == 1 {
		id := n - 1
		p := dao.MustGetProposal(dao.ProposalID(id))
		kind, k := proposalKind(p.ExecutorCreationRealm())
		b.WriteString(ui.Section("Latest proposal", ui.Proposal{
			ID:     strconv.Itoa(id),
			Title:  p.Title(),
			Status: kind,
			Kind:   k,
			By:     ui.ShortAddress(p.Author().String()),
			Text:   firstParagraph(p.Description(), 400),
			Actions: []string{ui.Buttons(
				action.SignButton("Vote yes", govVote(id, "YES"), ui.Variant(ui.Success)),
				action.SignButton("Vote no", govVote(id, "NO"), ui.Variant(ui.Caution)),
				action.SignButton("Abstain", govVote(id, "ABSTAIN"), ui.Outline),
				ui.Button("See the vote", govPageURL(id), ui.Outline),
			)},
		}.String(), ui.Paragraph("Only GovDAO members can vote; for anyone else the transaction fails, and gnoweb's page shows the result.")))
		top--
	}

	var recs []ui.Record
	for id := top; id >= 0 && id > top-govPerPage; id-- {
		p, err := dao.GetProposal(dao.ProposalID(id))
		if err != nil {
			continue
		}
		kind, k := proposalKind(p.ExecutorCreationRealm())
		recs = append(recs, ui.Record{
			Summary: "#" + strconv.Itoa(id) + " " + p.Title(),
			When:    kind,
			Kind:    k,
			Fields:  []string{"Author", ui.User(p.Author().String(), ""), "Built by", ui.Code(p.ExecutorCreationRealm())},
			Links:   ui.Paragraph(firstParagraph(p.Description(), 600)) + ui.Link("Votes and result on GovDAO", govPageURL(id)),
		})
	}
	b.WriteString(ui.Section("Proposals",
		ui.Records(recs...),
		ui.Pager(page, pages, func(p int) string { return req.Path("examples/govdao", "page", strconv.Itoa(p)) }),
	))
	return b.String()
}

func govValidators(set []pvals.Validator, power uint64) string {
	if len(set) == 0 {
		return ui.Section("Validator set", ui.Paragraph("This chain reports no validators to realms."))
	}
	// Largest first, so the chart and table read top down.
	sorted := append([]pvals.Validator(nil), set...)
	for i := 1; i < len(sorted); i++ {
		for j := i; j > 0 && sorted[j].VotingPower > sorted[j-1].VotingPower; j-- {
			sorted[j], sorted[j-1] = sorted[j-1], sorted[j]
		}
	}
	var pts []chart.Point
	var rows [][]string
	for i, v := range sorted {
		addr := v.Address.String()
		pts = append(pts, chart.Point{Label: ui.ShortAddress(addr), Value: float64(v.VotingPower)})
		if i < 25 {
			rows = append(rows, []string{strconv.Itoa(i + 1), ui.User(addr, ""), ui.Number(int64(v.VotingPower)), ui.Percent(float64(v.VotingPower)/float64(power), 1)})
		}
	}
	table := ui.Table{Columns: []ui.Column{{Title: "#"}, {Title: "Validator"}, {Title: "Power", Align: ui.Right}, {Title: "Share", Align: ui.Right}}, Rows: rows}.String()
	if len(sorted) > 25 {
		table += ui.Paragraph("Showing the 25 largest of " + strconv.Itoa(len(sorted)) + ".")
	}
	return ui.Section("Validator set",
		ui.Paragraph("Who signs blocks now, and how much each one's vote weighs. GovDAO proposals marked Validators change this set."),
		chart.Segments("Voting power", pts, chart.Options{}),
		table,
	)
}

// firstParagraph is the start of a proposal description, as plain text.
func firstParagraph(s string, max int) string {
	s = strings.TrimSpace(s)
	if i := strings.Index(s, "\n\n"); i > 0 {
		s = s[:i]
	}
	s = strings.ReplaceAll(s, "\n", " ")
	if len(s) > max {
		s = s[:max] + "…"
	}
	return s
}
