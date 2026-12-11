package basecamp

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"reflect"
	"testing"
)

// The URL resolver's shared conformance vectors (SPEC §25 "Conformance").
type resolutionVectors struct {
	Config struct {
		BaseURL   string `json:"base_url"`
		AccountID string `json:"account_id"`
	} `json:"config"`
	Cases []struct {
		Name    string   `json:"name"`
		URL     string   `json:"url"`
		Origins []string `json:"origins"`
		Expect  struct {
			Error     string  `json:"error"`
			Outcome   string  `json:"outcome"`
			Kind      string  `json:"kind"`
			Operation string  `json:"operation"`
			AccountID *string `json:"account_id"`
			BucketID  *int64  `json:"bucket_id"`
			Params    []struct {
				Name  string          `json:"name"`
				Value json.RawMessage `json:"value"`
			} `json:"params"`
			Anchor            *int64 `json:"anchor"`
			HasUnappliedQuery bool   `json:"has_unapplied_query"`
		} `json:"expect"`
	} `json:"cases"`
}

func TestResolveURLBaseURLConformance(t *testing.T) {
	data, err := os.ReadFile(filepath.Join("..", "..", "..", "conformance", "vectors", "url-resolution-base-urls.json"))
	if err != nil {
		t.Fatal(err)
	}
	var v struct {
		Cases []struct {
			Name            string `json:"name"`
			BaseURL         string `json:"base_url"`
			ClientMayRefuse bool   `json:"client_may_refuse"`
			URL             string `json:"url"`
			Expect          struct {
				Outcome string `json:"outcome"`
			} `json:"expect"`
		} `json:"cases"`
	}
	if err := json.Unmarshal(data, &v); err != nil {
		t.Fatal(err)
	}
	if len(v.Cases) == 0 {
		t.Fatal("no cases")
	}
	for _, c := range v.Cases {
		t.Run(c.Name, func(t *testing.T) {
			ac, built := baseURLClient(c.BaseURL)
			if !built {
				if c.Expect.Outcome != string(ResolvedForeign) && !c.ClientMayRefuse {
					t.Fatalf("the client refused base URL %q; want %s", c.BaseURL, c.Expect.Outcome)
				}
				return
			}
			got, err := ac.ResolveURL(c.URL)
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if string(got.Outcome) != c.Expect.Outcome {
				t.Fatalf("outcome = %q, want %q", got.Outcome, c.Expect.Outcome)
			}
		})
	}
}

// baseURLClient builds an account client on baseURL, reporting false when
// NewClient refuses it.
func baseURLClient(baseURL string) (ac *AccountClient, built bool) {
	defer func() {
		if recover() != nil {
			ac, built = nil, false
		}
	}()
	cfg := DefaultConfig()
	cfg.BaseURL = baseURL
	return NewClient(cfg, &StaticTokenProvider{Token: "test"}).ForAccount("1234567"), true
}

