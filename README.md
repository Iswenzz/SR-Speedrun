# SR Speedrun

![](https://i.imgur.com/1iYxwMa.jpg)

The official CoD4 multiplayer speedrun mod powered by [SR-Core](https://github.com/Iswenzz/SR-Core).

A complete competitive speedrunning server experience built for the CoD4 community, featuring global leaderboards, integrated anti-cheat systems, and deep character customization — with over 12,000 unique players and more than 150,000 unique records set across all maps.

Race through maps as fast as possible and compete for the top spot on the global leaderboard. Every completed run earns you XP — the higher your placement and the more competitive the record pool, the more XP you'll earn.

The mod ships with full demo playback support so you can review and share your runs. To ensure the smoothest possible experience across all custom physics modes, we provide [IW3SR](https://github.com/Iswenzz/IW3SR) — a custom-built client tailored specifically for this mod. There's also a built-in browser with video playback, letting you watch videos with the community.

## Movements
* 190 — Original CoD4 movements at 190 speed with 1.05 scale
* 210 — Original CoD4 movements at 210 speed with 1.12 scale
* Q3 — Quake 3 original movements
* Q3CPM — Quake 3 CPM movements
* Q3CPMW — Quake 3 CPM with rocket launcher and plasma gun
* CS — Counter-Strike bhop and surf physics
* Portal — Counter-Strike movements with a portal gun

## Documentation
* [API](https://github.com/Iswenzz/SR-Dev/blob/master/docs/speedrun.md)

## Installation
Download the repository and extract it to your CoD4 ``/mods/sr_speedrun`` directory. Then navigate to ``scripts`` and run, in this order:
1. ``build.sh`` to compile mod.ff
2. ``build_zones.sh`` to build the mod's own ``common_mp``, ``localized_common_mp`` and ``code_post_gfx_mp``
3. ``build_iwds.sh`` to build the IWDs

## Requirements
Before running the mod, install ``SR-CoD4x`` with ``gsclib`` and set up a ``MariaDB`` database with the tables of ``speedrun.sql``. Once all three are in place, launch the server with start.sh.

## Building
_Pre-Requisites:_
1. [CoD4 Mod Tools](https://github.com/promod/CoD4-Mod-Tools)

## Server
1. [SR-CoD4x](https://github.com/Iswenzz/SR-CoD4x)
2. [gsclib](https://github.com/Iswenzz/gsclib)

## Contributors:
***Note:*** If you would like to contribute to this repository, feel free to send a pull request, and I will review your code. Also feel free to post about any problems that may arise in the issues section of the repository.
