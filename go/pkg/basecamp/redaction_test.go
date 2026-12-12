package basecamp_test

import (
	"bytes"
	"context"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"go/ast"
	"go/parser"
	"go/token"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"reflect"
	"sort"
	"strings"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/eventfeed"
	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// redactedMembersFromSpec reads openapi.json's bearer members: schema name ->
// the JSON names of its properties whose x-basecamp-sensitive has bearer true,
// the predicate every SDK's rendering keys on.
func redactedMembersFromSpec(t *testing.T) map[string][]string {
	t.Helper()
	raw, err := os.ReadFile(filepath.Join("..", "..", "..", "openapi.json"))
	if err != nil {
		t.Fatalf("read openapi.json: %v", err)
	}
	var doc struct {
		Components struct {
			Schemas map[string]struct {
				Properties map[string]struct {
					Sensitive *struct {
						Bearer bool `json:"bearer"`
					} `json:"x-basecamp-sensitive"`
				} `json:"properties"`
			} `json:"schemas"`
		} `json:"components"`
	}
	if err := json.Unmarshal(raw, &doc); err != nil {
		t.Fatalf("parse openapi.json: %v", err)
	}
	out := map[string][]string{}
	for name, schema := range doc.Components.Schemas {
		for prop, ps := range schema.Properties {
			if ps.Sensitive != nil && ps.Sensitive.Bearer {
				out[name] = append(out[name], prop)
			}
		}
	}
	for name := range out {
		sort.Strings(out[name])
	}
	if out["Device"] == nil {
		t.Fatal("openapi.json marks no Device member bearer; the reader is broken")
	}
	return out
}

// redactingTypes is every Go type that carries a schema with a redacted member:
// the generated type, and each hand-written type standing for the same schema.
var redactingTypes = map[string][]any{
	"CreateDeviceRequestContent":        {generated.CreateDeviceRequestContent{}, basecamp.CreateDeviceRequest{}},
	"CreateStreamTicketResponseContent": {generated.CreateStreamTicketResponseContent{}, basecamp.StreamTicket{}, eventfeed.StreamTicket{}},
	"Device":                            {generated.Device{}, basecamp.Device{}},
	"UpdateDeviceRequestContent":        {generated.UpdateDeviceRequestContent{}, basecamp.UpdateDeviceRequest{}},
}

// memberName is the wire name a struct field stands for: its json tag, or its
// lowercased name where it has none (eventfeed.StreamTicket).
func memberName(f reflect.StructField) string {
	if tag, ok := f.Tag.Lookup("json"); ok {
		return strings.Split(tag, ",")[0]
	}
	return strings.ToLower(f.Name)
}

// filled returns a value of v's type with every string and *string field set
// to its own canary, and the canaries of the redacted members and of the rest.
func filled(t *testing.T, v any, redacted []string) (any, []string, []string) {
	t.Helper()
	rv := reflect.New(reflect.TypeOf(v)).Elem()
	want := map[string]bool{}
	for _, m := range redacted {
		want[m] = true
	}
	var secret, plain []string
	for i := 0; i < rv.NumField(); i++ {
		f := rv.Type().Field(i)
		canary := fmt.Sprintf("canary-%s-%s-7f3a", rv.Type().Name(), f.Name)
		switch {
		case f.Type.Kind() == reflect.String && f.Type == reflect.TypeOf(""):
			rv.Field(i).SetString(canary)
		case f.Type == reflect.TypeOf((*string)(nil)):
			rv.Field(i).Set(reflect.ValueOf(&canary))
			if !want[memberName(f)] {
				continue // fmt shows a pointer field as its address
			}
		default:
			if want[memberName(f)] {
				t.Fatalf("%T.%s is redacted but is a %s, not a string", v, f.Name, f.Type)
			}
			continue
		}
		if want[memberName(f)] {
			secret = append(secret, canary)
			delete(want, memberName(f))
		} else {
			plain = append(plain, canary)
		}
	}
	for m := range want {
		t.Fatalf("%T has no field for the redacted member %q", v, m)
	}
	return rv.Interface(), secret, plain
}

// renderings is every way a caller prints or logs a value: each fmt verb, on
// the value, a pointer to it, and nested in a slice, a struct and a map; and
// slog's JSON and text handlers, on the value and a pointer, and slog's text
// handler on a slice. Not slog's JSON handler on a slice, map or struct
// holding one: it encodes those with encoding/json, which is the wire
// encoding and keeps the value (SPEC.md §9 names this limit).
func renderings(v any) map[string]string {
	ptr := reflect.New(reflect.TypeOf(v))
	ptr.Elem().Set(reflect.ValueOf(v))
	slice := reflect.MakeSlice(reflect.SliceOf(reflect.TypeOf(v)), 0, 1)
	slice = reflect.Append(slice, reflect.ValueOf(v))
	nested := struct{ Inner any }{v}
	m := map[string]any{"k": v}
	out := map[string]string{}
	for _, verb := range []string{"%v", "%+v", "%#v", "%s", "%q", "%x", "%X", "%d", "%10.3v"} {
		out[verb] = fmt.Sprintf(verb, v)
		out["pointer "+verb] = fmt.Sprintf(verb, ptr.Interface())
		out["slice "+verb] = fmt.Sprintf(verb, slice.Interface())
		out["nested "+verb] = fmt.Sprintf(verb, nested)
		out["map "+verb] = fmt.Sprintf(verb, m)
	}
	out["Sprint"] = fmt.Sprint(v)
	out["Sprintln"] = fmt.Sprintln(v)
	for name, handler := range map[string]func(*bytes.Buffer) slog.Handler{
		"slog json": func(b *bytes.Buffer) slog.Handler { return slog.NewJSONHandler(b, nil) },
		"slog text": func(b *bytes.Buffer) slog.Handler { return slog.NewTextHandler(b, nil) },
	} {
		var b bytes.Buffer
		slog.New(handler(&b)).Info("m", "value", v, "pointer", ptr.Interface())
		out[name] = b.String()
	}
	var b bytes.Buffer
	slog.New(slog.NewTextHandler(&b, nil)).Info("m", "slice", slice.Interface(), "nested", nested)
	out["slog text, nested"] = b.String()
	return out
}

func TestBearerMembersRenderRedacted(t *testing.T) {
	spec := redactedMembersFromSpec(t)

	for name := range spec {
		if _, ok := redactingTypes[name]; !ok {
			t.Errorf("openapi.json schema %s has redacted members %v but no entry in redactingTypes: give its Go types a redacted rendering (redaction.go) and list them", name, spec[name])
		}
	}
	for name := range redactingTypes {
		if _, ok := spec[name]; !ok {
			t.Errorf("redactingTypes lists %s, which openapi.json no longer marks redacted", name)
		}
	}

	for name, values := range redactingTypes {
		for _, v := range values {
			t.Run(fmt.Sprintf("%s/%T", name, v), func(t *testing.T) {
				value, secret, plain := filled(t, v, spec[name])
				for how, text := range renderings(value) {
					for _, s := range secret {
						if strings.Contains(text, s) || strings.Contains(strings.ToLower(text), hex.EncodeToString([]byte(s))) {
							t.Errorf("%s renders the redacted value %q: %s", how, s, text)
						}
					}
				}
				// slog's JSON handler follows pointers, so it shows every
				// redacted member, where fmt shows a pointer field's address.
				var logged bytes.Buffer
				slog.New(slog.NewJSONHandler(&logged, nil)).Info("m", "value", value)
				if got := strings.Count(logged.String(), "[REDACTED]"); got != len(secret) {
					t.Errorf("slog JSON shows %d [REDACTED], want %d: %s", got, len(secret), logged.String())
				}
				shown := fmt.Sprintf("%+v", value)
				for _, p := range plain {
					if !strings.Contains(shown, p) {
						t.Errorf("%%+v drops the unredacted member %q: %s", p, shown)
					}
				}
				if goSyntax := fmt.Sprintf("%#v", value); !strings.HasPrefix(goSyntax, strings.TrimPrefix(reflect.TypeOf(value).String(), "*")+"{") {
					t.Errorf("%%#v names %q, not the type: %s", goSyntax[:min(len(goSyntax), 40)], goSyntax)
				}

				// The wire, the fields and equality keep the value.
				if _, hasJSON := reflect.TypeOf(value).Field(0).Tag.Lookup("json"); hasJSON {
					wire, err := json.Marshal(value)
					if err != nil {
						t.Fatal(err)
					}
					for _, s := range secret {
						if !bytes.Contains(wire, []byte(s)) {
							t.Errorf("JSON lost the redacted value %q: %s", s, wire)
						}
					}
				}
				again, _, _ := filled(t, v, spec[name])
				if !reflect.DeepEqual(value, again) {
					t.Error("two values filled alike are not equal")
				}
			})
		}
	}
}

// An empty or nil member renders as itself: whether it is set is not the secret.
func TestRedactedMemberEmptyRendersAsItself(t *testing.T) {
	if got := fmt.Sprintf("%+v", basecamp.Device{Name: "phone"}); !strings.Contains(got, "Token:") || strings.Contains(got, "[REDACTED]") {
		t.Errorf("empty token: %s", got)
	}
	if got := fmt.Sprintf("%+v", basecamp.UpdateDeviceRequest{}); strings.Contains(got, "[REDACTED]") {
		t.Errorf("nil token: %s", got)
	}
}

// The table above is written by hand, so a hand-written type that copies a
// bearer schema's members and is left out of it would go unchecked. This
// derives the set it must hold from the
// package's own source: a function taking a generated type with a redacted
// member and returning a struct of this package that has a field of that
// member's JSON name is a conversion, and the struct must be in that schema's
// row. A struct holding the member only through another type (a *Person) is
// held by that type. A conversion written inline, with no function of its
// own, is outside what this sees.
func TestEveryConversionOfARedactedSchemaIsHeld(t *testing.T) {
	redacted := redactedMembersFromSpec(t)
	held := map[string]map[string]bool{}
	for schema, types := range redactingTypes {
		held[schema] = map[string]bool{}
		for _, v := range types {
			if rt := reflect.TypeOf(v); strings.HasSuffix(rt.PkgPath(), "/pkg/basecamp") {
				held[schema][rt.Name()] = true
			}
		}
	}

	fset := token.NewFileSet()
	paths, err := filepath.Glob("*.go")
	if err != nil {
		t.Fatal(err)
	}
	var files []*ast.File
	fields := map[string]map[string]bool{} // struct name -> its fields' JSON names
	for _, path := range paths {
		if strings.HasSuffix(path, "_test.go") {
			continue
		}
		file, err := parser.ParseFile(fset, path, nil, parser.SkipObjectResolution)
		if err != nil {
			t.Fatal(err)
		}
		files = append(files, file)
		ast.Inspect(file, func(n ast.Node) bool {
			spec, ok := n.(*ast.TypeSpec)
			if !ok {
				return true
			}
			if st, ok := spec.Type.(*ast.StructType); ok {
				fields[spec.Name.Name] = map[string]bool{}
				for _, field := range st.Fields.List {
					if field.Tag != nil {
						tag := reflect.StructTag(strings.Trim(field.Tag.Value, "`"))
						fields[spec.Name.Name][strings.Split(tag.Get("json"), ",")[0]] = true
					}
				}
			}
			return true
		})
	}
	carries := func(name, schema string) bool {
		for _, member := range redacted[schema] {
			if fields[name][member] {
				return true
			}
		}
		return false
	}
	conversions := 0
	for _, file := range files {
		for _, decl := range file.Decls {
			fn, ok := decl.(*ast.FuncDecl)
			if !ok || fn.Type.Results == nil {
				continue
			}
			for _, param := range fn.Type.Params.List {
				schema := selectorName(param.Type, "generated")
				if _, marked := redacted[schema]; !marked {
					continue
				}
				for _, result := range fn.Type.Results.List {
					name := selectorName(result.Type, "")
					if name == "" || !carries(name, schema) {
						continue
					}
					conversions++
					if !held[schema][name] {
						t.Errorf("%s: %s converts generated.%s to %s, which redactingTypes does not hold under %q",
							fset.Position(fn.Pos()), fn.Name.Name, schema, name, schema)
					}
				}
			}
		}
	}
	if conversions < 2 {
		t.Fatalf("found only %d conversions; the source reader is broken", conversions)
	}
}

// selectorName names the type expr spells, through a pointer, a slice or a
// map's value: pkg.Name when pkg is given, a bare Name when it is "".
func selectorName(expr ast.Expr, pkg string) string {
	switch e := expr.(type) {
	case *ast.StarExpr:
		return selectorName(e.X, pkg)
	case *ast.ArrayType:
		return selectorName(e.Elt, pkg)
	case *ast.MapType:
		return selectorName(e.Value, pkg)
	case *ast.SelectorExpr:
		if id, ok := e.X.(*ast.Ident); ok && pkg != "" && id.Name == pkg {
			return e.Sel.Name
		}
	case *ast.Ident:
		if pkg == "" {
			return e.Name
		}
	}
	return ""
}

// recordingHooks renders everything the SDK hands a hook, as a hook that logs
// it would: every argument, and every error in an error's chain.
type recordingHooks struct{ lines []string }

func renderChain(err error) string {
	var b strings.Builder
	for err != nil {
		fmt.Fprintf(&b, "%v %+v %#v ", err, err, err)
		err = errors.Unwrap(err)
	}
	return b.String()
}

func (h *recordingHooks) OnOperationStart(ctx context.Context, op basecamp.OperationInfo) context.Context {
	h.lines = append(h.lines, fmt.Sprintf("%+v", op))
	return ctx
}

func (h *recordingHooks) OnOperationEnd(_ context.Context, op basecamp.OperationInfo, err error, d time.Duration) {
	h.lines = append(h.lines, fmt.Sprintf("%+v %v %s", op, d, renderChain(err)))
}

func (h *recordingHooks) OnRequestStart(ctx context.Context, info basecamp.RequestInfo) context.Context {
	h.lines = append(h.lines, fmt.Sprintf("%+v", info))
	return ctx
}

func (h *recordingHooks) OnRequestEnd(_ context.Context, info basecamp.RequestInfo, result basecamp.RequestResult) {
	h.lines = append(h.lines, fmt.Sprintf("%+v %+v %s", info, result, renderChain(result.Error)))
}

func (h *recordingHooks) OnRetry(_ context.Context, info basecamp.RequestInfo, attempt int, err error) {
	h.lines = append(h.lines, fmt.Sprintf("%+v %d %s", info, attempt, renderChain(err)))
}

// TestHooksNeverCarryABearerValue holds the SDK's own hook output: no hook
// argument, and no SlogHooks line in either handler, carries a push token or a
// stream ticket, on success or on failure.
func TestHooksNeverCarryABearerValue(t *testing.T) {
	const token, ticket = "apns-7f3a-secret-push-token", "tkt-7f3a-secret"
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		switch {
		case r.Method == http.MethodPost && strings.HasSuffix(r.URL.Path, "/internal/devices.json"):
			fmt.Fprintf(w, `{"id":1,"user_id":2,"name":"phone","platform":"ios","token":%q,"uuid":"u-1","created_at":"2026-12-11T00:00:00Z","updated_at":"2026-12-11T00:00:00Z"}`, token)
		case r.Method == http.MethodPut:
			w.WriteHeader(http.StatusUnprocessableEntity)
			fmt.Fprintf(w, `{"error":"Validation failed","device":{"token":%q}}`, token)
		case strings.HasSuffix(r.URL.Path, "/events/stream_ticket.json"):
			fmt.Fprintf(w, `{"ticket":%q,"expires_in":120,"url":"wss://example.com/cable?ticket=%s"}`, ticket, ticket)
		default:
			http.NotFound(w, r)
		}
	}))
	t.Cleanup(server.Close)

	var text, js bytes.Buffer
	debug := &slog.HandlerOptions{Level: slog.LevelDebug}
	recording := &recordingHooks{}
	cfg := basecamp.DefaultConfig()
	cfg.BaseURL = server.URL
	account := basecamp.NewClient(cfg, &basecamp.StaticTokenProvider{Token: "test-token"},
		basecamp.WithHooks(basecamp.NewChainHooks(recording,
			basecamp.NewSlogHooks(slog.New(slog.NewTextHandler(&text, debug))),
			basecamp.NewSlogHooks(slog.New(slog.NewJSONHandler(&js, debug)))))).ForAccount("99999")
	ctx := context.Background()

	// Success: the token goes out in the request body and comes back in the response.
	if _, err := account.Internal().CreateDevice(ctx, &basecamp.CreateDeviceRequest{Name: "phone", Token: token, Platform: "ios", UUID: "u-1"}); err != nil {
		t.Fatal(err)
	}
	// Failure: a 422 whose body carries the token.
	var rejected *basecamp.Error
	if err := account.Internal().UpdateDevice(ctx, 1, &basecamp.UpdateDeviceRequest{Token: &[]string{token}[0]}); !errors.As(err, &rejected) || rejected.HTTPStatus != 422 {
		t.Fatalf("expected a 422, got %v", err)
	}
	// A stream ticket mint: the ticket and its URL come back in the response.
	if _, err := account.EventFeed().CreateStreamTicket(ctx); err != nil {
		t.Fatal(err)
	}

	if len(recording.lines) < 6 || text.Len() == 0 || js.Len() == 0 {
		t.Fatalf("hooks did not fire: %d lines, %d text bytes, %d json bytes", len(recording.lines), text.Len(), js.Len())
	}
	for _, out := range append(recording.lines, text.String(), js.String()) {
		for _, secret := range []string{token, ticket} {
			if strings.Contains(out, secret) {
				t.Errorf("hook output carries %q: %s", secret, out)
			}
		}
	}
}
