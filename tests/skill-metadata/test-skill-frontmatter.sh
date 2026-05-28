#!/usr/bin/env bash
#
# Validates every skills/*/SKILL.md frontmatter block:
#   - Opens and closes with --- delimiters
#   - Has a name field that matches the parent directory
#   - Has a non-empty description field
#   - No two skills share a name
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SKILLS_DIR="$REPO_ROOT/skills"

FAILURES=0

pass() {
    echo "  [PASS] $1"
}

fail() {
    echo "  [FAIL] $1"
    FAILURES=$((FAILURES + 1))
}

# Extract the value of a top-level YAML key inside the frontmatter block.
# Strips surrounding quotes and trims whitespace. Returns empty on miss.
extract_field() {
    local file="$1" key="$2"
    awk -v k="$key" '
        BEGIN { in_fm = 0; found = 0 }
        NR == 1 && /^---[[:space:]]*$/ { in_fm = 1; next }
        in_fm && /^---[[:space:]]*$/ { exit }
        in_fm {
            # Match "key:" at start of line, with optional whitespace.
            pat = "^" k "[[:space:]]*:[[:space:]]*"
            if (match($0, pat)) {
                val = substr($0, RLENGTH + 1)
                # Strip a single pair of surrounding double or single quotes.
                if (val ~ /^".*"$/) { val = substr(val, 2, length(val) - 2) }
                else if (val ~ /^'\''.*'\''$/) { val = substr(val, 2, length(val) - 2) }
                print val
                found = 1
                exit
            }
        }
    ' "$file"
}

has_frontmatter() {
    local file="$1"
    # First line must be ---, and there must be a closing --- after it.
    [[ "$(head -n 1 "$file")" == "---" ]] || return 1
    tail -n +2 "$file" | grep -q '^---[[:space:]]*$' || return 1
    return 0
}

echo "=== Test: Skill frontmatter validation ==="
echo ""

declare -A seen_names
skill_count=0

while IFS= read -r skill_md; do
    skill_count=$((skill_count + 1))
    rel="${skill_md#$REPO_ROOT/}"
    dir_name="$(basename "$(dirname "$skill_md")")"

    if ! has_frontmatter "$skill_md"; then
        fail "$rel: missing or malformed frontmatter (need --- ... --- at top)"
        continue
    fi

    name="$(extract_field "$skill_md" name)"
    description="$(extract_field "$skill_md" description)"

    if [[ -z "$name" ]]; then
        fail "$rel: missing 'name' field"
    elif [[ "$name" != "$dir_name" ]]; then
        fail "$rel: name '$name' does not match directory '$dir_name'"
    else
        pass "$rel: name matches directory"
    fi

    if [[ -z "$description" ]]; then
        fail "$rel: missing or empty 'description' field"
    else
        pass "$rel: description present"
    fi

    if [[ -n "$name" ]]; then
        if [[ -n "${seen_names[$name]:-}" ]]; then
            fail "$rel: duplicate name '$name' (also in ${seen_names[$name]})"
        else
            seen_names[$name]="$rel"
        fi
    fi
done < <(find "$SKILLS_DIR" -mindepth 2 -maxdepth 2 -name "SKILL.md" | sort)

echo ""
echo "Checked $skill_count skill(s)."

if [[ $FAILURES -ne 0 ]]; then
    echo "FAILED: $FAILURES check(s) failed."
    exit 1
fi
echo "PASS"
