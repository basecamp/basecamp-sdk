//! MD5, fed incrementally, for the `Content-MD5` header (RFC 1864) an upload's PUT
//! carries (SPEC §18 "Attachment Uploads"): the `md-5` crate, which shares the
//! `digest` crate `sha2` already brings, plus the base64 the header spells it in, written
//! here because the `base64` dependency is only compiled with the `oauth` feature.

use ::md5::Digest as _;

/// An MD5 digest in progress, fed in pieces so a file or stream is never held whole.
pub(crate) struct Md5(::md5::Md5);

impl Md5 {
    pub(crate) fn new() -> Md5 {
        Md5(::md5::Md5::new())
    }

    /// Feeds the next bytes, in any size of piece.
    pub(crate) fn update(&mut self, input: &[u8]) {
        self.0.update(input);
    }

    /// The 16-byte digest.
    pub(crate) fn finish(self) -> [u8; 16] {
        self.0.finalize().into()
    }
}

/// The `Content-MD5` value for a digest (RFC 1864): its standard base64, padded.
pub(crate) fn content_md5(digest: &[u8; 16]) -> String {
    const ALPHABET: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut encoded = String::with_capacity(24);
    for group in digest.chunks(3) {
        let bytes = [
            group[0],
            group.get(1).copied().unwrap_or(0),
            group.get(2).copied().unwrap_or(0),
        ];
        let bits = u32::from_be_bytes([0, bytes[0], bytes[1], bytes[2]]);
        for position in 0..4 {
            if position <= group.len() {
                let sextet = (bits >> (18 - 6 * position)) & 0x3f;
                encoded.push(char::from(ALPHABET[sextet as usize]));
            } else {
                encoded.push('=');
            }
        }
    }
    encoded
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used, clippy::expect_used)]

    use super::*;
    use serde_json::Value;

    fn digest_of(pieces: &[&[u8]]) -> String {
        let mut md5 = Md5::new();
        for piece in pieces {
            md5.update(piece);
        }
        content_md5(&md5.finish())
    }

    /// Every case of the shared vectors, three ways: whole, a byte at a time, and in
    /// uneven pieces (7 bytes, then 64, then the rest) that straddle block boundaries.
    #[test]
    fn matches_the_shared_vectors_however_the_input_is_fed() {
        let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../../conformance/vectors/content-md5.json");
        let text = std::fs::read_to_string(&path)
            .unwrap_or_else(|error| panic!("{}: {error}", path.display()));
        let vectors: Value = serde_json::from_str(&text).unwrap();
        let cases = vectors["cases"].as_array().expect("cases");
        assert!(!cases.is_empty());
        for case in cases {
            let name = case["name"].as_str().expect("name");
            let input: Vec<u8> = if let Some(text) = case["utf8"].as_str() {
                text.as_bytes().to_vec()
            } else {
                let repeat = &case["repeat"];
                let byte = repeat["byte"].as_str().expect("repeat byte").as_bytes();
                assert_eq!(byte.len(), 1, "{name}");
                let count = usize::try_from(repeat["count"].as_u64().expect("count")).unwrap();
                vec![byte[0]; count]
            };
            let expected = case["contentMD5"].as_str().expect("contentMD5");

            assert_eq!(digest_of(&[&input]), expected, "{name}: whole");

            let mut md5 = Md5::new();
            for byte in &input {
                md5.update(std::slice::from_ref(byte));
            }
            assert_eq!(content_md5(&md5.finish()), expected, "{name}: byte by byte");

            let first = input.len().min(7);
            let second = input.len().min(7 + 64);
            assert_eq!(
                digest_of(&[&input[..first], &input[first..second], &input[second..]]),
                expected,
                "{name}: uneven pieces"
            );
        }
    }

    #[test]
    fn empty_pieces_change_nothing() {
        assert_eq!(digest_of(&[b"", b"abc", b""]), digest_of(&[b"abc"]));
    }
}
