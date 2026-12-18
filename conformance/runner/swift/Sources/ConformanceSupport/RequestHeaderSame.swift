/// `requestHeaderSame` (SPEC §19): the header named `name` is on both the
/// request at `index` and the one at `otherIndex`, and `expected` says whether
/// the two values are equal. It pins a value the SDK minted, which no fixture
/// can spell: one `Idempotency-Key` on every attempt of a call, and a new one
/// for the next call.
///
/// `values` holds each recorded request's value for the header, nil where the
/// request did not carry it, in request order. Both indexes resolve as every
/// per-request index does (`resolveRequestIndex`: negatives wrap, out of range
/// fails). A missing header on either side fails whatever `expected` says, so
/// two absent headers never compare equal, and an absent one never counts as
/// different. Foundation joins a repeated header into one comma-separated
/// value, so a repeat on either side reads as a value the other cannot equal;
/// the minted values this pins contain no comma.
///
/// Returns nil when the assertion holds, else the failure message.
public func requestHeaderSameFailure(
    name: String, values: [String?], index: Int, otherIndex: Int?, expected: Bool?
) -> String? {
    guard let expected else {
        return "requestHeaderSame \(name): expected must be a boolean"
    }
    guard let otherIndex else {
        return "requestHeaderSame \(name): otherIndex is required"
    }
    guard let first = resolveRequestIndex(index, values.count) else {
        return "requestHeaderSame \(name)[\(index)]: no request recorded at that index (\(values.count) requests)"
    }
    guard let second = resolveRequestIndex(otherIndex, values.count) else {
        return "requestHeaderSame \(name)[\(otherIndex)]: no request recorded at that index (\(values.count) requests)"
    }
    guard let a = values[first], !a.isEmpty else {
        return "requestHeaderSame: request \(first) carries no \(name)"
    }
    guard let b = values[second], !b.isEmpty else {
        return "requestHeaderSame: request \(second) carries no \(name)"
    }
    if (a == b) != expected {
        return expected
            ? "Expected \(name) on requests \(first) and \(second) to be the same, got \"\(a)\" and \"\(b)\""
            : "Expected \(name) on requests \(first) and \(second) to differ, both were \"\(a)\""
    }
    return nil
}
