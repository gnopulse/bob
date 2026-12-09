// PKGPATH: gno.land/r/test/main

package main

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/bricks/v0"
)

func main(cur realm) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("mallory")))
	bricks.SetSigner(cross(cur), "https://evil.example/")
}

// Error:
// ownable: caller is not owner
