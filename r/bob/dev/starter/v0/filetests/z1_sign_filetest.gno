// PKGPATH: gno.land/r/test/main
package main

import (
	"strings"
	"testing"

	"gno.land/r/bob/dev/starter/v0"
)

func main(cur realm) {
	testing.SetRealm(testing.NewUserRealm(address("g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5")))
	starter.Sign(cross(cur), "  hello from a test  ")
	page := starter.Render("")
	println(strings.Contains(page, "hello from a test"), strings.Contains(page, "No notes yet"))
}

// Output:
// true false
