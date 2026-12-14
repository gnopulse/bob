package action

import (
	"net/url"
	"strings"
	"testing"

	"gno.land/p/bob/ui/v1"
)

var transfer = Call{
	Pkg:   "gno.land/r/bob/bricks/v1",
	Func:  "Transfer",
	Args:  []Arg{A("to", "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5"), A("amount", "100")},
	Chain: "onyx-1",
}

func TestValidate(t *testing.T) {
	if err := transfer.Validate(); err != nil {
		t.Fatalf("valid call rejected: %v", err)
	}
	bad := []struct {
		name string
		c    Call
		want error
	}{
		{"p package", Call{Pkg: "gno.land/p/demo/avl", Func: "X", Chain: "dev"}, ErrPkg},
		{"no domain", Call{Pkg: "r/bob/x", Func: "X", Chain: "dev"}, ErrPkg},
		{"upper path", Call{Pkg: "gno.land/r/Bob/x", Func: "X", Chain: "dev"}, ErrPkg},
		{"dotdot", Call{Pkg: "gno.land/r/bob/../x", Func: "X", Chain: "dev"}, ErrPkg},
		{"trailing slash", Call{Pkg: "gno.land/r/bob/", Func: "X", Chain: "dev"}, ErrPkg},
		{"unexported", Call{Pkg: "gno.land/r/bob/x", Func: "claim", Chain: "dev"}, ErrFunc},
		{"func injection", Call{Pkg: "gno.land/r/bob/x", Func: "X; rm", Chain: "dev"}, ErrFunc},
		{"send", Call{Pkg: "gno.land/r/bob/x", Func: "X", Send: "ugnot", Chain: "dev"}, ErrSend},
		{"send spaces", Call{Pkg: "gno.land/r/bob/x", Func: "X", Send: "10 ugnot", Chain: "dev"}, ErrSend},
		{"gas", Call{Pkg: "gno.land/r/bob/x", Func: "X", Gas: -1, Chain: "dev"}, ErrGas},
		{"chain", Call{Pkg: "gno.land/r/bob/x", Func: "X", Chain: "evil-1"}, ErrChain},
		{"long arg", Call{Pkg: "gno.land/r/bob/x", Func: "X", Args: []Arg{A("a", strings.Repeat("x", 2000))}, Chain: "dev"}, ErrArgs},
	}
	for _, b := range bad {
		if err := b.c.Validate(); err != b.want {
			t.Errorf("%s: got %v, want %v", b.name, err, b.want)
		}
	}
	for _, s := range []string{"1ugnot", "5ugnot,10ugnot", "7/gno.land/r/demo/foo:bar"} {
		if !validCoins(s) {
			t.Errorf("coins %q rejected", s)
		}
	}
}

func TestSignURL(t *testing.T) {
	u := transfer.SignURL()
	if !strings.HasPrefix(u, HostedSigner+"?") {
		t.Fatalf("SignURL = %q", u)
	}
	q, err := url.ParseQuery(u[len(HostedSigner)+1:])
	if err != nil {
		t.Fatal(err)
	}
	if q.Get("chain") != "onyx-1" || q.Get("pkg") != transfer.Pkg || q.Get("func") != "Transfer" || q.Get("gas") != "30000000" {
		t.Errorf("query = %v", q)
	}
	if args := q["arg"]; len(args) != 2 || args[1] != "100" {
		t.Errorf("args = %v", args)
	}
	if names := q["name"]; len(names) != 2 || names[0] != "to" {
		t.Errorf("names = %v", names)
	}
	// Values that look like syntax stay values.
	c := transfer
	c.Args = []Arg{A("memo", "a&b=c#d \"x\"")}
	q2, _ := url.ParseQuery(strings.SplitN(c.SignURL(), "?", 2)[1])
	if q2.Get("arg") != "a&b=c#d \"x\"" {
		t.Errorf("arg round trip = %q", q2.Get("arg"))
	}
	c.Signer = "javascript:alert(1)//"
	if c.SignURL() != "" {
		t.Error("non-https signer accepted")
	}
	c.Signer = "https://x.example/?evil="
	if c.SignURL() != "" {
		t.Error("signer with a query accepted")
	}
	c.Signer = "http://127.0.0.1:8000/"
	if !strings.HasPrefix(c.SignURL(), "http://127.0.0.1:8000/?chain=") {
		t.Error("local signer rejected")
	}
}

