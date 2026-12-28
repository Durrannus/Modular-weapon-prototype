#!/bin/bash
# Fetches the two outside pieces the tester copy can carry, checks them against the sums below, and lays out only the
# parts this game uses. Nothing of theirs is kept in this repository (it is public, and they are big).
#
#   tools/addons/fetch.sh [folder]          (default /tmp/aldervast-addons)
#
# It makes:
#   <folder>/sentry/      Sentry 2.6.1 for Godot (crash and error reports): sentry.gdextension cut down to 64-bit
#                         Windows and Linux, and those two systems' libraries and crash handlers. Give this folder to
#                         tools/make_exe.gd as `sentry=` (with `sentry_key=`, the project's key).
#   <folder>/steam/       GodotSteam 4.24, Steamworks 1.65, built into Godot 4.7.2's own runners: the Windows and Linux
#                         runners (release and debug) and Valve's steam_api library for each. Give the runner to
#                         make_exe as `template=` and this folder as `steam=`.
#
# Where they come from (both MIT): https://github.com/getsentry/sentry-godot/releases/tag/2.6.1 and the GodotSteam
# "overflow" release https://github.com/GodotSteam/GodotSteam/releases/tag/v4.24 (its home, codeberg.org/godotsteam,
# turns these computers away). A download that does not match its sum is thrown away and nothing is laid out.
set -euo pipefail

OUT="${1:-/tmp/aldervast-addons}"
SENTRY_URL="https://github.com/getsentry/sentry-godot/releases/download/2.6.1/sentry-godot-2.6.1%2B0806611.zip"
SENTRY_SUM="13054d7980b72d4a3feb116c6afcc9034a78323b74f4b46b9bd5f578cb81b6a8"
STEAM_URL="https://github.com/GodotSteam/GodotSteam/releases/download/v4.24/godotsteam-g472-s165-gs424-templates.tar.xz"
STEAM_SUM="195f7af8ff81f66d174c6d8cadce6fc2063838ae907fbc6999696884f9995df9"

mkdir -p "$OUT/downloads"
fetch() {   # url sum file
  local file="$OUT/downloads/$3"
  if [ ! -f "$file" ] || ! echo "$2  $file" | sha256sum -c --quiet - 2>/dev/null; then
    echo "Fetching $3"
    curl -sSfL -o "$file.part" "$1"
    if ! echo "$2  $file.part" | sha256sum -c --quiet -; then
      rm -f "$file.part"
      echo "$3 is not the file it should be (its sum does not match): nothing laid out" >&2
      exit 1
    fi
    mv "$file.part" "$file"
  fi
}

# --- Sentry -----------------------------------------------------------------------------------------------------------
fetch "$SENTRY_URL" "$SENTRY_SUM" sentry.zip
rm -rf "$OUT/sentry" "$OUT/.sentry-all"
mkdir -p "$OUT/.sentry-all" "$OUT/sentry"
unzip -q "$OUT/downloads/sentry.zip" "addons/sentry/sentry.gdextension" "addons/sentry/LICENSE.md" \
  "addons/sentry/bin/windows/x86_64/crashpad/*" "addons/sentry/bin/linux/x86_64/crashpad/*" -d "$OUT/.sentry-all"
cp -r "$OUT/.sentry-all/addons/sentry/." "$OUT/sentry/"
rm -rf "$OUT/.sentry-all"
# Only the two systems this game is made for; the rest of their list names files that are not here.
awk '/^\[libraries\]/ {print; lib=1; next}
     lib && /^(windows|linux)\.(debug|release)\.x86_64 = / {print; next}
     lib && /=/ {next}
     !lib || /^$/ || /^\[/ {if (/^\[/ && !/libraries/) lib=0; print}' \
  "$OUT/sentry/sentry.gdextension" > "$OUT/sentry/sentry.gdextension.cut"
mv "$OUT/sentry/sentry.gdextension.cut" "$OUT/sentry/sentry.gdextension"
chmod +x "$OUT/sentry/bin/linux/x86_64/crashpad/crashpad_handler"

# --- GodotSteam -------------------------------------------------------------------------------------------------------
fetch "$STEAM_URL" "$STEAM_SUM" steam.tar.xz
rm -rf "$OUT/steam"
mkdir -p "$OUT/steam"
tar -xJf "$OUT/downloads/steam.tar.xz" -C "$OUT/steam" --strip-components=1 \
  win64/godotsteam.472.template.win64.exe win64/godotsteam.472.debug.template.win64.exe win64/steam_api64.dll \
  linux64/godotsteam.472.template.x86_64 linux64/godotsteam.472.debug.template.x86_64 linux64/libsteam_api.so

echo "Laid out in $OUT:"
echo "  sentry/  (make_exe: sentry=$OUT/sentry sentry_key=<the project's key>)"
echo "  steam/   (make_exe: template=$OUT/steam/godotsteam.472.template.win64.exe steam=$OUT/steam)"
