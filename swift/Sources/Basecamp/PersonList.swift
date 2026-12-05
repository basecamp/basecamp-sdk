import Foundation

/// A generated model the reference decodes as a person: its id is a required
/// ``FlexibleInt`` (`generated.Person.Id` is `types.FlexibleInt64`).
///
/// The generator emits the conformance. ``zero`` is Go's zero struct — id `0`,
/// every other required member at its zero value — which is what
/// `encoding/json` leaves for a `null` element of a `[]Person`.
package protocol ZeroPerson: Decodable {
    static var zero: Self { get }
}

extension KeyedDecodingContainer {
    /// Reads a list of people the way the reference does: a `null` element is
    /// the zero person rather than a failed read, so a merge-safe write that
    /// reads the list back sends `0` for it, as Go's does.
    ///
    /// Only the element is lenient. An element that is not an object still
    /// fails, and so does an element whose id is an explicit `null`. The
    /// generator emits this for exactly the members whose element type is a
    /// person; a person shape whose id is a plain `int64` in Go keeps the strict
    /// synthesized decode.
    package func decodePeople<P: ZeroPerson>(_ type: [P].Type, forKey key: Key) throws -> [P] {
        try decode([P?].self, forKey: key).map { $0 ?? P.zero }
    }

    /// ``decodePeople(_:forKey:)`` for an optional list: an absent key or a
    /// `null` list is `nil`.
    package func decodePeopleIfPresent<P: ZeroPerson>(_ type: [P].Type, forKey key: Key) throws -> [P]? {
        try decodeIfPresent([P?].self, forKey: key)?.map { $0 ?? P.zero }
    }

    /// Reads a person's id and its `system_label` in one pass over the person.
    ///
    /// BC3 names a system actor (LocalPerson: `"basecamp"`, `"campfire"`) by a
    /// non-numeric string where the id belongs. The id reads as `0`
    /// (``FlexibleInt``), and on an object carrying `personable_type` the
    /// string is kept as `system_label` (`coercePersonID`,
    /// `go/pkg/basecamp/normalize.go:40-68`). This SDK used to get that label
    /// by parsing every response body that mentioned `personable_type` with
    /// `JSONSerialization`, rewriting it (`BaseService.normalizePersonIds`),
    /// and serializing it again for the real decode. The person's own decoder
    /// does it here instead, so a body is decoded once, and anyone decoding a
    /// stored body onto the model with `BaseService.decoder` gets the person
    /// the SDK returned.
    ///
    /// The normalizer's rule, exactly, and tested against it row for row
    /// (`PersonIdDecodeTests`):
    ///
    /// - An absent id is `0` with the body's label; a present `null` fails, as
    ///   it always has (``FlexibleInt``).
    /// - A sentinel id on an object whose `personable_type` KEY is present —
    ///   any value, `null` included — is labelled with the id's own text, and
    ///   the body's `system_label` is never read, so the wire cannot choose the
    ///   label and a wrong-typed one cannot fail the read.
    /// - Otherwise `system_label` reads as a string, `null` or absent.
    ///
    /// Reach is the generated person (`isPersonSchema` in the generator). The
    /// normalizer reached any object with `personable_type`, whatever it
    /// decoded into; why the person is the reference's boundary is SPEC.md
    /// "Person Ids Off the Wire".
    package func decodePersonID(id idKey: Key, systemLabel labelKey: Key, personableType typeKey: Key) throws -> (id: FlexibleInt, systemLabel: String?) {
        if contains(idKey) {
            let wire = try decode(PersonIDWire.self, forKey: idKey)
            if let sentinel = wire.sentinel, contains(typeKey) {
                return (FlexibleInt(wire.value), sentinel)
            }
            return (FlexibleInt(wire.value), try decodeIfPresent(String.self, forKey: labelKey))
        }
        return (FlexibleInt(0), try decodeIfPresent(String.self, forKey: labelKey))
    }
}

/// A person id as ``FlexibleInt`` reads it, keeping the sentinel's text.
private struct PersonIDWire: Decodable {
    let value: Int
    let sentinel: String?

    init(from decoder: Decoder) throws {
        (value, sentinel) = try FlexibleInt.read(from: decoder)
    }
}
