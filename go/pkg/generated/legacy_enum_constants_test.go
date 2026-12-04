package generated_test

import (
	"go/ast"
	"go/parser"
	"go/token"
	"strings"
	"testing"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// releasedEnumConstants names, literally, every enum constant spelling a
// released SDK shipped before always-prefix-enum-values (go/oapi-codegen.yaml)
// prefixed them all. Each entry is a compile-time reference: if the generator
// stops emitting a released name (go/legacy-enum-constants.tsv loses its line,
// or the emit pass stops running), this file no longer builds. Append only.
var releasedEnumConstants = []struct {
	legacy, replacement string
	got, want           generated.FirstWeekDay
}{
	{"Friday", "FirstWeekDayFriday", generated.Friday, generated.FirstWeekDayFriday},
	{"Monday", "FirstWeekDayMonday", generated.Monday, generated.FirstWeekDayMonday},
	{"Saturday", "FirstWeekDaySaturday", generated.Saturday, generated.FirstWeekDaySaturday},
	{"Sunday", "FirstWeekDaySunday", generated.Sunday, generated.FirstWeekDaySunday},
	{"Thursday", "FirstWeekDayThursday", generated.Thursday, generated.FirstWeekDayThursday},
	{"Tuesday", "FirstWeekDayTuesday", generated.Tuesday, generated.FirstWeekDayTuesday},
	{"Wednesday", "FirstWeekDayWednesday", generated.Wednesday, generated.FirstWeekDayWednesday},
}

// TestReleasedEnumConstants_StayAsDeprecatedAliases: each released spelling is
// the same typed value as its prefixed replacement, and its doc comment carries
// the Deprecated: paragraph that linters and pkg.go.dev read.
func TestReleasedEnumConstants_StayAsDeprecatedAliases(t *testing.T) {
	f, err := parser.ParseFile(token.NewFileSet(), "client.gen.go", nil, parser.ParseComments)
	if err != nil {
		t.Fatalf("parse client.gen.go: %v", err)
	}
	docs := map[string]string{}
	for _, decl := range f.Decls {
		gd, ok := decl.(*ast.GenDecl)
		if !ok || gd.Tok != token.CONST {
			continue
		}
		for _, spec := range gd.Specs {
			vs := spec.(*ast.ValueSpec)
			doc := vs.Doc
			if doc == nil && len(gd.Specs) == 1 {
				doc = gd.Doc
			}
			for _, n := range vs.Names {
				if doc != nil {
					docs[n.Name] = doc.Text()
				}
			}
		}
	}
	for _, c := range releasedEnumConstants {
		if c.got != c.want {
			t.Errorf("generated.%s = %q, want generated.%s (%q)", c.legacy, c.got, c.replacement, c.want)
		}
		if want := "Deprecated: use " + c.replacement + "."; !strings.Contains(docs[c.legacy], want) {
			t.Errorf("generated.%s: doc comment %q lacks %q", c.legacy, docs[c.legacy], want)
		}
	}
}
