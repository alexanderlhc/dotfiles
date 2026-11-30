#!/usr/bin/env bash
# Download and parse the Unicode emoji list into a flat <emoji>  <name> <keywords> file.
# Search keywords come from Unicode CLDR annotations (English + Danish), so e.g.
# "coffee"/"kaffe" finds ☕ even though its name is "hot beverage".
# Extra search words for gaps CLDR misses come from emoji-aliases.txt.
# Skin-tone variants (codepoints U+1F3FB..U+1F3FF) are filtered out.
# Re-run this script to refresh the cache (e.g. after a new Unicode release).

set -euo pipefail

OUT_DIR="$HOME/.local/share/emoji-picker"
OUT="$OUT_DIR/emojis.txt"
URL="${EMOJI_URL:-https://unicode.org/Public/emoji/latest/emoji-test.txt}"
CLDR_BASE="https://raw.githubusercontent.com/unicode-org/cldr/main/common"
CLDR_LANGS="${EMOJI_LANGS:-en da}"
ALIASES="$(dirname "$(readlink -f "$0")")/emoji-aliases.txt"

mkdir -p "$OUT_DIR"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fetch() {
    if ! curl -fsSL "$1" -o "$2"; then
        echo "Failed to download $1" >&2
        exit 1
    fi
}

fetch "$URL" "$tmp/emoji-test.txt"

# Keyword table: one "<emoji> <words...>" per line. Aliases first, then CLDR.
grep -v '^#' "$ALIASES" > "$tmp/keywords" || true
# annotations/ = base emojis; annotationsDerived/ = flags, ZWJ sequences, keycaps.
# type="tts" lines are the localized name (e.g. Danish), kept as search words too.
for lang in $CLDR_LANGS; do
    for set in annotations annotationsDerived; do
        fetch "$CLDR_BASE/$set/$lang.xml" "$tmp/$set-$lang.xml"
        # <annotation cp="☕">beverage | coffee | ...</annotation>
        sed -n 's|.*<annotation cp="\([^"]*\)"[^>]*>\(.*\)</annotation>.*|\1 \2|p' "$tmp/$set-$lang.xml" \
            | sed 's/ | / /g; s/&amp;/\&/g' >> "$tmp/keywords"
    done
done

# Flags: add the ISO code ("dk") and localized country names ("Danmark"), which
# CLDR keeps in main/<lang>.xml rather than in the emoji annotations.
for lang in $CLDR_LANGS; do
    fetch "$CLDR_BASE/main/$lang.xml" "$tmp/main-$lang.xml"
    sed -n 's|.*<territory type="\([A-Z][A-Z]\)"[^>]*>\([^<]*\)</territory>.*|\1 \2|p' "$tmp/main-$lang.xml" \
        | while read -r cc name; do
            flag=""
            for i in 0 1; do
                printf -v ri '\\U%08x' $(( 0x1F1E6 + $(printf '%d' "'${cc:i:1}") - 65 ))
                flag+=$(printf "$ri")
            done
            printf '%s %s %s\n' "$flag" "${cc,,}" "$name"
        done >> "$tmp/keywords"
done
# CLDR writes ↑↑↑ for "inherit from parent locale"; not a search word.
sed -i "s/ ↑↑↑//g" "$tmp/keywords"

# LC_ALL=C: byte-wise, so the U+FE0F variation selector (EF B8 8F) can be stripped
# from keys — CLDR omits it, emoji-test.txt includes it.
LC_ALL=C awk '
function key(e) { gsub(/\357\270\217/, "", e); return e }
FNR == NR {
    if (NF < 2) next
    k = key($1)
    $1 = ""
    kw[k] = kw[k] $0
    next
}
/; fully-qualified/ {
    codepoints = $0
    sub(/;.*/, "", codepoints)
    if (codepoints ~ /1F3F[B-F]/) next

    n = index($0, "#")
    if (n == 0) next
    rest = substr($0, n + 2)

    split(rest, a, " ")
    emoji = a[1]
    name = a[3]
    for (i = 4; a[i] != ""; i++) name = name " " a[i]
    if (emoji == "" || name == "") next

    # Append keywords not already in the line, each word once.
    line = emoji "  " name
    split("", have)
    nn = split(tolower(name), w, " ")
    for (i = 1; i <= nn; i++) have[w[i]] = 1
    nk = split(kw[key(emoji)], w, " ")
    for (i = 1; i <= nk; i++) {
        lw = tolower(w[i])
        if (lw in have) continue
        have[lw] = 1
        line = line " " w[i]
    }
    print line
}
' "$tmp/keywords" "$tmp/emoji-test.txt" > "$OUT"

count=$(wc -l < "$OUT")
echo "Wrote $count emojis to $OUT" >&2
