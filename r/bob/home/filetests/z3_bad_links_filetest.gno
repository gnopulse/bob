// PKGPATH: gno.land/r/test/main

package main

import (
	"testing"

	"gno.land/r/bob/home"
)

func main(cur realm) {
	testing.SetRealm(testing.NewUserRealm(address("g1x4z24q2v95kct7yf7ez8g5kkysl58tnkez2gc9")))
	home.AddLink(cross(cur), "Elsewhere", "https://example.com", "")
}

// Error:
// home: href must be a path on this site, starting with /r/ or /p/
