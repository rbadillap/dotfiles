# First input: resolved declarations. Second: a snapshot of tiles.
# Emit a private candidate on stdout. Only validated shortcut names and
# line numbers may reach the change log or diagnostics.
function reject(message) {
    failed = 1
    print message > error
    exit 1
}

# A key comes last, just as in windows.lua. Modifier order is immaterial.
function identity(combo, native,    parts, n, key, i, mod, seen) {
    n = split(combo, parts, /[+]/)
    key = parts[n]
    if (n < 2 || key !~ /^(left|right|down|up|return|enter|space|[a-z])$/) return ""
    for (i = 1; i < n; i++) {
        mod = parts[i]
        # A manual shortcut can use the native modifier strings directly.
        if (native && mod == "alt") mod = "opt"
        if (mod !~ /^(cmd|opt|shift|ctrl)$/ || seen[mod]++) return ""
    }
    return (seen["cmd"] " " seen["opt"] " " seen["shift"] " " seen["ctrl"] " " (key == "enter" ? "return" : key))
}

function valid(lo, hi) {
    return lo ~ /^[0-9]+$/ && hi ~ /^[0-9]+$/ && lo+0 < hi+0 && hi+0 <= 100
}

FILENAME == ARGV[1] {
    id = identity($2)
    if (!id || NF != 3 || split($3, span, /-/) != 2 || !valid(span[1], span[2]))
        reject("Invalid shortcut or range in tile declarations.")
    if (id in wanted) reject("Duplicate shortcut in tile declarations.")
    wanted[id] = $1
    combo[id] = $2
    lo[id] = span[1]
    hi[id] = span[2]
    order[++count] = id
    next
}

function emit(line) {
    printf "%s%s", separator, line
    separator = ORS
}

function block(key, a, b) {
    emit("# >>> [" key "]")
    emit(key " " a " " b)
    emit("# <<< [" key "]")
}

function damaged(line) {
    reject("Check the managed block at line " line " and repair its markers or duplicate before retrying.")
}

start {
    if (FNR == start + 1) {
        if (NF != 3 || $1 != name || !valid($2, $3) || $0 != (name " " $2 " " $3)) damaged(start)
        from = $2
        to = $3
        next
    }
    if ($0 != ("# <<< [" name "]")) damaged(start)
    if (!(id in wanted) && complete) {
        print name, "obsolete", "removed" > changes
        removed = FNR
    } else if (wanted[id] == "selected" && (lo[id]+0 != from+0 || hi[id]+0 != to+0)) {
        print name, from "-" to, lo[id] "-" hi[id] > changes
        block(name, lo[id], hi[id])
    } else {
        block(name, from, to)
    }
    start = 0
    next
}

/^[[:space:]]*#[[:space:]]*(>>>|<<<)/ {
    if ($0 !~ /^# >>> \[[a-z+]+\]$/) damaged(FNR)
    name = substr($0, 8, length($0) - 8)
    id = identity(name)
    if (!id || id in owned || id in manual) damaged(FNR)
    owned[id] = start = FNR
    next
}

{
    if ($0 ~ /^[^[:space:]]+ [0-9]+ [0-9]+$/ && valid($2, $3)) {
        id = identity(tolower($1), 1)
        if (id && (id in wanted || id in owned))
            reject("Manual shortcut conflict at line " FNR ". Resolve it before retrying.")
        if (id) manual[id] = FNR
    }
    emit($0)
}

END {
    if (failed) exit 1
    if (start) damaged(start)
    for (i = 1; i <= count; i++) {
        id = order[i]
        if (wanted[id] != "selected" || id in owned) continue
        print combo[id], "missing", lo[id] "-" hi[id] > changes
        block(combo[id], lo[id], hi[id])
        newline = 1
    }
    # A preceding user line still owns its newline when the final block goes.
    if ((newline || removed == FNR) && separator != "") printf "%s", ORS
}
