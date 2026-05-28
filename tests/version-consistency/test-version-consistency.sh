#!/usr/bin/env bash
#
# Asserts that every file declared in .version-bump.json reports the same
# version at its declared field. Catches release drift before it ships.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
CONFIG="$REPO_ROOT/.version-bump.json"

FAILURES=0

pass() {
    echo "  [PASS] $1"
}

fail() {
    echo "  [FAIL] $1"
    FAILURES=$((FAILURES + 1))
}

# Convert a dotted field path ("plugins.0.version") to a jq path
# (".plugins[0].version"). Matches the convention in scripts/bump-version.sh.
to_jq_path() {
    echo "$1" | sed -E 's/\.([0-9]+)/[\1]/g' | sed 's/^/./' | sed 's/\.\././g'
}

if [[ ! -f "$CONFIG" ]]; then
    echo "error: $CONFIG not found" >&2
    exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
    echo "error: jq is required" >&2
    exit 1
fi

echo "=== Test: Version consistency across declared manifests ==="
echo ""

declared=$(jq -r '.files[] | "\(.path)\t\(.field)"' "$CONFIG")

reference_version=""
reference_path=""

while IFS=$'\t' read -r path field; do
    full_path="$REPO_ROOT/$path"
    if [[ ! -f "$full_path" ]]; then
        fail "declared file missing: $path"
        continue
    fi

    jq_path=$(to_jq_path "$field")
    version=$(jq -r "$jq_path" "$full_path")

    if [[ -z "$version" || "$version" == "null" ]]; then
        fail "no version at $path:$field"
        continue
    fi

    if [[ -z "$reference_version" ]]; then
        reference_version="$version"
        reference_path="$path"
        pass "$path:$field = $version (reference)"
        continue
    fi

    if [[ "$version" == "$reference_version" ]]; then
        pass "$path:$field = $version"
    else
        fail "$path:$field = $version (expected $reference_version from $reference_path)"
    fi
done <<< "$declared"

echo ""
if [[ $FAILURES -ne 0 ]]; then
    echo "FAILED: $FAILURES check(s) failed."
    exit 1
fi
echo "PASS"
