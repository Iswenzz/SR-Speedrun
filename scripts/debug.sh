#!/bin/bash
source "$(dirname "$0")/.cod4env"

cd "$GAME"
gdb -batch -ex run -ex "bt 10" --args ./cod4x18_dedrun$BIN_PREFIX +set fs_basepath "$GAME" +set fs_homepath "$GAME" +set fs_game "mods/$NAME" +set net_port 28960 +set developer 0 +set gscunit 0 +set sv_noauth 1 +set r_xassetnum "weapons=200 xmodel=6000 xanim=3200 material=3200 image=4096 loaded_sound=2400 fx=600" +exec server.cfg +map mp_sr_practise
