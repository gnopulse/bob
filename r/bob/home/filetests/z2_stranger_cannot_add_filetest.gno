// PKGPATH: gno.land/r/test/main

package main

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/bob/home"
)

func main(cur realm) {
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("mallory")))
	home.AddLink(cross(cur), "Free tokens", "/r/mallory/drain", "")
}

// Error:
// home: only the owner can change the list
