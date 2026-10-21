# fix_short_params.awk - widen short integer types in SFD signature lines.
# Input : SFD file
# Output: rewritten SFD on stdout
# Exit  : 10 if any line changed, 0 otherwise

function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }

function split_args(s, parts,    n, i, c, depth, cur) {
    n = 0; depth = 0; cur = ""
    for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "(") { depth++; cur = cur c }
        else if (c == ")") { depth--; cur = cur c }
        else if (c == "," && depth == 0) { parts[++n] = cur; cur = "" }
        else cur = cur c
    }
    parts[++n] = cur
    return n
}

function pendant_of(t) {
    if (t == "BYTE"  || t == "SBYTE" || t == "INT8")  return "LONG"
    if (t == "UBYTE" || t == "UINT8")                 return "ULONG"
    if (t == "WORD"  || t == "SWORD" || t == "INT16") return "LONG"
    if (t == "UWORD" || t == "UINT16")                return "ULONG"
    if (t == "BOOL")                                  return "LONG"
    return ""
}

function base_word(s,    t) {
    t = s
    gsub(/\b(CONST|const|struct|union|enum|volatile|unsigned|signed)\b/, "", t)
    gsub(/[ \t]+/, " ", t)
    return trim(t)
}

function swap_base(type_part, classified, pendant,    n, toks, i, out) {
    n = split(type_part, toks, /[ \t]+/)
    out = ""
    for (i = 1; i <= n; i++) {
        if (toks[i] == classified) toks[i] = pendant
        out = out (i > 1 ? " " : "") toks[i]
    }
    return out
}

function widen_arg(a,    lead, trail, t, n, toks, i, name_part, type_part,
                        has_star, classified, pendant, newtype) {
    t = a
    if (t ~ /^[ \t]*\.\.\.[ \t]*$/ || trim(t) == "") return a

    lead = ""
    if (match(t, /^[ \t]+/))  { lead  = substr(t, 1, RLENGTH); t = substr(t, RLENGTH + 1) }
    trail = ""
    if (match(t, /[ \t]+$/))  { trail = substr(t, RSTART);    t = substr(t, 1, RSTART - 1) }
    if (trim(t) == "") return a

    n = split(t, toks, /[ \t]+/)
    if (n < 2) return a

    name_part = toks[n]
    type_part = ""
    for (i = 1; i < n; i++) type_part = type_part (i > 1 ? " " : "") toks[i]

    has_star = (index(type_part, "*") > 0) || (substr(name_part, 1, 1) == "*")
    if (has_star) return a

    classified = base_word(type_part)
    pendant = pendant_of(classified)
    if (pendant == "") return a

    newtype = swap_base(type_part, classified, pendant)
    CHANGED = 1; COUNT++
    return lead newtype " " name_part trail
}

function widen_rettype(r,    classified, pendant, newtype) {
    classified = base_word(r)
    pendant = pendant_of(classified)
    if (pendant == "") return r
    newtype = swap_base(r, classified, pendant)
    CHANGED = 1; COUNT++
    return newtype
}

BEGIN { CHANGED = 0; COUNT = 0 }

{
    line = $0
    newline = line

    # Signature line: "<rettype...> Name(args) [ws] (regs)" at end of line.
    # Note: real SFDs put a space between ") " and "(", so use [ \t]* between them.
    if (match(line, /\([^()]*\)[ \t]*\([^()]*\)[ \t]*$/)) {
        sig_start = RSTART
        sig_len   = RLENGTH
        sig  = substr(line, sig_start, sig_len)
        pre  = substr(line, 1, sig_start - 1)
        post = substr(line, sig_start + sig_len)

        p1 = index(sig, "(")
        header = trim(substr(sig, 1, p1 - 1))
        rest   = substr(sig, p1 + 1)     # "args) [ws] (regs)"

        # Find ")(" possibly with whitespace between them.
        if (match(rest, /\)[ \t]*\(/)) {
            bstart = RSTART
            args_part = substr(rest, 1, bstart - 1)
            regs_part = substr(rest, bstart + 1)   # starts at "(", includes "(regs)"

            hn = split(header, htoks, /[ \t]+/)
            fname = htoks[hn]
            rettype = ""
            for (i = 1; i < hn; i++) rettype = rettype (i > 1 ? " " : "") htoks[i]
            newrettype = rettype
            if (CHECK_RET == "1" && rettype != "")
                newrettype = widen_rettype(rettype)

            na = split_args(args_part, parts)
            newargs = ""
            for (i = 1; i <= na; i++)
                newargs = newargs (i > 1 ? "," : "") widen_arg(parts[i])

            if (newrettype != rettype || newargs != args_part) {
                newheader = (newrettype == "" ? "" : newrettype " ") fname
                newline = pre newheader "(" newargs ")" regs_part post
            }
        }
    }

    print newline
}

END {
    if (COUNT > 0) print COUNT > "/dev/stderr"
    exit (CHANGED ? 10 : 0)
}
