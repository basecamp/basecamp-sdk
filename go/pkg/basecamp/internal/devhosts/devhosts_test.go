package devhosts

import (
	"reflect"
	"testing"
)

func TestParseAcceptsBareHosts(t *testing.T) {
	s, err := Parse([]string{"3.Basecamp.10.0.1.1.nip.io", "192.168.1.5", "fe80::1", "dev_box.test"})
	if err != nil {
		t.Fatalf("Parse: %v", err)
	}
	want := []string{"192.168.1.5", "3.basecamp.10.0.1.1.nip.io", "dev_box.test", "fe80::1"}
	if got := s.Hosts(); !reflect.DeepEqual(got, want) {
		t.Errorf("Hosts() = %v, want %v", got, want)
	}
}

func TestParseRejectsMalformedEntries(t *testing.T) {
	for _, entry := range []string{
		"",
		"http://a.test",
		"a.test:3001",
		"a.test/path",
		"user@a.test",
		"*",
		"*.a.test",
		"a.test?x",
		"a.test#x",
		".a.test",
		"a.test.",
		"a..test",
		"[fe80::1]",
		"a test",
	} {
		if _, err := Parse([]string{"ok.test", entry}); err == nil {
			t.Errorf("Parse(%q) = nil error, want refusal", entry)
		}
	}
}

func TestContainsIsExactAndCaseInsensitive(t *testing.T) {
	s, err := Parse([]string{"a.test"})
	if err != nil {
		t.Fatal(err)
	}
	if !s.Contains("A.TEST") {
		t.Error("Contains is case-sensitive")
	}
	for _, host := range []string{"x.a.test", "a.test.evil", "b.test", ""} {
		if s.Contains(host) {
			t.Errorf("Contains(%q) = true, want false", host)
		}
	}
	var none *Set
	if none.Contains("a.test") || none.Hosts() != nil {
		t.Error("nil set is not empty")
	}
}

func TestUnion(t *testing.T) {
	a, _ := Parse([]string{"a.test"})
	b, _ := Parse([]string{"b.test"})
	if got := a.Union(b).Hosts(); !reflect.DeepEqual(got, []string{"a.test", "b.test"}) {
		t.Errorf("Union = %v", got)
	}
	if a.Union(nil) != a || (*Set)(nil).Union(b) != b {
		t.Error("Union with the empty set should return the other set")
	}
	if !reflect.DeepEqual(a.Hosts(), []string{"a.test"}) {
		t.Error("Union mutated its receiver")
	}
}
