#!/bin/bash
# check-go-generated-drift.sh
#
# Verifies that the committed generated Go client is current by regenerating
# and diffing against the committed file:
#   go/pkg/generated/client.gen.go  (oapi-codegen output, AFTER the
#                                    emit-go-deprecated-aliases.sh,
#                                    emit-go-legacy-enum-constants.sh,
#                                    normalize-go-deprecation-godoc.sh and
#                                    normalize-go-error-response-parsing.sh passes)
#
# This is a freshness gate: it re-runs the generation pipeline (oapi-codegen +
# normalization) and asserts the committed output matches. It is distinct from
# check-service-drift.sh, which is an operation-level coverage check of the
# service wrappers.
#
# Non-mutating: oapi-codegen honors the `output:` path in its config and ignores
# -o, so generation is redirected by writing a throwaway config whose `output:`
# points at a temp file. The committed working tree is never touched, so this is
# safe to run concurrently with other `make check` targets (including under
# `make -j`). The generator embeds no timestamp; the comparison is verbatim.
#
# Exit codes:
#   0 = No drift detected
#   1 = Drift detected

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

GO_DIR="$ROOT_DIR/go"
GENERATED_FILE="$GO_DIR/pkg/generated/client.gen.go"

TMPDIR_BASE=$(mktemp -d)
trap 'rm -rf "$TMPDIR_BASE"' EXIT

REGEN="$TMPDIR_BASE/client.gen.go"
TMP_CONFIG="$TMPDIR_BASE/oapi-codegen.yaml"
# Separate log per phase so a later failure never clobbers earlier diagnostics.
GEN_LOG="$TMPDIR_BASE/oapi-codegen.log"
NORM_LOG="$TMPDIR_BASE/normalize.log"

# Copy the committed config, overriding only the top-level `output:` line to an
# absolute temp path. The match tolerates leading/trailing whitespace so a
# reformat of oapi-codegen.yaml doesn't silently slip through; `output-options:`
# (a different key) is left untouched, and the user-template paths stay relative
# and resolve against the go/ working dir.
sed -E "s#^[[:space:]]*output:[[:space:]]*.*#output: $REGEN#" "$GO_DIR/oapi-codegen.yaml" > "$TMP_CONFIG"

# Assert the override actually took effect. If the substitution missed (e.g. the
# config was reformatted in a way this pattern doesn't match), the temp config
# would keep the committed relative `output:` path and oapi-codegen would write
# into the working tree — silently breaking the non-mutating guarantee AND making
# the diff compare the committed file against itself. Fail loudly instead.
if ! grep -qF "output: $REGEN" "$TMP_CONFIG"; then
  echo "ERROR: could not redirect oapi-codegen output to a temp path." >&2
  echo "       Unexpected 'output:' format in go/oapi-codegen.yaml." >&2
  exit 1
fi

echo "==> Regenerating Go client into a temp directory (non-mutating)..."
# Run from go/ so the relative user-template paths in the config resolve.
# Through the open-enum collapse, as go/generate.go runs it (SPEC.md §10, Open Enums).
if ! (cd "$GO_DIR" && ../scripts/go-oapi-codegen "$TMP_CONFIG" ../openapi.json) > "$GEN_LOG" 2>&1; then
  echo "ERROR: oapi-codegen failed:" >&2
  cat "$GEN_LOG" >&2
  exit 1
fi

# The temp output must exist — its absence would mean oapi-codegen wrote
# somewhere else (e.g. the committed tree), which must never happen.
if [ ! -f "$REGEN" ]; then
  echo "ERROR: oapi-codegen did not write the expected temp output ($REGEN)." >&2
  exit 1
fi

# Apply the same passes the committed file receives, in generate.go's order.
if ! "$SCRIPT_DIR/emit-go-deprecated-aliases.sh" "$ROOT_DIR/openapi.json" "$REGEN" > "$NORM_LOG" 2>&1; then
  echo "ERROR: deprecated-alias pass failed:" >&2
  cat "$NORM_LOG" >&2
  exit 1
fi
if ! "$SCRIPT_DIR/emit-go-legacy-enum-constants.sh" "$GO_DIR/legacy-enum-constants.tsv" "$REGEN" >> "$NORM_LOG" 2>&1; then
  echo "ERROR: legacy enum constant pass failed:" >&2
  cat "$NORM_LOG" >&2
  exit 1
fi
if ! "$SCRIPT_DIR/normalize-go-deprecation-godoc.sh" "$REGEN" >> "$NORM_LOG" 2>&1; then
  echo "ERROR: normalization failed:" >&2
  cat "$NORM_LOG" >&2
  exit 1
fi
if ! "$SCRIPT_DIR/normalize-go-error-response-parsing.sh" "$REGEN" >> "$NORM_LOG" 2>&1; then
  echo "ERROR: normalization failed:" >&2
  cat "$NORM_LOG" >&2
  exit 1
fi

echo ""
if ! diff -q "$GENERATED_FILE" "$REGEN" > /dev/null; then
  echo "ERROR: Generated Go client is out of date."
  echo "Run 'make -C go generate' and commit."
  diff "$GENERATED_FILE" "$REGEN" | head -40 || true
  exit 1
fi

echo "No drift detected."
exit 0
