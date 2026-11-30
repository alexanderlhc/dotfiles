#!/usr/bin/env bash
# Pop a menu of emojis, copy the picked one to the clipboard.
# Recently used emojis are shown first.

set -euo pipefail

# Toggle behavior: if another menu is open, close it instead of stacking.
# (if-form: a failed pkill must not trip set -e)
if "$HOME/.config/hypr/scripts/menu" --close; then exit 0; fi

DATA="$HOME/.local/share/emoji-picker/emojis.txt"
CACHE_DIR="$HOME/.cache/emoji-picker"
RECENT="$CACHE_DIR/recent"
FETCHER="$(dirname "$(readlink -f "$0")")/emoji-fetch.sh"

mkdir -p "$CACHE_DIR"
touch "$RECENT"

if [[ ! -s "$DATA" ]]; then
    if ! "$FETCHER"; then
        notify-send "Emoji picker" "Failed to fetch emoji data — check network and rerun $FETCHER" 2>/dev/null || true
        exit 1
    fi
fi

# Recent emojis first, but shown with their current line from $DATA so they
# pick up refreshed keywords; then everything else.
selection=$( awk '
    FNR == NR { line[$1] = $0; order[++n] = $1; next }
    ($1 in line) && !seen[$1]++ { print line[$1] }
    END { for (i = 1; i <= n; i++) if (!seen[order[i]]++) print line[order[i]] }
' "$DATA" "$RECENT" \
    | "$HOME/.config/hypr/scripts/menu" --dmenu --prompt Emoji --width 420 --lines 12 --matching multi-contains --insensitive )

[[ -z "$selection" ]] && exit 0

emoji=$(printf '%s' "$selection" | awk '{print $1}')
printf '%s' "$emoji" | wl-copy

{ printf '%s\n' "$selection"; cat "$RECENT" 2>/dev/null; } \
    | awk '!seen[$1]++' \
    | head -n 50 > "$RECENT.tmp" && mv "$RECENT.tmp" "$RECENT"
