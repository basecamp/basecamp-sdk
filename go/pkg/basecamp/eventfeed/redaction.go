package eventfeed

import (
	"fmt"
	"log/slog"
	"strings"
)

// SPEC.md §9 "Bearer Members Render Redacted": StreamTicket's Ticket and URL
// render as [REDACTED] under every fmt verb and in slog, as basecamp.StreamTicket's
// do. The fields keep their values; the connector dials URL verbatim.

func (t StreamTicket) redacted() StreamTicket {
	if t.Ticket != "" {
		t.Ticket = "[REDACTED]"
	}
	if t.URL != "" {
		t.URL = "[REDACTED]"
	}
	return t
}

// Format renders Ticket and URL as [REDACTED] (SPEC.md §9).
func (t StreamTicket) Format(f fmt.State, verb rune) {
	type plain StreamTicket
	out := fmt.Sprintf(fmt.FormatString(f, verb), plain(t.redacted()))
	if verb == 'v' && f.Flag('#') {
		out = strings.Replace(out, "eventfeed.plain{", "eventfeed.StreamTicket{", 1)
	}
	_, _ = fmt.Fprint(f, out)
}

// LogValue renders Ticket and URL as [REDACTED] in slog.
func (t StreamTicket) LogValue() slog.Value {
	type plain StreamTicket
	return slog.AnyValue(plain(t.redacted()))
}
