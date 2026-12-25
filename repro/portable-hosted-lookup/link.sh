#!/usr/bin/env bash
set -euo pipefail
if (( $# != 3 )); then
    echo "Usage: bash link.sh before|cursor CHECKOUT BIN_DIRECTORY" >&2
    exit 2
fi
tag=$1
case "$tag" in
    before) wanted=fef016128edad62a2a11ccd38a5e9430ed1f95d2 ;;
    cursor) wanted=0994722d8c668c3a3ef729e2f51c7567a3ec3d60 ;;
    *) echo "Expected before or cursor" >&2; exit 2 ;;
esac
kit=$(cd -- "$(dirname -- "$0")" && pwd -P)
src=$(cd -- "$2" && pwd -P)
mkdir -p -- "$3"
out=$(cd -- "$3" && pwd -P)
if [[ $(git -C "$src" rev-parse HEAD) != "$wanted" ]]; then
    echo "Wrong checkout for $tag, expected $wanted" >&2
    exit 1
fi
git -C "$src" diff --quiet HEAD --
export LOOM_PORTABLE=1
unset LOOM_BENCH
(
    cd -- "$src"
    swift build -j 5 --target LoomUI -c release \
        -Xswiftc -no-whole-module-optimization -Xswiftc -enable-batch-mode
)
r="$src/.build/release"
if [[ ! -d "$r/Modules" ]]; then
    r=$(cd -- "$src" && swift build -c release --show-bin-path)
fi
shopt -s nullglob
mods=(LoomNavigation LoomCoreAnimation LoomGeometry LoomGame LoomPortableSIMD
      LoomSIMD LoomLayoutPlans LoomWireBytes LoomTiledImport LoomAsepriteImport
      LoomCore LoomCompiler LoomUI)
objects=()
for mod in "${mods[@]}"; do
    files=("$r/$mod.build/"*.swift.o)
    if (( ${#files[@]} == 0 )); then
        files=("$r/$mod-tool.build/"*.swift.o)
    fi
    if (( ${#files[@]} == 0 )); then
        echo "Missing object files for $mod in $r" >&2
        exit 1
    fi
    objects+=("${files[@]}")
done
link_program() {
    swiftc -O -swift-version 5 -I "$r/Modules" -I "$r/Modules-tool" \
        -I "$src/Sources/LoomZlib" -DLOOM_PORTABLE "$kit/$1.swift" \
        "${objects[@]}" -lz -o "$out/$2-$tag"
}
link_program measure bench
link_program check check
