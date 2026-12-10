package starter

import (
	"strings"
	"testing"
)

func TestPages(t *testing.T) {
	for _, r := range []string{"", "?q=hi&page=1", "sign", "sign?text=", "sign?text=hello", "nope"} {
		if len(Render(r)) < 100 {
			t.Errorf("%q renders too little", r)
		}
	}
	if !strings.Contains(Render(""), "No notes yet") {
		t.Error("empty guestbook shows its empty state")
	}
	if !strings.Contains(Render("sign?text="), "write something first") {
		t.Error("an empty note is caught before signing")
	}
	if !strings.Contains(Render("sign?text="+strings.Repeat("a", 141)), "under 140") {
		t.Error("a long note is caught before signing")
	}
	if !strings.Contains(Render("sign?text=hello"), "func=Sign") {
		t.Error("a valid note gets a sign button")
	}
}
