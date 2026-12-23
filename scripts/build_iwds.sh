#!/bin/bash
source "$(dirname "$0")/.cod4env"

# Cleanup
cd "$MOD"
rm -fv _images.iwd
rm -fv _sounds.iwd
rm -fv _weapons.iwd

# SR
cd "$SR/assets"
7z a -r -tzip "$MOD/_images.iwd" "images/*"
7z a -r -tzip "$MOD/_sounds.iwd" "sound/*"
7z a -r -tzip "$MOD/_weapons.iwd" "weapons/*"

# IWDs
cd "$MOD/assets"
7z a -r -tzip "$MOD/_images.iwd" "images/*"
7z a -r -tzip "$MOD/_sounds.iwd" "sound/*"
7z a -r -tzip "$MOD/_weapons.iwd" "weapons/*"

# Sounds stored whole in the fastfiles: the game never opens their files.
# The second list is from build_zones.sh.
LISTS="$GAME/zone_source/english/assetlist"
UNUSED=$(mktemp)
cat "$LISTS/mod.csv" "$LISTS/sr_localized_common_mp.csv" | tr -d '\r' | sed -n 's#^loaded_sound,\([^,]\)#sound/\1#p' | tr / '\\' > "$UNUSED"
7z d "$MOD/_sounds.iwd" "@$(cygpath -w "$UNUSED" 2>/dev/null || echo "$UNUSED")"

# Compared as text: a checksum like 0E968100 is also a number.
# Pictures every player has: same name and content as in the game's own archives, where the last one wins
pictures()
{
	7z l -slt "$1" "images/*" | tr -d '\r' | awk -F ' = ' '/^Path/ { path = tolower($2) } /^CRC/ && $2 != "" { print path "\t" $2 }'
}
for iwd in "$GAME"/main/iw_[0-9][0-9].iwd; do
	pictures "$iwd"
done > "$UNUSED.stock"
pictures "$MOD/_images.iwd" | awk -F '\t' 'NR == FNR { crc[$1] = $2; next } crc[$1] "" == $2 "" { print $1 }' "$UNUSED.stock" - > "$UNUSED"
7z d "$MOD/_images.iwd" "@$(cygpath -w "$UNUSED" 2>/dev/null || echo "$UNUSED")"

# Files nothing uses
tr -d '\r' < "$MOD/scripts/unused_assets.txt" | grep -v '^#' | tr / '\\' > "$UNUSED"
7z d "$MOD/_images.iwd" "@$(cygpath -w "$UNUSED" 2>/dev/null || echo "$UNUSED")"
7z d "$MOD/_sounds.iwd" "@$(cygpath -w "$UNUSED" 2>/dev/null || echo "$UNUSED")"
rm -f "$UNUSED" "$UNUSED.stock"
cd "$MOD/scripts"
