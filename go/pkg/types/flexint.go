package types

import (
	"encoding/json"
	"fmt"
	"math"
)

// FlexInt is an int32 that unmarshals from any finite JSON number within
// int32 range, rounded to the nearest integer. The BC3 API serializes
// pixel dimensions as floats (e.g. 1024.0); Go's encoding/json rejects
// those into plain int fields. FlexInt bridges this wire-format mismatch
// without lying in the spec.
//
// A dimension is a display hint, and the API serves real fractions for
// some: a PDF page size in points (538.125), a scaled image (1012.5), a
// rich-text attachment (628.0261175288799), and floating-point noise
// (752.0000000000001). Refusing one fails the whole response it sits in,
// so FlexInt rounds it half away from zero (math.Round): 538.125 reads
// 538 and 1012.5 reads 1013. A value whose rounding falls outside int32
// range (1e20, 2147483647.5) is refused, as are strings and bools.
type FlexInt int32

// FlexIntTolerance was how far from an integer a JSON number could sit
// and still read as that integer.
//
// Deprecated: FlexInt rounds every finite number in int32 range, so no
// tolerance applies. The constant is kept for compatibility only.
const FlexIntTolerance = 1e-6

// UnmarshalJSON accepts any JSON number whose nearest integer is within
// int32 range, and reads it as that integer.
func (fi *FlexInt) UnmarshalJSON(data []byte) error {
	var f float64
	if err := json.Unmarshal(data, &f); err != nil {
		return err
	}
	n := math.Round(f)
	if n < math.MinInt32 || n > math.MaxInt32 {
		return fmt.Errorf("flexint: %s overflows int32", string(data))
	}
	*fi = FlexInt(n)
	return nil
}

// MarshalJSON writes the value as an integer.
func (fi FlexInt) MarshalJSON() ([]byte, error) {
	return json.Marshal(int32(fi))
}
