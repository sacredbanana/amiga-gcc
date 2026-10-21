#!/usr/bin/env bash
# find_short_params.sh - Find SFD functions whose parameters (and optionally return type)
# use short (non-pointer) integer types.
#
# Usage: ./find_short_params.sh <sfd_folder> [--returns]
#   --returns   also flag short return types (WORD/UWORD/BYTE/UBYTE/BOOL)

set -euo pipefail

CHECK_RETURNS=0
SFD_DIR=""
for arg in "$@"; do
    case "$arg" in
        --returns) CHECK_RETURNS=1 ;;
        *) SFD_DIR="$arg" ;;
    esac
done

[[ -n "$SFD_DIR" ]] || { echo "Usage: $0 <sfd_folder> [--returns]" >&2; exit 1; }
[[ -d "$SFD_DIR" ]] || { echo "Error: '$SFD_DIR' is not a directory." >&2; exit 1; }

find "$SFD_DIR" -type f -name '*.sfd' -print0 |
while IFS= read -r -d '' file; do
    awk -v FILE="$file" -v CHECK_RET="$CHECK_RETURNS" '
    # ---- helpers ----
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }

    # Split a comma-separated argument list at depth 0
    # Returns array parts[1..n]
    function split_args(s, parts,    n, i, c, depth, cur) {
        n = 0; depth = 0; cur = ""
        for (i = 1; i <= length(s); i++) {
            c = substr(s, i, 1)
            if (c == "(") { depth++; cur = cur c }
            else if (c == ")") { depth--; cur = cur c }
            else if (c == "," && depth == 0) { parts[++n] = cur; cur = "" }
            else cur = cur c
        }
        if (trim(cur) != "") parts[++n] = cur
        return n
    }

    # Given one argument like "CONST struct BitMap * srcBitMap" or "LONG xSrc",
    # determine whether it is a short non-pointer type.
    # Return 1 if bad, 0 if ok.
    function is_short_nonptr(a,    toks, m, i, type_part, name_part, has_star, short_re) {
        a = trim(a)
        if (a == "" || a == "...") return 0
        m = split(a, toks, /[ \t]+/)
        if (m < 2) return 0
        # name is last token; type is everything before it
        name_part = toks[m]
        type_part = ""
        for (i = 1; i < m; i++) type_part = type_part (i>1 ? " " : "") toks[i]
        # pointer if any '*' in type_part OR name_part begins with '*'
        has_star = (index(type_part, "*") > 0) || (substr(name_part, 1, 1) == "*")
        if (has_star) return 0
        # strip qualifiers
        gsub(/\b(CONST|const|struct|union|enum|volatile|unsigned|signed)\b/, "", type_part)
        type_part = trim(type_part)
        # last word of type_part is the base type
        gsub(/[ \t]+/, " ", type_part)
        # exact short base types
        short_re = "^(BYTE|WORD|UBYTE|UWORD|BOOL|SBYTE|SWORD|INT8|UINT8|INT16|UINT16)$"
        if (type_part ~ short_re) return 1
        return 0
    }

    function is_short_type(t,    short_re) {
        t = trim(t)
        gsub(/\b(CONST|const|struct|union|enum|volatile|unsigned|signed)\b/, "", t)
        t = trim(t)
        short_re = "^(BYTE|WORD|UBYTE|UWORD|BOOL|SBYTE|SWORD|INT8|UINT8|INT16|UINT16)$"
        return (t ~ short_re)
    }

    # ---- main ----
    {
        line = $0
        # Match:  <rettype...> Name(args)(regs)
        if (match(line, /^[ \t]*[A-Za-z_][A-Za-z0-9_ \t*]*[ \t]+[A-Za-z_][A-Za-z0-9_]*[ \t]*\(/)) {
            # Find the function name and the two paren groups
            # Work backwards from the end: last ")" closes regs, "(" before it opens regs,
            # ")" before that closes args, "(" before that opens args.
            # Simplest: locate "(...)(...)" at end of line.
            if (match(line, /\([^()]*\)[ \t]*\([^()]*\)[ \t]*$/)) {
                paren_pair = substr(line, RSTART, RLENGTH)
                # Split into args part and regs part
                # args part is between the first "(" and the ")" just before the second "("
                p1 = index(paren_pair, "(")
                # find the ")(" boundary at depth 0 (should be simple since paren_pair has no nested)
                boundary = index(paren_pair, ")(")
                if (boundary == 0) {
                    # there might be whitespace: ") ("
                    if (match(paren_pair, /\)[ \t]+\(/)) {
                        boundary = RSTART
                        args = substr(paren_pair, p1+1, boundary-p1-1)
                    } else next
                } else {
                    args = substr(paren_pair, p1+1, boundary-p1-1)
                }

                # header before the args-paren is "<rettype> Name"
                header = substr(line, 1, RSTART-1)
                header = trim(header)
                # Name is last token, rettype is before
                hn = split(header, htoks, /[ \t]+/)
                fname = htoks[hn]
                rettype = ""
                for (i = 1; i < hn; i++) rettype = rettype (i>1?" ":"") htoks[i]

                problems = ""

                # Check return type
                if (CHECK_RET && is_short_type(rettype)) {
                    problems = problems sprintf("    RETURN: %s\n", rettype)
                }

                # Check parameters
                n = split_args(args, parts)
                for (i = 1; i <= n; i++) {
                    if (is_short_nonptr(parts[i])) {
                        problems = problems sprintf("    arg %d: %s\n", i, trim(parts[i]))
                    }
                }

                if (problems != "") {
                    printf("=== %s:%d ===\n%s\n%s\n", FILE, NR, line, problems)
                }
            }
        }
    }
    ' "$file"
done
