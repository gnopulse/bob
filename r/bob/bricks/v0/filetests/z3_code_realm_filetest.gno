// PKGPATH: gno.land/r/test/main

package main

import (
	"gno.land/r/bob/bricks/v0"
)

// A realm cannot claim, so a loop cannot drain the faucet.
func main(cur realm) {
	bricks.Claim(cross(cur))
}

// Error:
// bricks: only a user can claim
