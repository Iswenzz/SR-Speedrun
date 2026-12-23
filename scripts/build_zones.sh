#!/bin/bash
source "$(dirname "$0")/.cod4env"

# Rebuilds the stock fastfiles with only what the mod and its maps use.
# Run build.sh first: it copies the assets, and these zones leave out what mod.ff has.
WEAPONS="$GAME/main/zz_sr_weapons.iwd"
ZONES="common_mp localized_common_mp code_post_gfx_mp"

if [ ! -f "$GAME/zone/english/mod.ff" ] || [ ! -f "$GAME/zone_source/english/assetlist/mod.csv" ]; then
	echo "Run build.sh first"
	exit 1
fi

# Built as sr_*: maps are linked against the stock zones, which must stay as they are.
# The asset lists stay: build_iwds.sh reads them.
cleanup()
{
	rm -f "$WEAPONS"
	for zone in $ZONES; do
		rm -f "$GAME/zone_source/sr_$zone.csv"
		rm -f "$GAME/zone_source/english/assetinfo/sr_$zone"*.csv
		rm -f "$GAME/zone/english/sr_$zone.ff"
	done
}
trap cleanup EXIT

for zone in $ZONES; do
	cp -v "$SR/assets/zones/$zone.csv" "$GAME/zone_source/sr_$zone.csv"
done

# The stock weapons are in main/iw_11.iwd, which the linker reads before raw: the last archive by name wins
rm -f "$WEAPONS"
cd "$SR/assets"
7z a -r -tzip "$WEAPONS" "weapons/*"

# Compile
cd "$GAME/bin"
for zone in $ZONES; do
	rm -fv "$MOD/$zone.ff"
	./linker_pc -language english -compress -cleanup "sr_$zone"
	cp -v "$GAME/zone/english/sr_$zone.ff" "$MOD/$zone.ff" || exit 1
done
