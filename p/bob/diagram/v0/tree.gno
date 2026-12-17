package diagram

import (
	"gno.land/p/bob/svg/v0"
	"gno.land/p/bob/ui/v1"
)

// TreeNode is one node of a Tree and the nodes under it.
type TreeNode struct {
	Label    string
	Href     string // optional; listed as a link under the tree
	Color    string // "#RRGGBB"; default from the palette, by depth
	Children []TreeNode
}

// placed is a tree node with its position.
type placed struct {
	label, href, color string
	parent             int
	depth              int
	x, w               float64
}

const maxTreeDepth = 8

// Tree draws a hierarchy from the top down: each parent centered over its
// children, each depth in its own color.
func Tree(title string, root TreeNode, o Options) string {
	var ps []placed
	next := 0.0 // where the next leaf goes, across
	tooBig := false
	var walk func(n TreeNode, parent, depth int) int
	walk = func(n TreeNode, parent, depth int) int {
		if len(ps) >= MaxTreeSize || depth >= maxTreeDepth {
			tooBig = true
			return -1
		}
		label := clean(n.Label)
		w := clampF(svg.TextWidth(label, fontSize)+2*padX, minNodeW, maxNodeW)
		i := len(ps)
		ps = append(ps, placed{label: label, href: n.Href, color: pick(n.Color, svg.Color(depth)), parent: parent, depth: depth, w: w})
		first, last := -1, -1
		for _, c := range n.Children {
			j := walk(c, i, depth+1)
			if j < 0 {
				continue
			}
			if first < 0 {
				first = j
			}
			last = j
		}
		if first < 0 {
			ps[i].x = next + w/2
			next += w + orderGap
		} else {
			ps[i].x = (ps[first].x + ps[last].x) / 2
			// A parent wider than its children pushes what follows.
			if right := ps[i].x + w/2 + orderGap; right > next {
				next = right
			}
		}
		return i
	}
	walk(root, -1, 0)
	if tooBig {
		return errorBlock("a tree has at most " + itoa(MaxTreeSize) + " nodes and " + itoa(maxTreeDepth) + " levels")
	}
	// Shift so the leftmost box starts at 0.
	minX, maxX, depth := 0.0, 0.0, 0
	for i, p := range ps {
		if i == 0 || p.x-p.w/2 < minX {
			minX = p.x - p.w/2
		}
		if p.x+p.w/2 > maxX {
			maxX = p.x + p.w/2
		}
		if p.depth > depth {
			depth = p.depth
		}
	}
	titleH := 0.0
	if title != "" {
		titleH = 26
	}
	w := maxX - minX + 2*margin
	h := float64(depth+1)*nodeH + float64(depth)*layerGap + 2*margin + titleH
	d := svg.New(w, h)
	d.Title(title)
	if title != "" {
		d.Text(margin, margin+4, clean(title), 14, svg.Start, edgeColor, 600)
	}
	ox, oy := margin-minX, margin+titleH
	top := func(p placed) float64 { return float64(p.depth) * (nodeH + layerGap) }
	for _, p := range ps {
		if p.parent < 0 {
			continue
		}
		q := ps[p.parent]
		x0, y0 := q.x, top(q)+nodeH
		x1, y1 := p.x, top(p)
		mid := (y0 + y1) / 2
		d.Path(newPath(Down, ox, oy).M(x0, y0).C(x0, mid, x1, mid, x1, y1-arrowLen).String(), "none", "stroke", edgeColor, "stroke-width", "1.5")
		arrow(d, Down, ox, oy, x1, y1, 0, 1)
	}
	var links, text, alt []string
	for _, p := range ps {
		d.Rect(p.x-p.w/2+ox, top(p)+oy, p.w, nodeH, 6, p.color)
		d.Text(p.x+ox, top(p)+nodeH/2+4.5+oy, svg.Truncate(p.label, fontSize, p.w-2*padX+1), fontSize, svg.Middle, labelColor, 600)
		if p.href != "" {
			links = append(links, ui.Link(p.label, p.href))
		}
		line := p.label
		if p.parent >= 0 {
			line = ps[p.parent].label + " → " + p.label
		}
		if p.parent >= 0 {
			text = append(text, ui.Text(line))
			alt = append(alt, line)
		}
	}
	if len(ps) == 1 {
		text = append(text, ui.Text(ps[0].label))
		alt = append(alt, ps[0].label)
	}
	head := "Tree"
	if title != "" {
		head += ", " + clean(title)
	}
	return finish(d.Image(altJoin(head, alt)), links, text, o)
}
