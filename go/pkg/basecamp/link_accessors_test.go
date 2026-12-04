package basecamp

import (
	"encoding/json"
	"go/ast"
	"go/parser"
	"go/token"
	"os"
	"reflect"
	"sort"
	"strings"
	"testing"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// TestLinkAccessorsCoverModeledMembers holds the typed link accessors in
// link_accessors.go equal to what openapi.json marks: every member carrying
// x-basecamp-link that a hand-written model exposes has an accessor
// <Kind>Link() on that model returning <Kind>Link from that member's field,
// and no accessor exists for a member the spec leaves untyped. A model is
// matched to its schema by name, or by its <x>FromGenerated(generated.<Schema>)
// converter.
func TestLinkAccessorsCoverModeledMembers(t *testing.T) {
	raw, err := os.ReadFile("../../../openapi.json")
	if err != nil {
		t.Fatalf("read openapi.json: %v", err)
	}
	var spec struct {
		Components struct {
			Schemas map[string]struct {
				Properties map[string]struct {
					Link *struct {
						Kind string `json:"kind"`
					} `json:"x-basecamp-link"`
				} `json:"properties"`
			} `json:"schemas"`
		} `json:"components"`
	}
	if err := json.Unmarshal(raw, &spec); err != nil {
		t.Fatalf("parse openapi.json: %v", err)
	}
	// schema -> json member -> kind
	marked := map[string]map[string]string{}
	memberKinds := map[string]bool{}
	for schema, s := range spec.Components.Schemas {
		for prop, p := range s.Properties {
			if p.Link == nil {
				continue
			}
			if marked[schema] == nil {
				marked[schema] = map[string]string{}
			}
			marked[schema][prop] = p.Link.Kind
			memberKinds[p.Link.Kind] = true
		}
	}
	if len(marked) == 0 {
		t.Fatal("openapi.json marks no x-basecamp-link members; the walk is broken")
	}

	pkg := parsePackage(t)

	// The seven kinds: openapi.json's members, its actions, and the declared
	// link types must name the same set.
	actionKinds := map[string]bool{}
	for _, a := range generated.LinkActions() {
		actionKinds[a.Kind] = true
	}
	if !reflect.DeepEqual(memberKinds, actionKinds) {
		t.Errorf("member kinds %v != action kinds %v", keys(memberKinds), keys(actionKinds))
	}
	for kind := range memberKinds {
		if pkg.stringTypes[kind+"Link"] != true {
			t.Errorf("no `type %sLink string` for kind %s", kind, kind)
		}
	}
	for name := range pkg.stringTypes {
		if kind, ok := strings.CutSuffix(name, "Link"); ok && !memberKinds[kind] {
			t.Errorf("type %s names no link kind in openapi.json", name)
		}
	}

	wanted := map[string]string{} // "Model.KindLink" -> field
	covered := 0
	for model, fields := range pkg.structs {
		schema := model
		if s, ok := pkg.fromGenerated[model]; ok {
			schema = s
		}
		for tag, field := range fields {
			kind, ok := marked[schema][tag]
			if !ok {
				continue
			}
			covered++
			wanted[model+"."+kind+"Link"] = field
		}
	}
	if covered == 0 {
		t.Fatal("no model exposes a marked member; the walk is broken")
	}

	for key, field := range wanted {
		acc, ok := pkg.accessors[key]
		if !ok {
			t.Errorf("missing accessor %s() for field %s", key, field)
			continue
		}
		kind := key[strings.Index(key, ".")+1:]
		if acc.result != kind {
			t.Errorf("%s() returns %s, want %s", key, acc.result, kind)
		}
		if !acc.reads[field] {
			t.Errorf("%s() does not read field %s", key, field)
		}
	}
	for key := range pkg.accessors {
		if _, ok := wanted[key]; !ok {
			t.Errorf("accessor %s() has no x-basecamp-link member behind it", key)
		}
	}
	t.Logf("%d marked members exposed by models, %d accessors", covered, len(pkg.accessors))
}

type linkAccessor struct {
	result string
	reads  map[string]bool
}

type parsedPackage struct {
	structs       map[string]map[string]string // struct -> json tag -> field
	fromGenerated map[string]string            // wrapper -> generated schema
	stringTypes   map[string]bool
	accessors     map[string]linkAccessor // "Recv.Method" for methods named *Link
}

func parsePackage(t *testing.T) parsedPackage {
	t.Helper()
	fset := token.NewFileSet()
	pkgs, err := parser.ParseDir(fset, ".", func(fi os.FileInfo) bool {
		return !strings.HasSuffix(fi.Name(), "_test.go")
	}, 0)
	if err != nil {
		t.Fatalf("parse package: %v", err)
	}
	p := parsedPackage{
		structs:       map[string]map[string]string{},
		fromGenerated: map[string]string{},
		stringTypes:   map[string]bool{},
		accessors:     map[string]linkAccessor{},
	}
	for _, f := range pkgs["basecamp"].Files {
		for _, decl := range f.Decls {
			switch d := decl.(type) {
			case *ast.GenDecl:
				for _, spec := range d.Specs {
					ts, ok := spec.(*ast.TypeSpec)
					if !ok {
						continue
					}
					if id, ok := ts.Type.(*ast.Ident); ok && id.Name == "string" {
						p.stringTypes[ts.Name.Name] = true
					}
					st, ok := ts.Type.(*ast.StructType)
					if !ok {
						continue
					}
					fields := map[string]string{}
					for _, fld := range st.Fields.List {
						if fld.Tag == nil || len(fld.Names) != 1 {
							continue
						}
						tag := reflect.StructTag(strings.Trim(fld.Tag.Value, "`")).Get("json")
						if name, _, _ := strings.Cut(tag, ","); name != "" && name != "-" {
							fields[name] = fld.Names[0].Name
						}
					}
					p.structs[ts.Name.Name] = fields
				}
			case *ast.FuncDecl:
				if d.Recv == nil {
					if wrapper, gen := fromGeneratedPair(d); wrapper != "" {
						p.fromGenerated[wrapper] = gen
					}
					continue
				}
				if !strings.HasSuffix(d.Name.Name, "Link") || len(d.Recv.List) != 1 {
					continue
				}
				recv := typeName(d.Recv.List[0].Type)
				if p.stringTypes[recv] {
					continue
				}
				if d.Type.Results == nil || len(d.Type.Results.List) != 1 || len(d.Type.Params.List) != 0 {
					continue
				}
				reads := map[string]bool{}
				ast.Inspect(d.Body, func(n ast.Node) bool {
					if sel, ok := n.(*ast.SelectorExpr); ok {
						reads[sel.Sel.Name] = true
					}
					return true
				})
				p.accessors[recv+"."+d.Name.Name] = linkAccessor{result: typeName(d.Type.Results.List[0].Type), reads: reads}
			}
		}
	}
	// Methods named *Link on services (the ByLink siblings) are not accessors.
	for key := range p.accessors {
		if strings.HasSuffix(strings.SplitN(key, ".", 2)[0], "Service") || strings.HasSuffix(key, "ByLink") {
			delete(p.accessors, key)
		}
	}
	return p
}

// fromGeneratedPair reads func <x>FromGenerated(g generated.<Schema>) <Wrapper>.
func fromGeneratedPair(d *ast.FuncDecl) (wrapper, schema string) {
	if !strings.HasSuffix(d.Name.Name, "FromGenerated") || len(d.Type.Params.List) != 1 || d.Type.Results == nil || len(d.Type.Results.List) != 1 {
		return "", ""
	}
	param := d.Type.Params.List[0].Type
	if star, ok := param.(*ast.StarExpr); ok {
		param = star.X
	}
	sel, ok := param.(*ast.SelectorExpr)
	if !ok {
		return "", ""
	}
	if pkg, ok := sel.X.(*ast.Ident); !ok || pkg.Name != "generated" {
		return "", ""
	}
	return typeName(d.Type.Results.List[0].Type), sel.Sel.Name
}

func typeName(e ast.Expr) string {
	switch x := e.(type) {
	case *ast.Ident:
		return x.Name
	case *ast.StarExpr:
		return typeName(x.X)
	}
	return ""
}

func keys(m map[string]bool) []string {
	out := make([]string, 0, len(m))
	for k := range m {
		out = append(out, k)
	}
	sort.Strings(out)
	return out
}

// TestLinkAccessorValues: an accessor returns the field verbatim, typed; an
// absent pointer field gives an empty link, which every ByLink method refuses.
func TestLinkAccessorValues(t *testing.T) {
	n := Notification{
		BookmarkURL:     "https://3.basecampapi.com/1/my/bookmarks/a.json",
		UnreadURL:       "https://3.basecampapi.com/1/my/unreads/a.json",
		BubbleUpURL:     "https://3.basecampapi.com/1/my/readings/2/bubble_up.json",
		SubscriptionURL: "https://3.basecampapi.com/1/buckets/3/recordings/4/subscription.json",
	}
	if n.BookmarkLink() != BookmarkLink(n.BookmarkURL) || n.UnreadLink().String() != n.UnreadURL ||
		string(n.BubbleUpLink()) != n.BubbleUpURL || string(n.SubscriptionLink()) != n.SubscriptionURL {
		t.Error("Notification accessors do not return their fields")
	}
	if (Todo{CompletionURL: "x"}).TodoCompletionLink() != "x" || (Subtask{CompletionURL: "y"}).SubtaskCompletionLink() != "y" {
		t.Error("completion accessors do not return their fields")
	}
	if (Project{StarURL: "s"}).StarLink() != "s" || (Subscription{URL: "u"}).SubscriptionLink() != "u" {
		t.Error("star/subscription accessors do not return their fields")
	}
	if (EverythingFile{}).BookmarkLink() != "" || (TimelineAttachment{}).SubscriptionLink() != "" {
		t.Error("absent pointer fields should give an empty link")
	}
	u := "https://3.basecampapi.com/1/my/bookmarks/z"
	if (EverythingFile{BookmarkURL: &u}).BookmarkLink() != BookmarkLink(u) {
		t.Error("pointer field accessor does not return its value")
	}
}
