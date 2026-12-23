// Pixel dimensions: a computed width or height read as the integer it is.

extension KeyedDecodingContainer {
    /// An optional pixel dimension (SPEC §10, "Nullable Numeric Dimensions"):
    /// absent or `null` is nil.
    ///
    /// Basecamp serves fractional dimensions: floating-point noise on a video's
    /// size (`752.0000000000001`), a PDF page size in points (`538.125`), a
    /// scaled image (`1012.5`). `Int32`'s own decoding refuses those, and one
    /// refused dimension fails the whole response, though a dimension is only a
    /// display hint. So any number reads as the nearest integer, half away from
    /// zero as Go's `math.Round`: `538.125` is `538`, `1012.5` is `1013`. A value
    /// that rounds outside `Int32` is still refused.
    ///
    /// A value the decoder can't read as a `Double` gets `Int32`'s own reading,
    /// so nothing that decoded before fails now: `JSONDecoder` refuses `1e-400`
    /// as a `Double` and reads it as `Int32` `0`, and a decoder of your own may
    /// not widen an integer to a `Double` at all.
    package func decodeDimensionIfPresent(forKey key: Key) throws -> Int32? {
        let read: Double?
        do {
            read = try decodeIfPresent(Double.self, forKey: key)
        } catch {
            return try decodeIfPresent(Int32.self, forKey: key)
        }
        guard let number = read else { return nil }
        guard let dimension = Int32(exactly: number.rounded(.toNearestOrAwayFromZero)) else {
            throw DecodingError.dataCorruptedError(
                forKey: key, in: self, debugDescription: "Expected a number of pixels within Int32, got \(number)")
        }
        return dimension
    }
}
