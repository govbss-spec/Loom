#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ -x ../toolchain/usr/bin/swiftc ]]; then export PATH="$(cd ../toolchain/usr/bin && pwd):$PATH"; fi
repo="${LOOM_ROOT:-$(cd ../Loom && pwd)}"
mkdir -p .build/cache
r="$repo/.build/debug"
mods=(LoomCoreAnimation LoomGeometry LoomGame LoomPortableSIMD LoomSIMD LoomWireBytes LoomTiledImport LoomAsepriteImport LoomCore LoomCompiler LoomBenchScenes)
objs=()
for mod in "${mods[@]}"; do
    objs+=("$r/$mod.build/"*.swift.o)
done
swiftc -Onone -package-name loom -swift-version 5 -module-cache-path "$PWD/.build/cache" -I "$r/Modules" -I "$repo/Sources/LoomZlib" -DLOOM_PORTABLE seed.swift "${objs[@]}" -lz -o .build/seed
.build/seed sticker-grid-fling > .build/stickers.json
