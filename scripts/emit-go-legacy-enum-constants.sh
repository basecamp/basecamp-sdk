#!/usr/bin/env bash
#
# emit-go-legacy-enum-constants.sh — re-emit enum constant spellings an earlier
# release shipped, as deprecated aliases of their prefixed replacements.
#
# go/oapi-codegen.yaml sets always-prefix-enum-values, so every enum constant is
# <Type><Value> (FirstWeekDayFriday). Before it, oapi-codegen prefixed only on a
# collision, and FirstWeekDay's values shipped bare (Friday). Each line of
# go/legacy-enum-constants.tsv names one such spelling and its replacement; this
# pass appends
#
#     // Friday is the former spelling of FirstWeekDayFriday.
#     //
#     // Deprecated: use FirstWeekDayFriday.
#     const Friday = FirstWeekDayFriday
#
# to the generated file. A typed constant's alias keeps its type, so
# generated.Friday is still a FirstWeekDay. Idempotent, and it refuses (before
# writing anything) a replacement the file does not declare or a legacy name the
# generator already declares for something else.
#
# Usage: emit-go-legacy-enum-constants.sh <legacy-enum-constants.tsv> <file.go>
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 <legacy-enum-constants.tsv> <file.go>" >&2
    exit 1
fi
list=$1
file=$2
for f in "$list" "$file"; do
    if [[ ! -f "$f" ]]; then
        echo "Error: file not found: $f" >&2
        exit 1
    fi
done

entries=$(grep -Ev '^[[:space:]]*(#|$)' "$list" || true)
[[ -z "$entries" ]] && exit 0

declared() { # name -> 0 when the file declares it as a constant in a block or alone
    grep -Eq "^(const )?[[:space:]]*$1[[:space:]]+([A-Za-z0-9_.]+[[:space:]]*)?=" "$file"
}

while IFS=$'\t' read -r legacy replacement _; do
    if [[ ! "$legacy" =~ ^[A-Z][A-Za-z0-9_]*$ || ! "$replacement" =~ ^[A-Z][A-Za-z0-9_]*$ ]]; then
        echo "Error: $list: malformed line for '$legacy' -> '$replacement'" >&2
        exit 1
    fi
    if grep -Eq "^const $legacy = $replacement$" "$file"; then
        continue # already emitted (idempotent)
    fi
    if declared "$legacy"; then
        echo "Error: legacy enum constant $legacy collides with a declaration in $file" >&2
        exit 1
    fi
    if ! declared "$replacement"; then
        echo "Error: legacy enum constant $legacy: replacement $replacement is not declared in $file" >&2
        exit 1
    fi
done <<< "$entries"

while IFS=$'\t' read -r legacy replacement _; do
    if grep -Eq "^const $legacy = $replacement$" "$file"; then
        continue
    fi
    {
        echo ""
        echo "// $legacy is the former spelling of $replacement."
        echo "//"
        echo "// Deprecated: use $replacement."
        echo "const $legacy = $replacement"
    } >> "$file"
done <<< "$entries"
