#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GAME="${1:?Usage: bash ios/build-game.sh /path/to/your/game.wua-or-folder}"
EXPECTED=074e1eef1bc4b3f064a249a2918daa6ea120c43e41aa7b0a3f52620c650dc785
cd "$ROOT"
python3 ios/prepare.py
cmake -S ios -B build/host -DNFS_HOST_TOOLS=ON -DCMAKE_BUILD_TYPE=Release
cmake --build build/host --parallel "${JOBS:-3}"
if [ -d "$GAME" ]; then
  RPX="$GAME/code/Hawaii.rpx"
else
  mkdir -p game_wiiu/extracted
  build/host/wua_extract extract-analysis "$GAME" game_wiiu/extracted
  RPX="$ROOT/game_wiiu/extracted/0005000010128800_v0/code/Hawaii.rpx"
fi
test -f "$RPX" || { echo "USA base game code/Hawaii.rpx missing" >&2; exit 2; }
ACTUAL="$(shasum -a 256 "$RPX" | cut -d' ' -f1)"
test "$ACTUAL" = "$EXPECTED" || { echo "Unsupported Hawaii.rpx SHA256: $ACTUAL. NFS hooks are version-specific." >&2; exit 2; }
mkdir -p game_wiiu/gen
build/host/cafe-recomp "$RPX" "$ROOT/game_wiiu/gen" --any-rpx
cmake -S ios -B build/game -G Xcode -DCMAKE_SYSTEM_NAME=iOS \
  -DCMAKE_OSX_SYSROOT=iphoneos -DCMAKE_OSX_DEPLOYMENT_TARGET=18.0 -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DNFS_GENERATED_DIR="$ROOT/game_wiiu/gen" -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED=NO
cmake --build build/game --config Release --target NFSMW12iOS --parallel "${JOBS:-3}"
echo "Unsigned app: build/game/Release-iphoneos/NFSMW12iOS.app"
echo "Install with signing that preserves extended-virtual-addressing and increased-memory-limit entitlements."
