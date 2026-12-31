#!/bin/bash
# Builds GMPasskeys on a Mac: bash tools/mac/build.sh mac|ios ...
#   mac: libGMPasskeys.dylib    ios: GMPasskeys.xcframework
cd "$(dirname "$0")/../../source/GMPasskeys_gml/extensions/GMPasskeys/source" || exit 1
export PATH="$HOME/tools/bin:$PATH"
T=$(mktemp -d)
for w in "$@"; do
  echo "== $w"
  case $w in
    mac)
      P=$(grep -o '"macos[a-z0-9-]*release"' CMakePresets.json | tr -d '"' | grep -v xcframework | sort -u | head -1)
      { cmake --preset "$P" && cmake --build --preset "$P"; } > "$T/log" 2>&1 || grep -E "error|FAILED|Undefined|referenced|ld:|\"_|duplicate" "$T/log" | head -20
      ls -l ../libGMPasskeys.dylib && lipo -info ../libGMPasskeys.dylib && otool -L ../libGMPasskeys.dylib | tail -n +2 ;;
    ios)
      [ -f ../../../../../tools/mac/patch_ios_min.pl ] && perl ../../../../../tools/mac/patch_ios_min.pl
      { cmake --preset ios-xcframework-release && cmake --build out/build/ios-xcframework-release --config Release --target package_ios_xcframework; } > "$T/log" 2>&1 || grep -E "error:|FAILED|Undefined" "$T/log" | head -20
      ls -l ../iOSSourceFromMac || tail -30 "$T/log" ;;
  esac
  rm -rf out
done
rm -rf "$T"
