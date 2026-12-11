package tipjar

import (
	"strings"
	"testing"
)

func TestRender(t *testing.T) {
	for _, p := range []string{"", "?page=2", "send", "send?gnot=5&msg=hi", "nope"} {
		if len(Render(p)) < 50 {
			t.Errorf("%q too short", p)
		}
	}
}

func TestReview(t *testing.T) {
	if !strings.Contains(Render("send?gnot=5&msg=hi"), "send=5000000ugnot") {
		t.Error("a valid tip gets a sign button that sends 5 GNOT")
	}
	if !strings.Contains(Render("send?gnot=5&msg="+strings.Repeat("a", 141)), "under 140") {
		t.Error("a long note is caught before signing")
	}
}
