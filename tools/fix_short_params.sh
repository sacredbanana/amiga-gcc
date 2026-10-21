#!/usr/bin/env bash
# fix_short_params.sh - Rewrite SFD files widening short integer types to 32-bit.
#
# Usage: ./fix_short_params.sh <src_sfd_folder> <dest_folder> [--returns]
#
# Widenings (signedness preserved, pointers untouched):
#   BYTE/SBYTE/INT8   -> LONG
#   UBYTE/UINT8       -> ULONG
#   WORD/SWORD/INT16  -> LONG
#   UWORD/UINT16      -> ULONG
#   BOOL              -> LONG

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
AWK_FILE="$SCRIPT_DIR/fix_short_params.awk"

CHECK_RETURNS=0
SRC_DIR=""
DEST_DIR=""
for arg in "$@"; do
    case "$arg" in
        --returns) CHECK_RETURNS=1 ;;
        *)
            if   [[ -z "$SRC_DIR"  ]]; then SRC_DIR="$arg"
            elif [[ -z "$DEST_DIR" ]]; then DEST_DIR="$arg"
            else echo "Error: extra argument '$arg'" >&2; exit 1
            fi
            ;;
    esac
done

[[ -n "$SRC_DIR" && -n "$DEST_DIR" ]] || {
    echo "Usage: $0 <src_sfd_folder> <dest_folder> [--returns]" >&2; exit 1; }
[[ -d "$SRC_DIR" ]] || { echo "Error: '$SRC_DIR' is not a directory." >&2; exit 1; }
[[ -f "$AWK_FILE" ]] || { echo "Error: missing $AWK_FILE" >&2; exit 1; }

mkdir -p "$DEST_DIR"

total=0; changed=0

while IFS= read -r -d '' srcfile; do
    rel="${srcfile#"$SRC_DIR"/}"
    destfile="$DEST_DIR/$rel"
    mkdir -p "$(dirname "$destfile")"

    # awk exits 10 if the file was modified, 0 otherwise.
    err=$(mktemp)
    rc=0
    awk -v CHECK_RET="$CHECK_RETURNS" -f "$AWK_FILE" "$srcfile" \
	> "$destfile" 2>"$err" || rc=$?
    n=$(cat "$err"); rm -f "$err"

    if [[ $rc -eq 10 ]]; then
        changed=$((changed+1))
	printf 'UPDATED: %-30s %s method(s)\n' "$rel" "${n:-0}"
    elif [[ $rc -ne 0 ]]; then
	echo "Error processing $srcfile (awk rc=$rc)" >&2; exit 1
    fi
    total=$((total+1))
done < <(find "$SRC_DIR" -type f -name '*.sfd' -print0)

echo "----"
echo "Processed: $total   Widened: $changed   Output: $DEST_DIR"
