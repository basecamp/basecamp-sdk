package types

import (
	"encoding/json"
	"math"
	"strings"
	"testing"
)

func TestFlexInt_UnmarshalInt(t *testing.T) {
	var fi FlexInt
	if err := json.Unmarshal([]byte("1024"), &fi); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if fi != 1024 {
		t.Errorf("expected 1024, got %d", fi)
	}
}

func TestFlexInt_UnmarshalFloat(t *testing.T) {
	var fi FlexInt
	if err := json.Unmarshal([]byte("1024.0"), &fi); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if fi != 1024 {
		t.Errorf("expected 1024, got %d", fi)
	}
}

func TestFlexInt_UnmarshalZero(t *testing.T) {
	var fi FlexInt
	if err := json.Unmarshal([]byte("0"), &fi); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if fi != 0 {
		t.Errorf("expected 0, got %d", fi)
	}
}

func TestFlexInt_UnmarshalNegative(t *testing.T) {
	var fi FlexInt
	if err := json.Unmarshal([]byte("-1"), &fi); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if fi != -1 {
		t.Errorf("expected -1, got %d", fi)
	}
}

func TestFlexInt_RoundsFractional(t *testing.T) {
	var fi FlexInt
	if err := json.Unmarshal([]byte("1024.5"), &fi); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if fi != 1025 {
		t.Errorf("expected 1025, got %d", fi)
	}
}

func TestFlexInt_RejectsOverflow(t *testing.T) {
	var fi FlexInt
	if err := json.Unmarshal([]byte("1e20"), &fi); err == nil {
		t.Fatalf("expected error for overflow, got %d", fi)
	}
}

func TestFlexInt_RejectsNegativeOverflow(t *testing.T) {
	var fi FlexInt
	if err := json.Unmarshal([]byte("-3000000000"), &fi); err == nil {
		t.Fatalf("expected error for negative overflow, got %d", fi)
	}
}

func TestFlexInt_OmittedField(t *testing.T) {
	type wrapper struct {
		W FlexInt `json:"w,omitempty"`
	}
	var w wrapper
	if err := json.Unmarshal([]byte(`{}`), &w); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if w.W != 0 {
		t.Errorf("expected 0 for omitted field, got %d", w.W)
	}
}

func TestFlexInt_MarshalJSON(t *testing.T) {
	fi := FlexInt(1024)
	data, err := json.Marshal(fi)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if string(data) != "1024" {
		t.Errorf("expected %q, got %q", "1024", string(data))
	}
}

func TestFlexInt_RoundTrip(t *testing.T) {
	// Unmarshal from float, marshal back as int
	var fi FlexInt
	if err := json.Unmarshal([]byte("768.0"), &fi); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	data, err := json.Marshal(fi)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if string(data) != "768" {
		t.Errorf("expected %q, got %q", "768", string(data))
	}
}

// The API serves fractional dimensions: floating-point noise
// (752.0000000000001, Sentry BC-MCP-K/M), PDF page sizes in points and scaled
// images (538.125, 1012.5), and rich-text attachment sizes
// (628.0261175288799). A dimension is a display hint, so each rounds half away
// from zero rather than failing the response. A non-number, or a value whose
// rounding leaves int32 range, is still refused.
func TestFlexInt_UnmarshalTable(t *testing.T) {
	for _, tc := range []struct {
		in   string
		want FlexInt
		err  string
	}{
		{in: "752", want: 752},
		{in: "752.0", want: 752},
		{in: "752.0000000000001", want: 752},
		{in: "496.00000000000006", want: 496},
		{in: "751.9999999999999", want: 752},
		{in: "0.0000000000001", want: 0},
		{in: "-0.0000000000001", want: 0},
		{in: "-752.0000000000001", want: -752},
		{in: "7.52e2", want: 752},
		{in: "752.0000009", want: 752},

		// Real fractions as served: upload metadata and attachment sizes.
		{in: "538.125", want: 538},
		{in: "1012.5", want: 1013},
		{in: "1188.99", want: 1189},
		{in: "1447.619", want: 1448},
		{in: "2113.76", want: 2114},
		{in: "628.0261175288799", want: 628},
		{in: "3413.333333333333", want: 3413},
		{in: "214.437", want: 214},
		{in: "1078.22", want: 1078},
		{in: "752.001", want: 752},
		{in: "752.0000011", want: 752},

		// Ties round half away from zero, as math.Round does.
		{in: "752.5", want: 753},
		{in: "-752.5", want: -753},
		{in: "0.5", want: 1},
		{in: "-0.5", want: -1},
		{in: "0.49999999999999994", want: 0},
		{in: "-538.125", want: -538},
		{in: "-1012.5", want: -1013},

		{in: "2147483647", want: math.MaxInt32},
		{in: "2147483647.0000002", want: math.MaxInt32},
		{in: "2147483647.4", want: math.MaxInt32},
		{in: "-2147483648", want: math.MinInt32},
		{in: "-2147483648.0000002", want: math.MinInt32},
		{in: "-2147483648.4", want: math.MinInt32},

		{in: "2147483647.5", err: "flexint: 2147483647.5 overflows int32"},
		{in: "-2147483648.5", err: "flexint: -2147483648.5 overflows int32"},
		{in: "2147483648", err: "flexint: 2147483648 overflows int32"},
		{in: "2147483647.9999998", err: "flexint: 2147483647.9999998 overflows int32"},
		{in: "-2147483649", err: "flexint: -2147483649 overflows int32"},
		// Ids are not FlexInt (they are int64, read by FlexibleInt64 without
		// float64), so an id-sized value here is a schema violation: refuse
		// it rather than round it into a wrong int32.
		{in: "9007199254740993", err: "flexint: 9007199254740993 overflows int32"},
		{in: "1e20", err: "flexint: 1e20 overflows int32"},
		// JSON has no NaN or infinity; a number past float64 is refused by the
		// parser before it could become one.
		{in: "1e400", err: "cannot unmarshal number 1e400"},
		{in: `"752"`, err: "cannot unmarshal string"},
		{in: "true", err: "cannot unmarshal bool"},
	} {
		t.Run(tc.in, func(t *testing.T) {
			fi := FlexInt(-1)
			err := json.Unmarshal([]byte(tc.in), &fi)
			if tc.err == "" {
				if err != nil {
					t.Fatalf("unexpected error: %v", err)
				}
				if fi != tc.want {
					t.Errorf("got %d, want %d", fi, tc.want)
				}
				return
			}
			if err == nil {
				t.Fatalf("expected an error containing %q, got %d", tc.err, fi)
			}
			if !strings.Contains(err.Error(), tc.err) {
				t.Errorf("error %q does not contain %q", err, tc.err)
			}
			if fi != -1 {
				t.Errorf("a refused value must leave the target untouched, got %d", fi)
			}
		})
	}
}

// The case as served: an upload whose width is float noise decodes, through a
// nullable pointer field like the generated types use.
func TestFlexInt_FloatNoiseInsideAPayload(t *testing.T) {
	var upload struct {
		Width  *FlexInt `json:"width"`
		Height *FlexInt `json:"height"`
	}
	if err := json.Unmarshal([]byte(`{"width":752.0000000000001,"height":496.00000000000006}`), &upload); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if upload.Width == nil || *upload.Width != 752 || upload.Height == nil || *upload.Height != 496 {
		t.Errorf("got width=%v height=%v, want 752x496", upload.Width, upload.Height)
	}
}
