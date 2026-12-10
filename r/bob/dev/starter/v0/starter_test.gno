package starter

import (
	"strings"
	"testing"
	"time"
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

func TestPerDayCalendar(t *testing.T) {
	saved := notes
	defer func() { notes = saved }()
	midnight := (time.Now().Unix() / 86400) * 86400
	notes = []note{{at: midnight - 1}, {at: midnight}}
	pts := perDay(7)
	if pts[5].Value != 1 || pts[6].Value != 1 {
		t.Errorf("a note just before midnight UTC counts for yesterday: got %v, %v", pts[5].Value, pts[6].Value)
	}
}