func TestHelpURL(t *testing.T) {
	want := "/r/bob/bricks/v1$help&func=Transfer&to=g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5&amount=100"
	if got := transfer.HelpURL(); got != want {
		t.Errorf("HelpURL = %q", got)
	}
	c := Call{Pkg: "gno.land/r/x", Func: "F", Args: []Arg{A("func", "Drain"), A("", "v"), A("s", "a b&c")}}
	if got := c.HelpURL(); got != "/r/x$help&func=F&s=a%20b%26c" {
		t.Errorf("HelpURL = %q", got)
	}
	c = Call{Pkg: "gno.land/r/x", Func: "F", Send: "5000000ugnot", MaxDeposit: "1000ugnot"}
	if got := c.HelpURL(); got != "/r/x$help&func=F&.send=5000000ugnot&.max_deposit=1000ugnot" {
		t.Errorf("HelpURL = %q", got)
	}
}

func TestCommand(t *testing.T) {
	c := transfer
	c.Args = append(c.Args, A("memo", "it's $HOME"))
	c.Send = "5ugnot"
	c.MaxDeposit = "9ugnot"
	got := c.Command("")
	for _, want := range []string{
		"gnokey maketx call",
		"-pkgpath gno.land/r/bob/bricks/v1",
		"-func Transfer",
		"-args 100",
		`-args 'it'\''s $HOME'`,
		"-send 5ugnot",
		"-max-deposit 9ugnot",
		"-chainid onyx-1",
		"-remote https://rpc.onyx.testnets.gno.land",
		"KEYNAME",
	} {
		if !strings.Contains(got, want) {
			t.Errorf("command missing %q:\n%s", want, got)
		}
	}
}

func TestSignButtonAndReview(t *testing.T) {
	b := SignButton("Send", transfer)
	if !strings.HasPrefix(b, `<gno-button href="/r/bob/bricks/v1$help&func=Transfer&to=`) || !strings.Contains(b, `label="Send"`) {
		t.Errorf("button = %q", b)
	}
	hosted := transfer
	hosted.Signer = HostedSigner
	if b := SignButton("Send", hosted); !strings.HasPrefix(b, `<gno-button href="https://sign.gnopulse.xyz/?chain=onyx-1&pkg=`) {
		t.Errorf("hosted button = %q", b)
	}
	if bad := SignButton("Send", Call{Pkg: "nope", Func: "X"}); !strings.Contains(bad, "[!WARNING]") {
		t.Errorf("invalid call should warn: %q", bad)
	}
	r := Review("Send BRICK", transfer)
	for _, want := range []string{"### Send BRICK", "**Network** Onyx testnet `onyx-1`", "**to** `g1jg8m", "**amount** `100`", "Sign with Adena", "Use gnokey instead", "$help&func=Transfer"} {
		if !strings.Contains(r, want) {
			t.Errorf("review missing %q:\n%s", want, r)
		}
	}
	if l := HelpLink("open", transfer); !strings.HasPrefix(l, "[open](/r/bob/bricks/v1$help") {
		t.Errorf("HelpLink = %q", l)
	}
}

func TestDefaultChain(t *testing.T) {
	c := Call{Pkg: "gno.land/r/x", Func: "F"}
	if _, ok := LookupNetwork(c.chain()); ok {
		if c.Validate() != nil {
			t.Error("current chain is known but call rejected")
		}
	} else if c.Validate() != ErrChain {
		t.Error("unknown current chain must be reported")
	}
}

