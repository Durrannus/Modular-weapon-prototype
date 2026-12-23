#!/bin/bash
# Builds the land helper (land.c beside this) into native/: aldervast_land.dll for Windows, aldervast_land.so for
# Linux, and writes land.c's fingerprint into scripts/highlands/land_helper.gd `ID`.
#
#   tools/land_helper/build.sh "<a python with the ziglang package> -m ziglang"
#
# `pip install ziglang` in a virtual environment gives a C compiler that builds for both (0.17.1 made the files here).
# After any change to land.c: run this, then tests/run.sh highlands_helper.
set -e
cd "$(dirname "$0")/../.."
ZIG="${1:-zig}"
SRC=tools/land_helper/land.c
ID=$((16#$(sha256sum "$SRC" | cut -c1-12)))
FLAGS="-std=c11 -O3 -ffp-contract=off -fno-math-errno -shared -s -Wall -DLAND_ID=${ID}LL -Itools/land_helper"
$ZIG cc -target x86_64-windows-gnu $FLAGS -o native/aldervast_land.dll "$SRC"
$ZIG cc -target x86_64-linux-gnu.2.28 $FLAGS -fPIC -fvisibility=hidden -o native/aldervast_land.so "$SRC" -lm
rm -f native/land.lib native/aldervast_land.lib native/aldervast_land.pdb
sed -i -E "s/^const ID := [0-9]+/const ID := $ID/" scripts/highlands/land_helper.gd
ls -l native
echo "built from land.c $ID"
