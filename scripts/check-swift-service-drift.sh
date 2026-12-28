#!/bin/bash
# check-swift-service-drift.sh
#
# Verifies that the committed generated Swift artifacts are current by
# regenerating the whole Generated/ tree into a temp directory and diffing.
# Generation needs only the Swift toolchain (not macOS), so this runs on any
# platform with `swift`. It is non-mutating: the committed tree is never
# touched.
#
# Exit codes:
#   0 = No drift detected
#   1 = Drift detected
#   2 = swift toolchain not available

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

if ! command -v swift >/dev/null 2>&1; then
  echo "ERROR: swift is required for check-swift-service-drift.sh but was not found" >&2
  exit 2
fi

GENERATED_DIR="$ROOT_DIR/swift/Sources/Basecamp/Generated"
# Explicit template so this works identically under GNU and BSD/macOS mktemp.
TMP_OUT="$(mktemp -d "${TMPDIR:-/tmp}/swift-service-drift.XXXXXX")"
trap 'rm -rf "$TMP_OUT"' EXIT

echo "==> Regenerating Swift SDK into a temp directory..."
# The generator resolves --openapi/--behavior relative to its working
# directory; run from swift/ (like `make swift-generate`) but emit to an
# absolute temp path so the committed tree is untouched.
# The target table the generator writes into both manifests is generated too:
# it is rewritten into copies here and compared with the committed manifests.
mkdir -p "$TMP_OUT/Generated" "$TMP_OUT/manifests/swift"
cp "$ROOT_DIR/Package.swift" "$TMP_OUT/manifests/Package.swift"
cp "$ROOT_DIR/swift/Package.swift" "$TMP_OUT/manifests/swift/Package.swift"
(cd "$ROOT_DIR/swift" && \
  swift run BasecampGenerator \
    --openapi "$ROOT_DIR/openapi.json" \
    --behavior "$ROOT_DIR/behavior-model.json" \
    --sources "$ROOT_DIR/swift/Sources/Basecamp" \
    --manifest "$TMP_OUT/manifests/swift/Package.swift" \
    --manifest "$TMP_OUT/manifests/Package.swift" \
    --output "$TMP_OUT/Generated") > /dev/null

echo "==> Diffing against committed swift/Sources/Basecamp/Generated/ and the manifests' target tables ..."
drift=0
diff -rq "$GENERATED_DIR" "$TMP_OUT/Generated" > /dev/null || drift=1
cmp -s "$ROOT_DIR/Package.swift" "$TMP_OUT/manifests/Package.swift" || drift=1
cmp -s "$ROOT_DIR/swift/Package.swift" "$TMP_OUT/manifests/swift/Package.swift" || drift=1
"$ROOT_DIR/scripts/write-swift-size-manifest" "$TMP_OUT/manifests/Package.swift" "$TMP_OUT/manifests/Package@swift-6.2.swift"
cmp -s "$ROOT_DIR/Package@swift-6.2.swift" "$TMP_OUT/manifests/Package@swift-6.2.swift" || drift=1
if [ "$drift" -ne 0 ]; then
  echo "ERROR: Generated Swift is out of date. Run 'make swift-generate'"
  diff -rq "$GENERATED_DIR" "$TMP_OUT/Generated" || true
  diff -u "$ROOT_DIR/Package.swift" "$TMP_OUT/manifests/Package.swift" || true
  diff -u "$ROOT_DIR/swift/Package.swift" "$TMP_OUT/manifests/swift/Package.swift" || true
  diff -u "$ROOT_DIR/Package@swift-6.2.swift" "$TMP_OUT/manifests/Package@swift-6.2.swift" || true
  exit 1
fi

# The products are the contract SwiftPM consumers name, so read them from the
# manifests as SwiftPM evaluates them, not from the table: a shared-models
# target's name follows the API and must never be published, and every other
# library target must be.
echo "==> Checking each manifest's products ..."
for dir in "$ROOT_DIR" "$ROOT_DIR/swift"; do
  dump="$(cd "$dir" && swift package --scratch-path "$TMP_OUT/scratch" dump-package)"
  published="$(printf '%s' "$dump" | ruby -rjson -e 'puts JSON.parse(STDIN.read)["products"].map { |p| p["name"] }')"
  shared="$(printf '%s\n' "$published" | sed -n '/^BasecampShared/p')"
  if [ -n "$shared" ]; then
    echo "ERROR: $dir/Package.swift publishes shared-model targets as products:" >&2
    printf '%s\n' "$shared" >&2
    exit 1
  fi
  for name in BasecampSDKCore BasecampTodos BasecampMentions Basecamp BasecampDynamic; do
    if ! printf '%s\n' "$published" | grep -qx "$name"; then
      echo "ERROR: $dir/Package.swift no longer publishes $name" >&2
      exit 1
    fi
  done
done

echo "No drift detected."
exit 0