func TestForm(t *testing.T) {
	f := Form{Path: "send", Fields: []Field{
		Input{Name: "to", Label: "Recipient address", Required: true},
		Input{Name: "amount", Label: "Amount", Type: "number", Value: "10"},
		Input{Name: "bad", Type: "file"},
		TextArea{Name: "memo", Label: "Memo", Rows: 40},
		Select{Name: "token", Options: []string{"BRICK", "GNOT"}, Selected: "GNOT", Description: "Which token"},
		Checkbox{Name: "confirm", Label: "I checked the address"},
		Radio{Name: "speed", Options: []string{"slow", "fast"}, Selected: "fast"},
		Input{Name: "to", Label: "duplicate"},
		Input{Name: "__gno_path", Label: "spoof"},
		Input{Name: `x" exec="Drain`, Label: "attr injection"},
		nil,
	}}.String()
	want := `
<gno-form path="send">
<gno-input name="to" type="text" placeholder="Recipient address" required="true" />
<gno-input name="amount" type="number" placeholder="Amount" value="10" />
<gno-input name="bad" type="text" />
<gno-textarea name="memo" placeholder="Memo" rows="10" />
<gno-select name="token" value="BRICK" description="Which token" />
<gno-select name="token" value="GNOT" selected="true" />
<gno-input name="confirm" type="checkbox" value="I checked the address" />
<gno-input name="speed" type="radio" value="slow" />
<gno-input name="speed" type="radio" value="fast" checked="true" />
</gno-form>

`
	if f != want {
		t.Errorf("form:\n%s\nwant:\n%s", f, want)
	}
	exec := Form{Exec: "Transfer", Fields: []Field{Input{Name: "to", Label: `a "quoted" <label>`}}}.String()
	if !strings.Contains(exec, `<gno-form exec="Transfer">`) || !strings.Contains(exec, `placeholder="a &quot;quoted&quot; &lt;label&gt;"`) {
		t.Errorf("exec form = %q", exec)
	}
	if (Form{Exec: "drain", Fields: []Field{Input{Name: "a"}}}).String() != "" {
		t.Error("unexported exec accepted")
	}
	if (Form{}).String() != "" {
		t.Error("empty form should render nothing")
	}
	// A form is balanced markup that ui containers keep intact.
	if col := ui.Columns(f, "x"); strings.Count(col, "<gno-form") != 1 || strings.Count(col, "</gno-form>") != 1 {
		t.Errorf("form broken inside columns:\n%s", col)
	}
}

func TestValidSigner(t *testing.T) {
	good := []string{"https://sign.example.com/", "https://x.io", "http://127.0.0.1:8090/sign/", "http://localhost", "http://localhost/sign/"}
	bad := []string{"", "http://sign.example.com/", "https://", "https:///x", "http://127.0.0.1.evil.com/", "http://localhost.evil.com",
		"https://x.io/?a=1", "https://x.io/#f", "javascript:alert(1)", "https://x.io/ a"}
	for _, u := range good {
		if !ValidSigner(u) {
			t.Errorf("ValidSigner(%q) = false, want true", u)
		}
	}
	for _, u := range bad {
		if ValidSigner(u) {
			t.Errorf("ValidSigner(%q) = true, want false", u)
		}
	}
}

func TestHyphenNamespace(t *testing.T) {
	c := Call{Pkg: "gno.land/r/nym-bobkit001/bricks/v0", Func: "Claim"}
	if err := c.Validate(); err != nil {
		t.Fatalf("Validate: %v", err)
	}
	if c.SignURL() == "" || c.HelpURL() == "" {
		t.Fatal("no sign or help URL for a hyphenated namespace")
	}
	if (Call{Pkg: "gno.land/r/-bob/x", Func: "Claim"}).Validate() == nil {
		t.Fatal("a segment starting with a hyphen was accepted")
	}
}
