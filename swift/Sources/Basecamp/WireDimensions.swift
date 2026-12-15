// Pixel dimensions: a computed width or height read as the integer it is.

extension KeyedDecodingContainer {
    /// An optional pixel dimension (SPEC §10, "Nullable Numeric Dimensions"):
    /// absent or `null` is nil.
    ///
    /// Basecamp computes a video's size in floating point, so an integer can
    /// arrive a few ulps off (`752.0000000000001`). `Int32`'s own decoding
    /// refuses that, and one refused dimension fails the whole response. A number
    /// within `1e-6` of an integer (Go's `types.FlexIntTolerance`) is that
    /// integer. A real fraction (`1024.5`) and a value outside `Int32` are still
    /// refused.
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
        let rounded = number.rounded()
        guard abs(number - rounded) <= 1e-6, let dimension = Int32(exactly: rounded) else {
            throw DecodingError.dataCorruptedError(
                forKey: key, in: self, debugDescription: "Expected a whole number of pixels, got \(number)")
        }
        return dimension
    }
}
