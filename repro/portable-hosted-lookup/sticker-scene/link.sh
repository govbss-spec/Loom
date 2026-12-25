#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ -x ../toolchain/usr/bin/swiftc ]]; then export PATH="$(cd ../toolchain/usr/bin && pwd):$PATH"; fi
repo="${LOOM_ROOT:-$(cd ../Loom && pwd)}"
release="$repo/.build/x86_64-unknown-linux-gnu/release"
work="$PWD/.build"
mkdir -p "$work"/{tmp,cache}
export TMPDIR="$work/tmp" LOOM_PORTABLE=1
shopt -s nullglob
dependencies=()
for mod in LoomNavigation LoomCoreAnimation LoomGeometry LoomGame LoomPortableSIMD LoomSIMD LoomLayoutPlans LoomWireBytes LoomTiledImport LoomAsepriteImport LoomCore LoomCompiler; do
    files=("$release/$mod.build/"*.swift.o)
    if (( ${#files[@]} == 0 )); then files=("$release/$mod-tool.build/"*.swift.o); fi
    (( ${#files[@]} > 0 ))
    dependencies+=("${files[@]}")
done
for tag in before submitted; do
    dir="${VARIANTS:-$PWD/.build/variants}/$tag"
    swiftc -O -swift-version 5 -module-cache-path "$work/cache" -I "$dir/Modules" -I "$release/Modules" \
      -I "$release/Modules-tool" -I "$repo/Sources/LoomZlib" -DLOOM_PORTABLE replay.swift \
      "${dependencies[@]}" "$dir"/objects/*.swift.o -lz -o "$work/replay-$tag"
done
