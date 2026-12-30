#!/usr/bin/env bash
#
# Re-apply all out-of-tree FroggerPro build fixes.
# Run this once after every `repo sync`, from anywhere:
#     ./patches/apply-patches.sh
#
# Idempotent: patches already applied are skipped; patches that no longer
# fit the source (upstream changed) are reported, not force-applied.

set -euo pipefail

# Source root = parent of this script's directory.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$SRC_ROOT"

shopt -s nullglob
patches=("$SCRIPT_DIR"/*.patch)
if [ ${#patches[@]} -eq 0 ]; then
    echo "No .patch files in $SCRIPT_DIR"
    exit 0
fi

# Patches with pictures or fonts need git; patch(1) cannot write binary files.
try() { # try <patch file> [--reverse] [--dry-run]
    local f="$1"; shift
    if grep -q '^GIT binary patch' "$f"; then
        local a=()
        for o in "$@"; do case "$o" in --dry-run) a+=(--check) ;; --reverse) a+=(--reverse) ;; esac; done
        GIT_CEILING_DIRECTORIES="$SRC_ROOT/.." git apply -p1 "${a[@]}" "$f"
    else
        case " $* " in *" --reverse "*) set -- "$@" --force ;; *) set -- "$@" --forward ;; esac
        patch -p1 "$@" <"$f"
    fi
}

applied=0 skipped=0 failed=0
for p in "${patches[@]}"; do
    name="$(basename "$p")"
    # Already applied? (reverse patch would apply cleanly)
    if try "$p" --reverse --dry-run >/dev/null 2>&1; then
        echo "SKIP (already applied): $name"
        skipped=$((skipped+1))
        continue
    fi
    # Applies cleanly forward?
    if try "$p" --dry-run >/dev/null 2>&1; then
        try "$p" >/dev/null
        echo "APPLIED: $name"
        applied=$((applied+1))
    else
        echo "FAILED  (context mismatch — upstream changed, patch needs review): $name"
        failed=$((failed+1))
    fi
done

echo
echo "Summary: $applied applied, $skipped skipped, $failed failed."
[ "$failed" -eq 0 ]
