package basecamp

import (
	"fmt"
	"log/slog"
	"strings"
)

// SPEC.md §9 "Bearer Members Render Redacted": a member the spec marks
// x-basecamp-sensitive with bearer renders as [REDACTED] under every fmt verb
// and in slog, the way the generated types and Rust's SensitiveString render
// it. The member keeps its type and value, so reading it, encoding it as JSON
// and comparing are unchanged. Each type below names its redacted members in
// a redacted method; TestBearerMembersRenderRedacted holds the set to the
// spec's.

// redactedText is what a redacted member renders as.
const redactedText = "[REDACTED]"

// redactedMember is a redacted member's stand-in: [REDACTED], or the value
// itself when it is empty or nil, since whether it is set is not the secret.
func redactedMember[T string | *string](v T) T {
	switch p := any(&v).(type) {
	case *string:
		if *p != "" {
			*p = redactedText
		}
	case **string:
		if *p != nil && **p != "" {
			s := redactedText
			*p = &s
		}
	}
	return v
}

// formatRedacted writes v, a redacted copy typed as a method-less local type,
// under the verb and flags fmt called Format with. Under %#v it names the
// public type rather than the local one.
func formatRedacted(f fmt.State, verb rune, publicName string, v any) {
	out := fmt.Sprintf(fmt.FormatString(f, verb), v)
	if verb == 'v' && f.Flag('#') {
		out = strings.Replace(out, "basecamp.plain{", "basecamp."+publicName+"{", 1)
	}
	_, _ = fmt.Fprint(f, out)
}

func (v Device) redacted() Device {
	v.Token = redactedMember(v.Token)
	return v
}

// Format renders Token as [REDACTED] (SPEC.md §9).
func (v Device) Format(f fmt.State, verb rune) {
	type plain Device
	formatRedacted(f, verb, "Device", plain(v.redacted()))
}

// LogValue renders Token as [REDACTED] in slog.
func (v Device) LogValue() slog.Value {
	type plain Device
	return slog.AnyValue(plain(v.redacted()))
}

func (v CreateDeviceRequest) redacted() CreateDeviceRequest {
	v.Token = redactedMember(v.Token)
	return v
}

// Format renders Token as [REDACTED] (SPEC.md §9).
func (v CreateDeviceRequest) Format(f fmt.State, verb rune) {
	type plain CreateDeviceRequest
	formatRedacted(f, verb, "CreateDeviceRequest", plain(v.redacted()))
}

// LogValue renders Token as [REDACTED] in slog.
func (v CreateDeviceRequest) LogValue() slog.Value {
	type plain CreateDeviceRequest
	return slog.AnyValue(plain(v.redacted()))
}

func (v UpdateDeviceRequest) redacted() UpdateDeviceRequest {
	v.Token = redactedMember(v.Token)
	return v
}

// Format renders Token as [REDACTED] (SPEC.md §9).
func (v UpdateDeviceRequest) Format(f fmt.State, verb rune) {
	type plain UpdateDeviceRequest
	formatRedacted(f, verb, "UpdateDeviceRequest", plain(v.redacted()))
}

// LogValue renders Token as [REDACTED] in slog.
func (v UpdateDeviceRequest) LogValue() slog.Value {
	type plain UpdateDeviceRequest
	return slog.AnyValue(plain(v.redacted()))
}

func (v StreamTicket) redacted() StreamTicket {
	v.Ticket = redactedMember(v.Ticket)
	v.URL = redactedMember(v.URL)
	return v
}

// Format renders Ticket and URL as [REDACTED] (SPEC.md §9).
func (v StreamTicket) Format(f fmt.State, verb rune) {
	type plain StreamTicket
	formatRedacted(f, verb, "StreamTicket", plain(v.redacted()))
}

// LogValue renders Ticket and URL as [REDACTED] in slog.
func (v StreamTicket) LogValue() slog.Value {
	type plain StreamTicket
	return slog.AnyValue(plain(v.redacted()))
}

func (v DownloadLocation) redacted() DownloadLocation {
	v.URL = redactedMember(v.URL)
	return v
}

// Format renders URL as [REDACTED] (SPEC.md §14 "Temporary Download URL Handoff").
func (v DownloadLocation) Format(f fmt.State, verb rune) {
	type plain DownloadLocation
	formatRedacted(f, verb, "DownloadLocation", plain(v.redacted()))
}

// LogValue renders URL as [REDACTED] in slog.
func (v DownloadLocation) LogValue() slog.Value {
	type plain DownloadLocation
	return slog.AnyValue(plain(v.redacted()))
}
