# Third-party OpenAPI consumers

`openapi.json` is meant to be read by more than this repo's seven generators.
`run` generates code from it with mainstream third-party generators, at the
versions pinned here, and compiles the result, failing on any generation or
compile error. CI runs it as two jobs in `.github/workflows/test.yml`
(`openapi-consumers-jvm`, `openapi-consumers-swift`); locally:

```
make openapi-consumers                 # all four
openapi-consumers/run swift go         # some
openapi-consumers/run kotlin --spec /tmp/other.json
```

| Tool | Version | Pinned in | Output checked by |
|------|---------|-----------|-------------------|
| swift-openapi-generator (types; types + client) | 1.14.4, runtime 1.13.4 | `swift/Package.swift`, `swift/Package.resolved` | `swift build`, `swift test` |
| fabrikt (HTTP models, Jackson and kotlinx.serialization) | 29.3.0 | `versions.env`, `checksums.sha256` | `compileKotlin` |
| openapi-generator `typescript-fetch` | 7.28.0 | `versions.env`, `checksums.sha256` | `tsc --strict` |
| openapi-generator `go` | 7.28.0 | `versions.env`, `checksums.sha256` | `go build`, `go vet` |

The jars come from Maven Central into `.work/cache` and are refused unless
their sha256 matches `checksums.sha256`, whether just downloaded or already
there. CI keeps `.work/cache` in an `actions/cache` entry keyed on
`versions.env` and `checksums.sha256`, so a run with the entry restored makes
no request for them. Generated code lands in `.work/`,
`swift/Sources/*` and `kotlin/*/src/main`, all gitignored.

## What it proves

- Each tool accepts the document: no generation error.
- What each generates compiles, under the strictest common settings.
- An open enum decodes a value the document does not list
  (`swift/Tests/TypesTests`): Basecamp adds enum values in compatible
  releases, and a closed `enum` in the document would make a generated client
  throw on the first one (SPEC.md §10, Open Enums). The Swift generator is the
  strictest decoder of the four, and the tests check both its known case and
  its raw-string fallback. fabrikt types an open enum as `String`;
  openapi-generator wraps the raw string (Go `struct { String *string }`,
  TypeScript an empty interface), so those compile and pass values through but
  give a caller no typed known cases.

It proves nothing about request building or any one endpoint's behavior.

## The document's shape for these tools

- Open enums are `anyOf [{type: string, enum: [known]}, {type: string}]` with
  `x-basecamp-open-enum: true`. This repo's generators read them back as one
  enum through a collapse step that meets `open-enum-collapse.json`;
  `open-enum-readers.json` names every file that reads an `enum` key and
  how it sees this form, and `make check-open-enum-readers` keeps that list
  whole.
- Binary payloads are `contentEncoding: binary`. `byte` is not an RFC 2045
  encoding, and swift-openapi-generator's parser refuses it.

Known warnings, not failures: swift-openapi-generator reports the
`nullable: true` members `scripts/enhance-openapi-go-types.sh` writes (an
OpenAPI 3.0 keyword, which it translates), and `{"type": "null"}` in an
`anyOf`, which it skips while still decoding `null`.

## Bumping a tool

Change the version in `versions.env` and its line in `checksums.sha256` together (Swift: the
`exact:` versions in `Package.swift`, then `swift package resolve`), run
it, and say in the PR what changed in the output.
