// PKGPATH: gno.land/r/test/main

package main

import (
	"gno.land/r/bob/bricks/v1"
	"gno.land/r/nt/grc20reg/v0"
)

// The mainnet build registers BRICK in grc20reg at deploy.
func main() {
	tok := grc20reg.Get("gno.land/r/bob/bricks/v1.BRICK")
	println(tok != nil, tok.GetSymbol(), bricks.TotalSupply())
}

// Output:
// true BRICK 0