func TestResolveURLConformance(t *testing.T) {
	data, err := os.ReadFile(filepath.Join("..", "..", "..", "conformance", "vectors", "url-resolution.json"))
	if err != nil {
		t.Fatal(err)
	}
	var v resolutionVectors
	if err := json.Unmarshal(data, &v); err != nil {
		t.Fatal(err)
	}
	if len(v.Cases) == 0 {
		t.Fatal("no cases")
	}
	cfg := DefaultConfig()
	cfg.BaseURL = v.Config.BaseURL
	ac := NewClient(cfg, &StaticTokenProvider{Token: "test"}).ForAccount(v.Config.AccountID)

	for _, c := range v.Cases {
		t.Run(c.Name, func(t *testing.T) {
			got, err := ac.ResolveURL(c.URL, WithOrigins(c.Origins...))
			if c.Expect.Error != "" {
				var apiErr *Error
				if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
					t.Fatalf("want a usage error, got %v (%+v)", err, got)
				}
				return
			}
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if string(got.Outcome) != c.Expect.Outcome {
				t.Fatalf("outcome = %q, want %q (%+v)", got.Outcome, c.Expect.Outcome, got.Resource)
			}
			wantAccount := ""
			if c.Expect.AccountID != nil {
				wantAccount = *c.Expect.AccountID
			}
			if got.AccountID != wantAccount {
				t.Errorf("account = %q, want %q", got.AccountID, wantAccount)
			}
			if c.Expect.Outcome != "resource" {
				if got.Resource != nil {
					t.Errorf("resource = %+v, want none", got.Resource)
				}
				return
			}
			r := got.Resource
			if string(r.Kind) != c.Expect.Kind || r.Operation != c.Expect.Operation {
				t.Errorf("kind, operation = %s %s, want %s %s", r.Kind, r.Operation, c.Expect.Kind, c.Expect.Operation)
			}
			if !reflect.DeepEqual(r.BucketID, c.Expect.BucketID) {
				t.Errorf("bucket = %v, want %v", optionalID(r.BucketID), optionalID(c.Expect.BucketID))
			}
			if !reflect.DeepEqual(r.Anchor, c.Expect.Anchor) {
				t.Errorf("anchor = %v, want %v", optionalID(r.Anchor), optionalID(c.Expect.Anchor))
			}
			if r.HasUnappliedQuery != c.Expect.HasUnappliedQuery {
				t.Errorf("has unapplied query = %v, want %v", r.HasUnappliedQuery, c.Expect.HasUnappliedQuery)
			}
			want := []ResourceParam{}
			for _, p := range c.Expect.Params {
				var id int64
				var date string
				if json.Unmarshal(p.Value, &id) != nil {
					if err := json.Unmarshal(p.Value, &date); err != nil {
						t.Fatalf("param %s: %s", p.Name, p.Value)
					}
				}
				want = append(want, ResourceParam{Name: p.Name, ID: id, Date: date})
			}
			if !reflect.DeepEqual(r.Params, want) {
				t.Errorf("params = %+v, want %+v", r.Params, want)
			}
		})
	}
}

func optionalID(p *int64) any {
	if p == nil {
		return nil
	}
	return *p
}

// A singleton (GetMyNote) takes no label; its params serialize as [], as
// every other SDK writes them, not null.
func TestResolveURLSingletonParamsAreEmpty(t *testing.T) {
	cfg := DefaultConfig()
	ac := NewClient(cfg, &StaticTokenProvider{Token: "test"}).ForAccount("1234567")
	got, err := ac.ResolveURL("https://3.basecamp.com/1234567/my/navigation/notes")
	if err != nil {
		t.Fatal(err)
	}
	if got.Outcome != ResolvedResource || got.Resource.Kind != ResourceKindMyNote {
		t.Fatalf("got %+v", got)
	}
	encoded, err := json.Marshal(got.Resource)
	if err != nil {
		t.Fatal(err)
	}
	var fields map[string]json.RawMessage
	if err := json.Unmarshal(encoded, &fields); err != nil {
		t.Fatal(err)
	}
	if string(fields["params"]) != "[]" {
		t.Fatalf("params = %s, want []", fields["params"])
	}
}

func TestResolveURLDevelopmentHostOrigin(t *testing.T) {
	cfg := DefaultConfig()
	cfg.BaseURL = "http://bc3.example.test:3001"
	client := NewClient(cfg, &StaticTokenProvider{Token: "test"}, WithDevelopmentHTTPHosts("bc3.example.test"))
	ac := client.ForAccount("1234567")
	got, err := ac.ResolveURL("http://bc3.example.test:3000/1234567/buckets/2000001/todos/2000002",
		WithOrigins("http://bc3.example.test:3000"))
	if err != nil {
		t.Fatal(err)
	}
	if got.Outcome != ResolvedResource || got.Resource.Kind != ResourceKindTodo {
		t.Fatalf("got %+v", got)
	}
	if id, ok := got.Resource.ID("todoId"); !ok || id != 2000002 {
		t.Fatalf("todoId = %d, %v", id, ok)
	}
	if _, err := ac.ResolveURL("x", WithOrigins("http://other.example.test")); err == nil {
		t.Fatal("plain http origin on a host that is not a development host was accepted")
	}
}
